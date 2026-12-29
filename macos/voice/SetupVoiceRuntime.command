#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
HERE="$PWD"
ROOT="${1:-$HERE/..}"
BASE="$HOME/Library/Application Support/AsterDesk/NaturalVoice"
if [[ "$(uname -s)" != Darwin || "$(uname -m)" != arm64 ]]; then
  echo "Run this on your Apple Silicon Mac."; exit 1
fi
if [[ ! -f "$ROOT/Sources/main.swift" || ! -f "$ROOT/Install.command" ]]; then
  echo "Source folder not found: $ROOT"
  echo 'Run this script from the repository macos/voice directory.'
  exit 1
fi
mkdir -p "$BASE"; chmod 700 "$BASE"
# A private, version-compatible environment. Do not modify system Python.
PY=""
for name in python3.12 python3.13 python3.11; do
  if command -v "$name" >/dev/null 2>&1; then PY="$(command -v "$name")"; break; fi
done
if [[ -z "$PY" ]]; then
  if [[ -x /opt/homebrew/opt/python@3.12/bin/python3.12 ]]; then
    PY=/opt/homebrew/opt/python@3.12/bin/python3.12
  elif [[ -x /opt/homebrew/bin/brew ]]; then
    echo "Installing compatible Python 3.12 using your existing Homebrew..."
    HOMEBREW_NO_AUTO_UPDATE=1 /opt/homebrew/bin/brew install python@3.12
    PY=/opt/homebrew/opt/python@3.12/bin/python3.12
  else
    echo "Python 3.12 or 3.13 is needed. Your existing app is unchanged.";exit 1
  fi
fi
if [[ ! -x "$BASE/venv/bin/python3" ]]; then "$PY" -m venv "$BASE/venv"; fi
VP="$BASE/venv/bin/python3"
if ! "$VP" -c 'import kokoro_onnx,numpy' >/dev/null 2>&1; then
  echo "Installing the isolated offline speech runtime..."
  "$VP" -m pip install --disable-pip-version-check 'kokoro-onnx==0.5.0'
fi
cp "$HERE/VoiceWorker.py" "$BASE/VoiceWorker.py"
download(){
  local file="$1"
  if [[ -s "$BASE/$file" ]]; then return; fi
  echo "Downloading $file (one time)..."
  /usr/bin/curl --fail --location --retry 3 --connect-timeout 20 --proto '=https' --proto-redir '=https' --continue-at - \
    "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.1/$file" -o "$BASE/$file.partial"
  mv "$BASE/$file.partial" "$BASE/$file"
}
download kokoro-v1.0.int8.onnx
download voices-v1.0.bin
# Only mark the runtime usable after a genuine test utterance.
TEST="$(mktemp -d "${TMPDIR:-/tmp}/aster-voice-probe.XXXXXXXX")"
trap 'rm -rf "$TEST"' EXIT
cat > "$TEST/job.json" <<'JSON'
{"text":"Hi. Take your time. I'm here to help.","language":"en","character":"nova","speed":0.96}
JSON
echo "Testing local neural speech..."
rm -f "$BASE/ready" "$BASE/hindi-ready"
if ! "$VP" "$BASE/VoiceWorker.py" "$BASE" "$TEST/job.json"; then
  echo "Neural voice test failed. Your existing AsterDesk app is unchanged."
  exit 1
fi
"$VP" - "$TEST/speech.wav" <<'PY'
import sys,wave
with wave.open(sys.argv[1]) as f:
    assert f.getnframes()>f.getframerate() and f.getnchannels()==1
    print("English offline audio test: PASS")
PY
touch "$BASE/ready"
echo "Checking optional Hindi voice (fallback to macOS if unsupported)..."
cat > "$TEST/job.json" <<'JSON'
{"text":"नमस्ते, मैं आपकी मदद कर सकती हूँ।","language":"hi","character":"nova","speed":0.97}
JSON
rm -f "$TEST/speech.wav"
if "$VP" "$BASE/VoiceWorker.py" "$BASE" "$TEST/job.json"; then
  touch "$BASE/hindi-ready"; echo "Hindi offline audio test: PASS"
else
  echo "Hindi neural voice unavailable; installed macOS voices will be used."
fi
echo "Offline neural voice ready."
