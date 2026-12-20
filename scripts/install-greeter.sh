#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
theme=/usr/share/sddm/themes/aether
source "$repo/scripts/platform.sh"
aether_detect_os
if [[ "$AETHER_OS" == nixos ]]; then
    # The theme itself is declared by the NixOS module; only the writable background is managed here.
    greeter=${AETHER_GREETER_DIR:-/var/lib/aether/greeter}
    case "${1:---stage}" in
        --stage)
            [[ -d "$greeter" ]] || { echo 'Greeter directory missing; switch to the Aether NixOS configuration first.' >&2; exit 1; }
            sudo install -m 644 "$config_home/aether/wallpaper.png" "$greeter/background.png"
            echo 'Aether greeter background staged. Takes effect at the next SDDM start.' ;;
        --enable) echo 'Aether greeter theme is enabled declaratively by the NixOS module.' ;;
        --disable) echo 'On NixOS, change services.displayManager.sddm.theme in your host configuration.' >&2; exit 1 ;;
        *) echo 'Usage: install-greeter.sh --stage|--enable|--disable'; exit 2 ;;
    esac
    exit 0
fi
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
