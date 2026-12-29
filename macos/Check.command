#!/bin/bash
set -u
status=0
DEST="$HOME/Applications/AsterDesk.app"
echo "=== AsterDesk Companion 5.4 diagnostic ==="
echo "macOS: $(sw_vers -productVersion 2>/dev/null || echo unknown)"
echo "Architecture: $(uname -m)"
if [[ ! -d "$DEST" ]]; then echo "App not installed. Run Install.command first."; exit 1; fi
echo "Version: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$DEST/Contents/Info.plist")"
file "$DEST/Contents/MacOS/AsterDesk"
codesign --verify --strict --verbose=1 "$DEST" 2>&1 || status=1
"$DEST/Contents/MacOS/AsterDesk" --self-test || status=1
for char in aster nova mira lyra; do
  for mood in "" -talk -blink -stand -walk; do
    asset="$char$mood.png"
    [[ -s "$DEST/Contents/Resources/$asset" ]] && echo "$asset: OK" || echo "$asset: MISSING"
  done
done
for mood in quiet crying shy angry surprised; do
  [[ -s "$DEST/Contents/Resources/aster-$mood.png" ]] && echo "aster-$mood.png: OK" || echo "aster-$mood.png: MISSING"
done
if pgrep -x AsterDesk >/dev/null; then echo "Process: running (may be sleeping)"; else echo "Process: stopped"; fi
if [[ -d "$HOME/Applications/AsterDesk Toggle.app" ]]; then echo "Dock launcher: installed"; else echo "Dock launcher: not installed"; fi
echo "Installed size: $(du -sh "$DEST" | cut -f1)"
if curl --noproxy '*' --max-time 2 -fs http://127.0.0.1:11434/api/tags >/dev/null 2>&1; then
  echo "Optional Ollama: reachable"
else
  echo "Optional Ollama: not running (Apple Intelligence/basic mode may still work)"
fi
echo "Apple Intelligence/camera/mic availability: check inside Studio."
echo "Run Usage.command for a read-only resource report."
echo "==================================="
exit "$status"
