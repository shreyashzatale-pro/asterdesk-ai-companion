#!/bin/bash
set -euo pipefail
if [[ "$(uname -s)" != Darwin ]]; then
  echo "Run on your Mac."; exit 1
fi
if ! command -v ollama >/dev/null 2>&1; then
  echo "Install Ollama from its official site (https://ollama.com/download/mac), open it, then rerun this script."
  exit 1
fi
if ! ollama list >/dev/null 2>&1; then
  echo "Open Ollama so its local server is running, then rerun this script."; exit 1
fi
if ollama list | awk 'NR>1 {print $1}' | grep -Fxq 'qwen2.5vl:3b'; then
  echo "Vision model is already installed."; exit 0
fi
echo "Optional Qwen2.5-VL 3B vision model: approximately 3.2 GB download."
echo "This enables one-shot image analysis on the Mac. Local OCR and screenshots work without this model."
read -r -p "Download this model now? [y/N] " answer
case "$answer" in y|Y|yes|YES) ollama pull qwen2.5vl:3b ;; *) echo "Skipped." ;; esac
