#!/bin/bash
# Optional one-time provision of an offline model. No background installer once the companion runs.
set -euo pipefail
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || { echo "Run on your Apple Silicon Mac."; exit 1; }
OLLAMA=""
for candidate in /opt/homebrew/bin/ollama /usr/local/bin/ollama /Applications/Ollama.app/Contents/Resources/ollama "$HOME/Applications/Ollama.app/Contents/Resources/ollama"; do
  if [[ -x "$candidate" ]]; then OLLAMA="$candidate"; break; fi
done
if [[ -z "$OLLAMA" ]]; then
  echo "Apple's on-device model is unavailable or not enabled, and Ollama isn't installed."
  echo "Basic offline functions still work. Enable Apple Intelligence in System Settings, or install Ollama from https://ollama.com/download/mac and run this command once."
  exit 0
fi
export OLLAMA_HOST=127.0.0.1:11434
owned=""
cleanup(){ if [[ -n "$owned" ]]; then kill "$owned" 2>/dev/null || true; wait "$owned" 2>/dev/null || true; fi; }
trap cleanup EXIT
if ! curl --noproxy '*' --max-time 2 -fs http://127.0.0.1:11434/api/tags >/dev/null; then
  "$OLLAMA" serve >/dev/null 2>&1 & owned=$!
  for i in {1..15}; do
    if curl --noproxy '*' --max-time 1 -fs http://127.0.0.1:11434/api/tags >/dev/null; then break; fi
    sleep 1
  done
fi
if ! curl --noproxy '*' --max-time 2 -fs http://127.0.0.1:11434/api/tags >/dev/null; then
  echo "Ollama could not start. Basic mode is available; run again after troubleshooting."
  exit 0
fi
if "$OLLAMA" list | awk 'NR>1 && $1=="qwen3:4b" {found=1} END{exit !found}'; then
  echo "The preferred offline model is already installed. AsterDesk will select it automatically."
  exit 0
fi
echo "AsterDesk can automatically use already installed compatible small local models."
echo "Optional one-time preferred model download: qwen3:4b, several GB. Requires internet and free storage."
read -r -p "Download the preferred offline model now? [y/N] " consent || consent=n
case "$consent" in y|Y|yes|YES) "$OLLAMA" pull qwen3:4b || echo "Download failed; retry when connected.";; *) echo "Skipping download; installed models or basic mode remain available.";; esac
