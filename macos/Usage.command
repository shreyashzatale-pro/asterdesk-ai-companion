#!/bin/bash
# Read-only local resource report. Does not upload anything or start AI.
set -u
if [[ "$(uname -s)" != Darwin ]]; then echo "Run on your Mac.";exit 1;fi
echo "=== AsterDesk resource report ==="
date
echo "-- Companion storage (including prior backups and custom art) --"
for path in "$HOME/Applications/AsterDesk.app" "$HOME/Applications/AsterDesk Toggle.app" "$HOME/Library/Application Support/AsterDesk" "$HOME/.ollama/models"; do
  if [[ -e "$path" ]]; then du -sh "$path" 2>/dev/null; fi
done
echo "-- Mac battery (whole computer, not per-app power) --"
pmset -g batt
echo "-- Current app CPU and resident memory (KB) --"
ps -axo pid,rss,%cpu,etime,comm | awk 'NR==1 || /\/AsterDesk.app\/Contents\/MacOS\/AsterDesk|[Oo]llama/' || true
echo "-- Installed Ollama model files, if present --"
if command -v ollama >/dev/null 2>&1 && pgrep -if 'ollama' >/dev/null 2>&1; then
  ollama list 2>/dev/null || true
else
  echo "Ollama not found/running; no separate model required for basic mode."
fi
echo "-- Memory pressure --"
memory_pressure -Q 2>/dev/null || true
echo ""
echo "For better comparison run this in Sleep, 2D, 3D and AI modes."
echo "Activity Monitor > Energy shows relative app energy impact. This is not a watt reading."
