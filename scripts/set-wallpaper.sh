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
fi
echo 'Wallpaper saved for desktop and staged login theme. Log out and back in to reload it.'
