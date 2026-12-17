#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
(( EUID != 0 )) || { echo 'Run as normal user.' >&2; exit 1; }
case "${1:-}" in
    setup)
        [[ $# == 2 && $2 == --apply ]] || { echo 'Use nix setup --apply to install and enable Nix.'; exit 2; }
        source /etc/os-release
        [[ "$ID" == arch ]] || { echo 'Arch Linux required.'; exit 1; }
        source "$repo/scripts/lock.sh"
        aether_lock
        sudo pacman -Syu --needed nix
        if getent group nix-users >/dev/null; then sudo usermod -aG nix-users "$(id -un)"; fi
        sudo systemctl enable --now nix-daemon.service
        echo 'Nix installed. Log out and back in if group membership changed.'
        ;;
    status)
        [[ $# == 1 ]] || exit 2
        nix --version
        systemctl is-active nix-daemon.service
        ;;
    init)
        [[ $# == 1 ]] || exit 2
        # noclobber prevents overwriting an existing project file/symlink.
        (set -o noclobber; cat "$repo/templates/nix/flake.nix" > flake.nix)
        echo 'Review flake.nix, then run nix --extra-experimental-features "nix-command flakes" flake lock.'
        echo 'In a Git checkout, git add flake.nix before locking; commit flake.lock for reproducibility.'
        ;;
    develop)
        shift
        exec nix --extra-experimental-features 'nix-command flakes' develop "$@" ;;
    *) echo 'Usage: nix-project.sh setup --apply|status|init|develop [args...]'; exit 2 ;;
esac
