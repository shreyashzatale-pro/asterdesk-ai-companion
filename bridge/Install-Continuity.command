#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || { echo "Run on Apple Silicon macOS."; exit 1; }
BRIDGE="$HOME/Library/Application Support/AsterDesk/Continuity"
umask 077
mkdir -p "$BRIDGE"
chmod 700 "$BRIDGE"
cp continuity.py Start-Continuity.command "$BRIDGE/"
chmod 700 "$BRIDGE/Start-Continuity.command"
if xcrun --sdk macosx swiftc -parse-as-library -swift-version 5 -target arm64-apple-macos13.0 AppleBrain.swift -o "$BRIDGE/AppleBrain.new"; then
  chmod 700 "$BRIDGE/AppleBrain.new"
  codesign --force --sign - --timestamp=none "$BRIDGE/AppleBrain.new" >/dev/null 2>&1 || true
  mv "$BRIDGE/AppleBrain.new" "$BRIDGE/AppleBrain"
else
  echo "Optional Apple local AI helper unavailable; installed Ollama is the fallback."
fi
echo "Bridge installed. Start it separately with bridge/Start-Continuity.command."
echo "Keep its pairing code private. Use only on a trusted local network."
