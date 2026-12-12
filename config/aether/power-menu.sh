#!/usr/bin/env bash
set -euo pipefail
case "${1:-}" in
    shutdown) label="Shut down"; verb=poweroff ;;
    reboot) label="Restart"; verb=reboot ;;
    *) printf 'Usage: aether-power-menu shutdown|reboot\n' >&2; exit 2 ;;
esac
config="${XDG_CONFIG_HOME:-$HOME/.config}"
# Cancel is the first row; Escape, empty input, errors and arbitrary text never trigger power actions.
choice=$(printf 'Cancel\n%s\n' "$label" | rofi -dmenu -i -no-custom -selected-row 0 -p "$label Aether?" -mesg 'Save your work before continuing.' -theme "$config/rofi/confirm.rasi") || exit 0
[[ "$choice" == "$label" ]] || exit 0
# Respect systemd/logind authorization and shutdown inhibitors; never force the action.
if ! systemctl "$verb"; then
    command -v notify-send >/dev/null && notify-send 'Aether' "$label failed or was blocked." || true
    exit 1
fi
