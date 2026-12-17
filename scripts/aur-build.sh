#!/usr/bin/env bash
# Reviewed AUR builds only. 3 = deliberately skipped, 1 = failed.
aur_confirm() {
    local pkg=$1 answer
    printf 'Build and install %s? [y/N] ' "$pkg" >&2
    if ! read -r answer </dev/tty; then
        echo 'No interactive terminal available; cannot approve AUR build.' >&2
        return 1
    fi
    [[ "$answer" == y || "$answer" == Y ]] || return 3
}

aur_review_and_build() (
    local pkg=$1 work=$2 rebuild=$3 rc=0 f fingerprint
    printf '\n=== %s: fetching AUR recipe (not application binaries) ===\n' "$pkg"
    if ! timeout --kill-after=5s 90s env GIT_TERMINAL_PROMPT=0 \
        git -c http.lowSpeedLimit=1024 -c http.lowSpeedTime=30 \
        clone --progress --depth 1 -- "https://aur.archlinux.org/$pkg.git" "$work/$pkg"; then
        printf 'FAIL: recipe fetch for %s failed or timed out (90 seconds maximum).\n' "$pkg" >&2
        return 1
    fi
    cd "$work/$pkg" || return 1
    echo "=== Review AUR recipe: $pkg ==="
    git log -1 --oneline || return 1
    cat PKGBUILD || return 1
    for f in *.install; do
        if [[ -f "$f" ]]; then cat "$f" || return 1; fi
    done
    aur_confirm "$pkg" || rc=$?
    if (( rc == 3 )); then
        echo "SKIP: $pkg (no source download or build)"
        return 3
    elif (( rc != 0 )); then
        return 1
    fi
    if [[ "$pkg" == 1password ]]; then
        echo 'Fetching 1Password signing key...'
        curl -fsSL --connect-timeout 10 --max-time 30 --retry 1 --retry-max-time 40 \
            https://downloads.1password.com/linux/keys/1password.asc -o "$work/1password.asc" || return 1
        fingerprint=$(gpg --batch --show-keys --with-colons "$work/1password.asc" | awk -F: '$1=="fpr" {print $10; exit}') || return 1
        [[ "$fingerprint" == 3FEF9748469ADBE15DA7CA80AC2D62742012EA22 ]] || {
            echo 'Unexpected 1Password signing fingerprint' >&2; return 1;
        }
        gpg --import "$work/1password.asc" || return 1
    fi
    echo "=== $pkg: downloading sources and building (large packages may take time) ==="
    if (( rebuild )); then
        makepkg -si || return 1
    else
        makepkg -si --needed || return 1
    fi
    echo "PASS: $pkg"
)
