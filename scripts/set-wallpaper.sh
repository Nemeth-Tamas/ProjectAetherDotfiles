#!/usr/bin/env bash
set -euo pipefail
[[ $# == 1 && -f "$1" ]] || { echo 'Usage: set-wallpaper.sh /path/to/photo.jpg'; exit 2; }
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
mkdir -p "$config_home/aether"
tmp=$(mktemp --suffix=.png "$config_home/aether/.wallpaper.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
magick "$1"[0] -auto-orient -resize '2560x1600>' -strip "$tmp"
chmod 644 "$tmp"
cp "$tmp" "$config_home/aether/wallpaper-custom.png"
mv -f "$tmp" "$config_home/aether/wallpaper.png"
if [[ -f /usr/share/sddm/themes/aether/Main.qml ]]; then
    sudo install -m 644 "$config_home/aether/wallpaper.png" /usr/share/sddm/themes/aether/background.png
elif [[ -d /var/lib/aether/greeter ]]; then
    # NixOS: the theme lives in the store and links to this writable background.
    sudo install -m 644 "$config_home/aether/wallpaper.png" /var/lib/aether/greeter/background.png
fi
if [[ -f "$HOME/.local/bin/aether-kde-appearance" ]]; then
    mkdir -p "$HOME/.local/state/aether"
    touch "$HOME/.local/state/aether/kde-appearance.pending"
    if [[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* && -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]]; then
        plasma-apply-wallpaperimage "$config_home/aether/wallpaper.png" || true
    fi
elif [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    hyprctl hyprpaper wallpaper ",$config_home/aether/wallpaper.png,cover" || true
fi
echo 'Wallpaper saved for desktop and staged login theme. Log out and back in if not refreshed.'
