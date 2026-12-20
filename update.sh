#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
usage() {
    printf '%s\n' \
        'Usage: update.sh [--all|--system|--desktop|--apps] [--shell sidebar|waybar]' \
        '       update.sh --help' \
        'Default / --all: pull main, upgrade and redeploy the saved desktop, then update applications (including reviewed AUR updates).' \
        '--system: official Arch packages only (NixOS: update all flake inputs and switch).' \
        '--desktop: pull main and redeploy the saved desktop profile.' \
        '--apps: pull main and update engineering applications.' \
        '--shell: with --all or --desktop on Hyprland, make sidebar or waybar the default desktop shell (default: keep the saved one).'
}
mode=--all
shell_override=
mode_set=0
while (( $# )); do
    case "$1" in
        --help|-h) usage; exit 0 ;;
        --all|--system|--desktop|--apps)
            (( mode_set == 0 )) || { usage >&2; exit 2; }
            mode=$1; mode_set=1; shift ;;
        --shell)
            [[ $# -ge 2 && ( "$2" == sidebar || "$2" == waybar ) ]] || { echo '--shell needs sidebar or waybar' >&2; usage >&2; exit 2; }
            shell_override=$2; shift 2 ;;
        *) echo 'Unknown update option' >&2; usage >&2; exit 2 ;;
    esac
done
if [[ -n "$shell_override" && ( "$mode" == --system || "$mode" == --apps ) ]]; then
    echo '--shell only applies to --all or --desktop' >&2; usage >&2; exit 2
fi
(( EUID != 0 )) || { echo 'Run as your desktop user, not root.'; exit 1; }

source "$repo/scripts/lock.sh"
aether_lock
source "$repo/scripts/platform.sh"
aether_detect_os

sync_repo() {
    [[ $(git -C "$repo" branch --show-current) == main ]] || { echo 'Switch to main before updating.' >&2; exit 1; }
    [[ -z $(git -C "$repo" status --porcelain) ]] || { echo 'Working tree is dirty; review local changes.' >&2; exit 1; }
    git -C "$repo" pull --ff-only origin main
    [[ $(git -C "$repo" rev-parse HEAD) == "$(git -C "$repo" rev-parse origin/main)" ]] || {
        echo 'Local HEAD differs from origin/main; refusing deployment.' >&2; exit 1;
    }
}

load_profile() {
    local state="$HOME/.local/state/aether/profile"
    [[ -r "$state" ]] || { echo 'No saved profile. Run bootstrap.sh --apply with explicit options first.' >&2; exit 1; }
    profile=$(sed -n 's/^profile=//p' "$state")
    locale=$(sed -n 's/^locale=//p' "$state")
    keyboard=$(sed -n 's/^keyboard=//p' "$state")
    shell=$(sed -n 's/^shell=//p' "$state" | tail -n 1)
    case "$profile" in
        bare-metal) flag=--bare-metal ;;
        vm) flag=--vm ;;
        *) echo 'Invalid saved profile' >&2; exit 1 ;;
    esac
    case "$locale" in
        en_US.UTF-8|en_GB.UTF-8|hu_HU.UTF-8) ;;
        *) echo 'Invalid saved locale' >&2; exit 1 ;;
    esac
    case "$keyboard" in
        hu|us|gb|de) ;;
        *) echo 'Invalid saved keyboard' >&2; exit 1 ;;
    esac
    # The shell choice exists for Hyprland only; an unset or unknown saved value means the default.
    if [[ "$profile" == bare-metal ]]; then
        if [[ -n "$shell_override" ]]; then shell=$shell_override; fi
        case "$shell" in sidebar|waybar) ;; *) shell=sidebar ;; esac
        export AETHER_SHELL=$shell
    elif [[ -n "$shell_override" ]]; then
        echo '--shell applies to the Hyprland (bare-metal) profile only' >&2; exit 1
    else
        unset AETHER_SHELL
    fi
}
case "$mode" in
    --system)
        if [[ "$AETHER_OS" == nixos ]]; then
            # Equivalent of a full Arch upgrade: update every flake input, including nixpkgs.
            bash "$repo/scripts/nixos.sh" upgrade
        else
            sudo pacman -Syu
        fi
        ;;
    --all|--desktop)
        load_profile
        echo '=== AETHER: SYNC REPOSITORY ==='
        sync_repo
        echo "=== AETHER: SYSTEM AND DESKTOP ($profile) ==="
        # Bootstrap performs a full official package upgrade and backs up managed files.
        # On NixOS that means updating all flake inputs before switching.
        AETHER_NIXOS_UPGRADE=1 bash "$repo/bootstrap.sh" "$flag" --locale "$locale" --keyboard "$keyboard" --apply
        if [[ "$mode" == --all && "$AETHER_OS" == nixos ]]; then
            echo 'Applications are part of the NixOS system configuration; already applied.'
        elif [[ "$mode" == --all ]]; then
            echo '=== AETHER: APPLICATIONS ==='
            apps_rc=0
            bash "$repo/apps.sh" --apply --refresh-aur || apps_rc=$?
            if (( apps_rc == 3 )); then
                echo '=== AETHER UPDATE PARTIAL: desktop updated; AUR builds declined ==='
                exit 3
            elif (( apps_rc != 0 )); then
                exit "$apps_rc"
            fi
        fi
        echo '=== AETHER UPDATE COMPLETE ==='
        echo 'Review any restart requirements; no reboot is performed automatically.'
        ;;
    --apps)
        sync_repo
        if [[ "$AETHER_OS" == nixos ]]; then exec bash "$repo/scripts/nixos.sh" switch; fi
        exec bash "$repo/apps.sh" --apply --refresh-aur
        ;;
esac
