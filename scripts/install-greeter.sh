#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
theme=/usr/share/sddm/themes/aether
case "${1:---stage}" in
    --stage)
        sudo install -d -m 755 "$theme"
        sudo install -m 644 "$repo/config/sddm/Main.qml" "$repo/config/sddm/metadata.desktop" "$theme/"
        sudo install -m 644 "$config_home/aether/wallpaper.png" "$theme/background.png"
        echo "Aether greeter staged. Test before enabling."
        ;;
    --enable)
        [[ -f "$theme/Main.qml" && -f "$theme/background.png" ]] || { echo 'Stage the theme first.'; exit 1; }
        sudo install -d -m 755 /etc/sddm.conf.d
        printf '[Theme]\nCurrent=aether\n' | sudo tee /etc/sddm.conf.d/90-aether-theme.conf >/dev/null
        echo 'Aether theme enabled for next SDDM start. No service restarted.'
        ;;
    --disable)
        sudo rm -f /etc/sddm.conf.d/90-aether-theme.conf
        echo 'Aether theme override removed. No service restarted.'
        ;;
    *) echo 'Usage: install-greeter.sh --stage|--enable|--disable'; exit 2 ;;
esac
