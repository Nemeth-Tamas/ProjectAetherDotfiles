#!/usr/bin/env bash
set -euo pipefail
umask 077
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
apply=0; aur=1; dry=0; refresh=0; rebuild=0
usage() { printf '%s\n' 'Usage: bash apps.sh [--apply|--dry-run] [--no-aur] [--refresh-aur|--rebuild-aur]' 'Default: print package plan. --apply: install; AUR recipes require manual review.' 'Refresh: only missing or newer packages. Rebuild: explicitly rebuild managed AUR packages.'; }
while (( $# )); do
    case "$1" in
        --apply) apply=1 ;;
        --dry-run) dry=1 ;;
        --no-aur) aur=0 ;;
        --refresh-aur) refresh=1 ;;
        --rebuild-aur) refresh=1; rebuild=1 ;;
        --help|-h) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
    shift
done
(( !(apply && dry) )) || { echo 'Conflicting flags' >&2; exit 2; }
mapfile -t packages < <(grep -Ev '^[[:space:]]*(#|$)' "$repo/packages/apps.txt" | sort -u)
mapfile -t aur_packages < <(grep -Ev '^[[:space:]]*(#|$)' "$repo/packages/apps-aur.txt")
printf '=== AETHER APPLICATIONS ===\nOfficial packages:\n'
printf '  %s\n' "${packages[@]}"
if (( aur )); then printf 'AUR packages (review required):\n'; printf '  %s\n' "${aur_packages[@]}"; fi
(( apply )) || { echo 'Plan only. No changes made.'; exit 0; }
(( EUID != 0 )) || { echo 'Run as your desktop user, not root.' >&2; exit 1; }
source "$repo/scripts/platform.sh"
aether_require_supported_os
if [[ "$AETHER_OS" == nixos ]]; then
    echo 'On NixOS the applications belong to the system configuration (aether.apps); applying it.'
    exec bash "$repo/scripts/nixos.sh" switch
fi
source "$repo/scripts/lock.sh"
aether_lock
state="$HOME/.local/state/aether"
mkdir -p "$state"
log="$state/apps-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$log") 2>&1
sudo -v
sudo pacman -Syu --needed "${packages[@]}"
# dumpcap access without running the GUI as root.
sudo usermod -aG wireshark "$(id -un)"
if getent group uucp >/dev/null; then sudo usermod -aG uucp "$(id -un)"; fi
# Do not start DHCP/TFTP, Docker or any network service automatically.
if (( aur )); then
    source "$repo/scripts/aur-update-check.sh"
    source "$repo/scripts/aur-build.sh"
    work=$(mktemp -d)
    trap 'rm -rf -- "$work"' EXIT
    failed=()
    declined=()
    for pkg in "${aur_packages[@]}"; do
        if (( ! refresh )) && pacman -Q "$pkg" >/dev/null 2>&1; then echo "$pkg already installed; skipping"; continue; fi
        if (( refresh && ! rebuild )); then
            check_rc=0
            aur_needs_update "$pkg" || check_rc=$?
            case "$check_rc" in
                0) ;;
                1) continue ;;
                *) failed+=("$pkg"); continue ;;
            esac
        fi
        build_rc=0
        aur_review_and_build "$pkg" "$work" "$rebuild" || build_rc=$?
        case "$build_rc" in
            0) ;;
            3) declined+=("$pkg") ;;
            *) failed+=("$pkg") ;;
        esac
    done
    if (( ${#declined[@]} )); then
        printf 'SKIPPED by user: %s\n' "${declined[@]}"
    fi
    if (( ${#failed[@]} )); then
        printf 'FAILED: %s\n' "${failed[@]}"
        echo 'Official packages installed; rerun --apply --refresh-aur to retry missing/newer packages.'
        echo "Log: $log"
        exit 1
    fi
    if (( ${#declined[@]} )); then
        echo '=== APPLICATION INSTALL PARTIAL: AUR builds declined ==='
        echo "Log: $log"
        exit 3
    fi
fi
echo '=== APPLICATION INSTALL COMPLETE ==='
echo 'Log out and in for packet capture and serial group membership.'
echo "Log: $log"
