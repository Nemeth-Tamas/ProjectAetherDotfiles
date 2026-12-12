#!/usr/bin/env bash
# Apply only pending provisioning changes, not on every Plasma login.
set -euo pipefail
state="$HOME/.local/state/aether"
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
[[ -e "$state/kde-appearance.pending" ]] || exit 0
[[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* ]] || exit 0
plasma-apply-colorscheme AetherTokyoNight
# Plasma shell may not yet be ready during autostart.
for ((i=0;i<20;i++)); do
    if plasma-apply-wallpaperimage "$config_home/aether/wallpaper.png"; then
        rm -f "$state/kde-appearance.pending"
        exit 0
    fi
    sleep 2
done
echo 'Aether: wallpaper application deferred until next Plasma login.' >&2
exit 1
