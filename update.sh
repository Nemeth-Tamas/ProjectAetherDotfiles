#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
[[ $# -le 1 ]] || { echo 'Usage: update.sh [--system|--desktop|--apps|--help]'; exit 2; }
(( EUID != 0 )) || { echo 'Run as your desktop user, not root.'; exit 1; }
case "${1:---system}" in
    --system)
        sudo pacman -Syu
        ;;
    --desktop)
        state="$HOME/.local/state/aether/profile"
        [[ -r "$state" ]] || { echo 'No saved profile. Run bootstrap.sh --apply with explicit options first.'; exit 1; }
        profile=$(sed -n 's/^profile=//p' "$state")
        locale=$(sed -n 's/^locale=//p' "$state")
        keyboard=$(sed -n 's/^keyboard=//p' "$state")
        case "$profile" in bare-metal) flag=--bare-metal ;; vm) flag=--vm ;; *) echo 'Invalid saved profile'; exit 1;; esac
        git -C "$repo" pull --ff-only origin main
        exec bash "$repo/bootstrap.sh" "$flag" --locale "$locale" --keyboard "$keyboard" --apply
        ;;
    --apps)
        git -C "$repo" pull --ff-only origin main
        exec bash "$repo/apps.sh" --apply --refresh-aur
        ;;
    --help|-h)
        echo 'Usage: update.sh [--system|--desktop|--apps|--help]'
        echo 'System: pacman. Desktop: pull and redeploy saved profile. Apps: official packages plus reviewed AUR updates.'
        ;;
    *) echo 'Unknown update option' >&2; exit 2 ;;
esac
