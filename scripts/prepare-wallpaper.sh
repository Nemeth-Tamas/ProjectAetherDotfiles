#!/usr/bin/env bash
# Resolve the shared wallpaper without requiring a graphical session.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
dir="${XDG_CONFIG_HOME:-$HOME/.config}/aether"
mkdir -p "$dir"
tmp=$(mktemp -d "$dir/.wallpaper.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
url='https://images.unsplash.com/photo-1660477703315-516fe0575770?w=2560&q=95'
convert_image() {
    magick "$1"[0] -auto-orient -resize '2560x1600>' -strip "$2"
}
if [[ -f "$dir/wallpaper-custom.png" ]]; then
    convert_image "$dir/wallpaper-custom.png" "$tmp/wallpaper.png"
    echo 'Wallpaper: preserved custom PNG'
elif [[ -f "$dir/wallpaper-custom.jpg" ]]; then
    convert_image "$dir/wallpaper-custom.jpg" "$tmp/wallpaper.png"
    echo 'Wallpaper: preserved custom JPEG'
else
    if ! [[ -s "$dir/wallpaper-default.png" ]] || ! convert_image "$dir/wallpaper-default.png" "$tmp/wallpaper.png"; then
        if curl -fL --connect-timeout 8 --max-time 45 --retry 1 --max-filesize 30000000 "$url" -o "$tmp/photo.jpg" &&
           convert_image "$tmp/photo.jpg" "$tmp/wallpaper.png"; then
            install -m 644 "$tmp/wallpaper.png" "$dir/wallpaper-default.png"
            echo 'Wallpaper: downloaded Tokyo Night photo'
        else
            echo 'Wallpaper: download unavailable; using bundled SVG fallback' >&2
            rsvg-convert "$repo/config/wallpaper.svg" -o "$tmp/wallpaper.png"
        fi
    else
        echo 'Wallpaper: cached Tokyo Night photo'
    fi
fi
chmod 644 "$tmp/wallpaper.png"
if ! cmp -s "$tmp/wallpaper.png" "$dir/wallpaper.png"; then
    mv -f "$tmp/wallpaper.png" "$dir/wallpaper.png"
fi
