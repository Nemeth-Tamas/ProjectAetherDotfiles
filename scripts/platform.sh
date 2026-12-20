#!/usr/bin/env bash
# Source this file. aether_detect_os sets AETHER_OS to arch, nixos or empty (unsupported).
# AETHER_OS_RELEASE overrides the os-release path (used by the regression tests).
aether_detect_os() {
    local id
    id=$(
        ID=
        # shellcheck disable=SC1090
        . "${AETHER_OS_RELEASE:-/etc/os-release}" 2>/dev/null || true
        printf '%s' "${ID:-}"
    )
    case "$id" in
        arch|nixos) AETHER_OS=$id ;;
        *) AETHER_OS= ;;
    esac
}
aether_require_supported_os() {
    aether_detect_os
    [[ -n "$AETHER_OS" ]] || { echo 'Arch Linux or NixOS required.' >&2; exit 1; }
}
