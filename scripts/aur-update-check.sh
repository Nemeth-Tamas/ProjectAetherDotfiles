#!/usr/bin/env bash
# Return 0 for install/upgrade, 1 for already current, 2 for lookup failure.
# Read metadata only; never source an unreviewed PKGBUILD to compare versions.
aur_needs_update() {
    local pkg=$1 installed response remote comparison
    if ! installed=$(pacman -Q -- "$pkg" 2>/dev/null); then
        printf '%s: not installed; installation needed.\n' "$pkg"
        return 0
    fi
    installed="${installed#* }"
    printf '%s: checking AUR metadata...\n' "$pkg"
    if ! response=$(curl -fsS --connect-timeout 10 --max-time 30 --retry 1 --retry-max-time 40 --get \
        --data-urlencode "arg[]=$pkg" https://aur.archlinux.org/rpc/v5/info); then
        printf '%s: AUR lookup failed; not rebuilding blindly.\n' "$pkg" >&2
        return 2
    fi
    if ! remote=$(jq -er --arg pkg "$pkg" '.results[] | select(.Name == $pkg) | .Version | select(type == "string" and length > 0)' <<< "$response"); then
        printf '%s: no usable AUR version returned.\n' "$pkg" >&2
        return 2
    fi
    if ! comparison=$(vercmp "$installed" "$remote"); then
        return 2
    fi
    case "$comparison" in
        -1) printf '%s: update available (%s -> %s).\n' "$pkg" "$installed" "$remote"; return 0 ;;
        0|1) printf '%s: already current (%s; AUR %s), skipping.\n' "$pkg" "$installed" "$remote"; return 1 ;;
        *) printf '%s: invalid version comparison.\n' "$pkg" >&2; return 2 ;;
    esac
}
