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
source /etc/os-release
[[ "$ID" == arch ]] || { echo 'Arch Linux required.' >&2; exit 1; }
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
    work=$(mktemp -d)
    trap 'rm -rf -- "$work"' EXIT
    failed=()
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
        if ! git clone --depth 1 -- "https://aur.archlinux.org/$pkg.git" "$work/$pkg"; then failed+=("$pkg"); continue; fi
        (
            cd "$work/$pkg"
            echo "=== Review AUR recipe: $pkg ==="
            git log -1 --oneline
            cat PKGBUILD
            for f in *.install; do [[ ! -f "$f" ]] || cat "$f"; done
            read -r -p "Build and install $pkg? [y/N] " confirm </dev/tty || exit 1
            [[ "$confirm" == y || "$confirm" == Y ]] || exit 1
            if [[ "$pkg" == 1password ]]; then
                curl -fsSL https://downloads.1password.com/linux/keys/1password.asc -o "$work/1password.asc" || exit 1
                fingerprint=$(gpg --batch --show-keys --with-colons "$work/1password.asc" | awk -F: '$1=="fpr" {print $10; exit}')
                [[ "$fingerprint" == 3FEF9748469ADBE15DA7CA80AC2D62742012EA22 ]] || { echo 'Unexpected 1Password signing fingerprint' >&2; exit 1; }
                gpg --import "$work/1password.asc" || exit 1
            fi
            if (( rebuild )); then makepkg -si; else makepkg -si --needed; fi
        ) || failed+=("$pkg")
    done
    if (( ${#failed[@]} )); then
        printf 'AUR packages not completed: %s\n' "${failed[@]}"
        echo 'Official packages installed; rerun --apply --refresh-aur to retry.'
        echo "Log: $log"
        exit 1
    fi
fi
echo '=== APPLICATION INSTALL COMPLETE ==='
echo 'Log out and in for packet capture and serial group membership.'
echo "Log: $log"
