#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
exec bash macos/Install.command "$@"
