#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
ROOT="$(pwd -P)"
PRODUCT="AsterDesk"
DEST="$HOME/Applications/$PRODUCT.app"
if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "This installer must be run on your MacBook, not Linux or Windows."
  exit 1
fi
if [[ "$(uname -m)" != "arm64" ]]; then
  echo "Please run this in a native Apple Silicon Terminal, not a Rosetta Terminal."
  exit 1
fi
if ! xcode-select -p >/dev/null 2>&1 || ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Apple's free Command Line Tools are needed once to build this native app."
  xcode-select --install || true
  echo "Finish the installation, then run Install.command again."
  exit 1
fi
for f in "$ROOT/Sources/main.swift" "$ROOT/Sources/Advanced.swift" "$ROOT/Sources/Interaction.swift" "$ROOT/Sources/Quality.swift" "$ROOT/Sources/ScreenInsight.swift" "$ROOT/Sources/DesktopActions.swift" "$ROOT/Sources/ExpressionMotion.swift" "$ROOT/Sources/ConversationStyle.swift" "$ROOT/Sources/SelfTest.swift" "$ROOT/Sources/ScreenSafety.swift" "$ROOT/Sources/OnlineAI.swift" "$ROOT/Sources/AutomaticRuntime.swift" "$ROOT/Sources/AvatarMesh.swift" "$ROOT/Sources/PowerBridge.c" "$ROOT/Sources/PowerBridge.h" "$ROOT/Info.plist" "$ROOT/Resources/aster.png" "$ROOT/Resources/nova.png" "$ROOT/Resources/mira.png" "$ROOT/Resources/lyra.png"; do
  [[ -f "$f" ]] || { echo "Missing $f. Extract the entire ZIP before installing."; exit 1; }
done
echo "Building AsterDesk Companion 5.4 for your Apple Silicon Mac…"
BUILD="$(mktemp -d "${TMPDIR:-/tmp}/asterdesk.XXXXXXXX")"
trap 'rm -rf "$BUILD"' EXIT
APP="$BUILD/$PRODUCT.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/"*.png "$APP/Contents/Resources/"
# Create the icon on macOS from the original companion art. The app doesn't depend on this step.
ICONSET="$BUILD/Aster.iconset"
mkdir -p "$ICONSET"
if sips -p 1536 1536 "$ROOT/Resources/aster.png" --out "$BUILD/icon-square.png" >/dev/null 2>&1; then
  for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$BUILD/icon-square.png" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null 2>&1 || true
    double=$((size * 2))
    sips -z "$double" "$double" "$BUILD/icon-square.png" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null 2>&1 || true
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/Aster.icns" >/dev/null 2>&1 || true
fi
if [[ ! -f "$APP/Contents/Resources/Aster.icns" ]]; then
  /usr/libexec/PlistBuddy -c 'Delete :CFBundleIconFile' "$APP/Contents/Info.plist" || true
fi
plutil -lint "$APP/Contents/Info.plist"
for char in aster nova mira lyra; do
  for pose in stand walk gestures motion; do
    [[ -s "$ROOT/Resources/$char-$pose.png" ]] || { echo "Missing $char-$pose.png"; exit 1; }
  done
done
xcrun --sdk macosx clang -arch arm64 -mmacosx-version-min=13.0 -O2 -c "$ROOT/Sources/PowerBridge.c" -o "$BUILD/PowerBridge.o"
xcrun --sdk macosx swiftc -swift-version 5 -O -target arm64-apple-macos13.0 \
  -framework AppKit -framework AVFoundation -framework CoreAudio \
  -framework ServiceManagement -framework Speech -framework UserNotifications \
  -framework SceneKit -framework PDFKit -framework ApplicationServices -framework Vision -framework NaturalLanguage -framework UniformTypeIdentifiers -framework IOKit -framework CoreFoundation -framework ScreenCaptureKit -framework CoreImage -framework ImageIO -framework Network -framework Security \
  -import-objc-header "$ROOT/Sources/PowerBridge.h" "$BUILD/PowerBridge.o" \
  "$ROOT/Sources/Advanced.swift" "$ROOT/Sources/Interaction.swift" "$ROOT/Sources/Quality.swift" "$ROOT/Sources/ScreenInsight.swift" "$ROOT/Sources/DesktopActions.swift" "$ROOT/Sources/ExpressionMotion.swift" "$ROOT/Sources/ConversationStyle.swift" "$ROOT/Sources/SelfTest.swift" "$ROOT/Sources/ScreenSafety.swift" "$ROOT/Sources/OnlineAI.swift" "$ROOT/Sources/AutomaticRuntime.swift" "$ROOT/Sources/AvatarMesh.swift" "$ROOT/Sources/SharedMemory.swift" "$ROOT/Sources/main.swift" -o "$APP/Contents/MacOS/$PRODUCT"
chmod 755 "$APP/Contents/MacOS/$PRODUCT"
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --strict --verbose=1 "$APP"
if ! "$APP/Contents/MacOS/$PRODUCT" --self-test; then
  echo "Native self-test failed; existing installation unchanged."
  exit 1
fi
if [[ "${1:-}" == "--check-only" ]]; then
  echo "Native compile, signing and self-tests passed. Nothing installed."
  exit 0
fi
# Prevent overwriting an unrelated app with the same name.
if [[ -e "$DEST" ]]; then
  id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$DEST/Contents/Info.plist" 2>/dev/null || true)"
  if [[ "$id" != "com.shreyash.asterdesk" ]]; then
    echo "An unrelated app exists at $DEST. Move it before installing."
    exit 1
  fi
fi
mkdir -p "$HOME/Applications"
# Stage first and keep the old build if an update is interrupted.
STAGED="$HOME/Applications/.AsterDesk.new.$$"
[[ ! -e "$STAGED" ]] || { echo "Staging directory already exists."; exit 1; }
ditto "$APP" "$STAGED"
if [[ -d "$DEST" ]]; then
  pkill -x AsterDesk 2>/dev/null || true
  sleep 1
  backup_dir="$HOME/Library/Application Support/AsterDesk/Backups"
  mkdir -p "$backup_dir"
  backup="$backup_dir/AsterDesk-backup-$(date +%Y%m%d-%H%M%S)"
  mv "$DEST" "$backup"
  if ! mv "$STAGED" "$DEST"; then
    mv "$backup" "$DEST"
    echo "Update failed; the previous app was restored."
    exit 1
  fi
  echo "Previous version kept at: $backup"
else
  mv "$STAGED" "$DEST"
fi
echo "Installed at: $DEST"
# Apple system-managed offline model is preferred. Only ask about several-GB downloads during installation.
if "$DEST/Contents/MacOS/$PRODUCT" --offline-probe; then
  echo "Apple on-device model ready: automatic offline AI needs no additional model."
else
  echo "Apple on-device model unavailable. Checking optional already-installed Ollama."
  "$ROOT/Provision-Offline.command" || echo "Offline provisioning was not completed; basic mode remains available."
fi
# Build a small, locally compiled AppleScript launcher to pin to the Dock.
TOGGLE="$HOME/Applications/AsterDesk Toggle.app"
if [[ ! -e "$TOGGLE" || -f "$TOGGLE/Contents/Resources/asterdesk-launcher.marker" ]]; then
  if osacompile -o "$BUILD/AsterDesk Toggle.app" "$ROOT/Toggle.applescript" >/dev/null 2>&1; then
    touch "$BUILD/AsterDesk Toggle.app/Contents/Resources/asterdesk-launcher.marker"
    if [[ -f "$APP/Contents/Resources/Aster.icns" ]]; then
      cp "$APP/Contents/Resources/Aster.icns" "$BUILD/AsterDesk Toggle.app/Contents/Resources/Aster.icns"
      /usr/libexec/PlistBuddy -c 'Set :CFBundleIconFile Aster.icns' "$BUILD/AsterDesk Toggle.app/Contents/Info.plist" 2>/dev/null ||
      /usr/libexec/PlistBuddy -c 'Add :CFBundleIconFile string Aster.icns' "$BUILD/AsterDesk Toggle.app/Contents/Info.plist" || true
    fi
    codesign --force --sign - --timestamp=none "$BUILD/AsterDesk Toggle.app" >/dev/null 2>&1 || true
    if [[ -f "$TOGGLE/Contents/Resources/asterdesk-launcher.marker" ]]; then
      rm -rf "$TOGGLE"
    fi
    ditto "$BUILD/AsterDesk Toggle.app" "$TOGGLE"
    echo "Dock launcher installed: $TOGGLE"
    # User requested a desktop/home-screen launcher with the companion artwork.
    if [[ -d "$HOME/Desktop" && ! -e "$HOME/Desktop/AsterDesk Toggle.app" && ! -L "$HOME/Desktop/AsterDesk Toggle.app" ]]; then
      ln -s "$TOGGLE" "$HOME/Desktop/AsterDesk Toggle.app" || echo "Desktop link unavailable; pin the Applications launcher to the Dock."
    fi
    echo "Use the Aster character icon on your Desktop or drag the launcher into the Dock."
  else
    echo "Optional Dock launcher could not be compiled; use the menu or Control.command instead."
  fi
else
  echo "Existing unrelated AsterDesk Toggle.app was not changed."
fi
open "$DEST"
sleep 1
open -g "asterdesk://wake" || true
if pgrep -x AsterDesk >/dev/null 2>&1; then
  echo "AsterDesk process is running. Check live motion and speech on screen."
else
  echo "AsterDesk did not appear to start; run Check.command and check the Mac for launch errors."
fi
echo "Look for ✦ Aster in the menu bar. Double-click the companion to talk. Pin AsterDesk Toggle.app to the Dock."
