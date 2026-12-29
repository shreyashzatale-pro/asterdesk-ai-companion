#!/bin/bash
set -euo pipefail
if [[ "$(uname -s)" != "Darwin" ]]; then echo "Run this on your Mac."; exit 1; fi
DEST="$HOME/Applications/AsterDesk.app"
echo "Before uninstalling, turn OFF 'Start at login' in Aster's menu."
read -r -p "Remove the AsterDesk app only? Your settings and notes will remain. [y/N] " choice
case "$choice" in y|Y|yes|YES) ;; *) echo "Cancelled."; exit 0;; esac
if [[ -d "$DEST" ]]; then
  id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$DEST/Contents/Info.plist" 2>/dev/null || true)"
  [[ "$id" == "com.shreyash.asterdesk" ]] || { echo "Not AsterDesk; won't remove."; exit 1; }
  pkill -x AsterDesk 2>/dev/null || true
  rm -rf "$DEST"
fi
TOGGLE="$HOME/Applications/AsterDesk Toggle.app"
if [[ -f "$TOGGLE/Contents/Resources/asterdesk-launcher.marker" ]]; then
  rm -rf "$TOGGLE"
fi
if [[ -L "$HOME/Desktop/AsterDesk Toggle.app" && "$(readlink "$HOME/Desktop/AsterDesk Toggle.app")" == "$TOGGLE" ]]; then
  rm "$HOME/Desktop/AsterDesk Toggle.app"
fi
echo "App and its marked Dock launcher removed. Personal notes, preferences, optional Ollama models and backups were not deleted."
