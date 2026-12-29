#!/bin/bash
# One-time, local Apple Silicon speech setup. No account/key or hosted inference.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd -P)"
BASE="$HOME/Library/Application Support/AsterDesk/ExpressiveVoice"
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || { echo "Apple Silicon macOS required.";exit 1; }
mkdir -p "$BASE";chmod 700 "$BASE"
if [[ -x "$BASE/venv/bin/python3" && -f "$BASE/ready" && -s "$BASE/model/model.safetensors" && -f "$BASE/ExpressiveWorker.py" ]]; then
    echo "Expressive voice is already ready. Keeping downloaded model.";exit 0
fi
# Leave headroom for macOS, the existing vision model and installation temporary files.
free_kb="$(df -k "$BASE" | awk 'END {print $4}')"
[[ "$free_kb" =~ ^[0-9]+$ && "$free_kb" -ge 8388608 ]] || { echo "At least 8 GB free space is needed for safe setup.";exit 1; }
PY=""
for candidate in /opt/homebrew/opt/python@3.12/bin/python3.12 python3.12 python3.13 python3.11; do
  if command -v "$candidate" >/dev/null 2>&1; then PY="$(command -v "$candidate")";break;fi
done
if [[ -z "$PY" && -x /opt/homebrew/bin/brew ]]; then
  HOMEBREW_NO_AUTO_UPDATE=1 /opt/homebrew/bin/brew install python@3.12
  PY=/opt/homebrew/opt/python@3.12/bin/python3.12
fi
[[ -n "$PY" ]] || { echo "Python 3.12 needed. The existing voice will remain in use.";exit 1; }
if [[ ! -x "$BASE/venv/bin/python3" ]]; then "$PY" -m venv "$BASE/venv";fi
VP="$BASE/venv/bin/python3"
if ! "$VP" -c 'from mlx_audio.tts.utils import load_model; import huggingface_hub, numpy' >/dev/null 2>&1;then
  echo "Installing private MLX audio runtime..."
  "$VP" -m pip install --disable-pip-version-check 'mlx-audio==0.3.0' 'huggingface_hub>=0.30,<2'
fi
cp "$HERE/ExpressiveWorker.py" "$BASE/ExpressiveWorker.py"
echo "Downloading expressive voice weights (2.31 GB once; partial downloads may resume)..."
"$VP" - "$BASE/model" <<'PY'
from huggingface_hub import snapshot_download
import sys
snapshot_download(repo_id="mlx-community/Qwen3-TTS-12Hz-1.7B-CustomVoice-4bit",
    local_dir=sys.argv[1],max_workers=2)
PY
TEST="$(mktemp -d "${TMPDIR:-/tmp}/aster-expressive.XXXXXXXX")"
trap 'rm -rf "$TEST"' EXIT
cat > "$TEST/job.json" <<'JSON'
{"text":"Hey. Nice to see you!","language":"en","character":"nova","mood":"happy","speed":0.97}
JSON
echo "Testing local speech. This can take a while on the first run."
"$VP" - "$BASE" "$TEST" <<'PY'
import subprocess,sys,wave
from pathlib import Path
base,job=map(Path,sys.argv[1:])
subprocess.run([sys.executable,str(base/"ExpressiveWorker.py"),str(base),str(job/"job.json")],check=True,timeout=300)
with wave.open(str(job/"speech.wav")) as a:
    assert a.getnchannels()==1 and a.getframerate()>8000 and a.getnframes()>a.getframerate()/2
    print("Expressive offline voice: PASS")
PY
touch "$BASE/ready"
echo "Expressive speech is ready; it will be chosen automatically for supported short replies."
