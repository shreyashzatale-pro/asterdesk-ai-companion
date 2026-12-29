#!/bin/bash
set -euo pipefail
[[ "$(uname -s)" == "Darwin" ]] || { echo "Run this on your Mac."; exit 1; }
if ! command -v ollama >/dev/null 2>&1; then
  echo "Install Ollama from its official Mac distribution first, then run this again."
  echo "Basic AsterDesk works without Ollama."
  exit 1
fi
open -a Ollama 2>/dev/null || true
model="${1:-qwen3:4b}"
if [[ "$model" == *cloud* || "$model" == *"/"* || "$model" == -* ]]; then
  echo "Choose a local model name shown in Ollama. Cloud models are not intended for this app."
  exit 1
fi
echo "Optional model: $model"
echo "This requires internet once and typically several GB of storage. You may choose not to download."
read -r -p "Download this local model? [y/N] " confirm
case "$confirm" in y|Y|yes|YES) ;; *) echo "Cancelled; basic offline assistant remains available."; exit 0;; esac
ollama pull "$model"
ollama list
echo "In AsterDesk Studio, enable Use local AI, enter $model and press Check."
