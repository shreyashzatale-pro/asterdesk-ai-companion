#!/bin/bash
set -euo pipefail
[[ "$(uname -s)" == "Darwin" ]] || { echo "Run this on your Mac."; exit 1; }
app="$HOME/Applications/AsterDesk.app"
[[ -d "$app" ]] || { echo "Install AsterDesk first."; exit 1; }
action="${1:-toggle}"
case "$action" in wake|sleep|toggle|chat|quit) ;; *) echo "Usage: $0 [wake|sleep|toggle|chat|quit]"; exit 1;; esac
if ! pgrep -x AsterDesk >/dev/null 2>&1; then
  if [[ "$action" == "sleep" || "$action" == "quit" ]]; then echo "AsterDesk is already stopped."; exit 0; fi
  open "$app"; sleep 1
  [[ "$action" == "toggle" ]] && action="wake"
fi
open -g "asterdesk://$action"
echo "Command sent: $action"
