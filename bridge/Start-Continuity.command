#!/bin/bash
set -euo pipefail
HERE="$HOME/Library/Application Support/AsterDesk/Continuity"
[[ -f "$HERE/continuity.py" ]] || { echo "Run Install-Continuity.command first."; exit 1; }
exec /usr/bin/python3 "$HERE/continuity.py" "$@"
