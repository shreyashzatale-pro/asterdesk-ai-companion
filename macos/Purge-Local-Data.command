#!/bin/bash
# Destructive, project-specific removal only. Shared runtimes and other apps are never removed.
set -euo pipefail
[[ "$(uname -s)" == Darwin ]] || { echo "Run on macOS."; exit 1; }
cd "$(dirname "$0")"
echo "Stop AsterDesk, any voice installer, and the bridge (Ctrl+C) first."
if pgrep -x AsterDesk >/dev/null || pgrep -f '/AsterDesk/Continuity/continuity.py' >/dev/null; then
  echo "AsterDesk or its bridge is still running; quit it before continuing."
  exit 1
fi
echo "This permanently deletes AsterDesk's own memories, artwork imports, voice weights, backups and pairing credentials."
echo "It does not delete other Ollama models, Homebrew, Python, other apps or personal documents."
read -r -p 'Type DELETE ASTERDESK DATA to continue: ' confirm
[[ "$confirm" == 'DELETE ASTERDESK DATA' ]] || { echo "Cancelled.";exit 0; }
BASE="$HOME/Library/Application Support/AsterDesk"
if [[ -d "$BASE" && ! -L "$BASE" ]]; then du -sh "$BASE"; rm -rf -- "$BASE"; fi
defaults delete com.shreyash.asterdesk 2>/dev/null || true
security delete-generic-password -s com.shreyash.asterdesk.online -a OpenAI 2>/dev/null || true
tccutil reset All com.shreyash.asterdesk 2>/dev/null || true
echo "Project data removed. Run Uninstall.command separately to remove the app."
