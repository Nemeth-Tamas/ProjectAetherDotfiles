#!/usr/bin/env bash
# NixOS system layer for Project Aether. The machine-specific host flake lives outside the
# repository (default ~/.config/aether/nixos); this script renders it and switches to it.
# Evaluation runs as the desktop user; only activation uses sudo (nixos-rebuild --sudo).
set -euo pipefail
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
usage() {
    cat <<'HELP'
Usage: nixos.sh init PROFILE LOCALE KEYBOARD   Render the host flake and aether.nix only
       nixos.sh apply PROFILE LOCALE KEYBOARD  init, refresh the aether input, switch
       nixos.sh switch                         Refresh the aether input and switch
       nixos.sh upgrade                        Update every flake input (nixpkgs too) and switch
       nixos.sh status                         Show host flake, lock and active system
Set AETHER_NIXOS_UPGRADE=1 to make apply update all inputs (done by update.sh).
HELP
}
(( EUID != 0 )) || die 'Run as your normal desktop user.'
source "$repo/scripts/platform.sh"
aether_detect_os
[[ "$AETHER_OS" == nixos ]] || die 'NixOS required.'
source "$repo/scripts/lock.sh"
aether_lock

host_dir=${AETHER_HOST_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/aether/nixos}
source_dir=${AETHER_NIXOS_SOURCE:-/etc/nixos}
export NIX_CONFIG="${NIX_CONFIG:+$NIX_CONFIG$'\n'}experimental-features = nix-command flakes"
host=$(< /proc/sys/kernel/hostname)
marker='Project Aether host flake'

check_values() {
    case "$1" in bare-metal|vm) ;; *) die "Invalid profile: $1" ;; esac
    case "$2" in en_US.UTF-8|en_GB.UTF-8|hu_HU.UTF-8) ;; *) die "Invalid locale: $2" ;; esac
    case "$3" in hu|us|gb|de) ;; *) die "Invalid keyboard: $3" ;; esac
}

write_file() { # write_file DEST (content on stdin); atomic, keeps mode 644
    local dest=$1 tmp
    tmp=$(mktemp "$(dirname "$dest")/.aether.XXXXXXXX")
    cat > "$tmp"
    chmod 644 "$tmp"
    mv -fT -- "$tmp" "$dest"
}

init_host() {
    local profile=$1 locale=$2 keyboard=$3 f
    check_values "$profile" "$locale" "$keyboard"
    [[ "$repo" =~ ^[A-Za-z0-9_./-]+$ && "$host" =~ ^[A-Za-z0-9.-]+$ ]] || die 'Repository path or hostname has unsupported characters.'
    [[ -f "$source_dir/configuration.nix" || -f "$host_dir/configuration.nix" ]] ||
        die "No NixOS configuration found at $source_dir/configuration.nix; install NixOS first."
    mkdir -p -m 700 "$host_dir"
    # Copied once: after this the host directory owns the machine configuration.
    for f in configuration.nix hardware-configuration.nix; do
        if [[ ! -e "$host_dir/$f" && -f "$source_dir/$f" ]]; then cp -- "$source_dir/$f" "$host_dir/$f"; fi
    done
    if [[ -e "$host_dir/flake.nix" ]] && ! grep -Fq "$marker" "$host_dir/flake.nix"; then
        die "$host_dir/flake.nix is not managed by Aether; import nixosModules.default there manually."
    fi
    sed -e "s|@REPO@|$repo|g" -e "s|@HOSTNAME@|$host|g" "$repo/templates/nixos-host/flake.nix" | write_file "$host_dir/flake.nix"
    {
        printf '# Managed by Project Aether (scripts/nixos.sh). Change these through bootstrap.sh.\n'
        printf '{\n  aether = {\n    enable = true;\n    profile = "%s";\n    user = "%s";\n    locale = "%s";\n    keyboard = "%s";\n  };\n}\n' \
            "$profile" "$USER" "$locale" "$keyboard"
    } | write_file "$host_dir/aether.nix"
    echo "Host flake: $host_dir#$host"
}

refresh_lock() { # refresh_lock aether|all
    if [[ ! -e "$host_dir/flake.lock" ]]; then
        nix flake lock "$host_dir"
    elif [[ "$1" == all ]]; then
        nix flake update --flake "$host_dir"
    else
        nix flake update aether --flake "$host_dir"
    fi
}

switch_system() {
    [[ -f "$host_dir/flake.nix" ]] || die "No host flake at $host_dir; run bootstrap.sh --apply first."
    nixos-rebuild switch --flake "$host_dir#$host" --sudo
}

case "${1:-}" in
    init)
        [[ $# == 4 ]] || { usage >&2; exit 2; }
        init_host "$2" "$3" "$4" ;;
    apply)
        [[ $# == 4 ]] || { usage >&2; exit 2; }
        init_host "$2" "$3" "$4"
        if [[ "${AETHER_NIXOS_UPGRADE:-}" == 1 ]]; then refresh_lock all; else refresh_lock aether; fi
        switch_system ;;
    switch)
        [[ $# == 1 ]] || { usage >&2; exit 2; }
        refresh_lock aether
        switch_system ;;
    upgrade)
        [[ $# == 1 ]] || { usage >&2; exit 2; }
        refresh_lock all
        switch_system ;;
    status)
        [[ $# == 1 ]] || { usage >&2; exit 2; }
        echo "Host flake: $host_dir#$host"
        if [[ -f /etc/aether/system.json ]]; then cat /etc/aether/system.json; else echo 'Aether NixOS module not active on this system.'; fi
        readlink -f /run/current-system 2>/dev/null || true
        if [[ -f "$host_dir/flake.lock" ]]; then
            python3 -c 'import json,sys; n=json.load(open(sys.argv[1]))["nodes"]
for k,v in sorted(n.items()):
    l=v.get("locked")
    if l: print("lock %-10s %s" % (k, l.get("rev") or l.get("narHash","")))' "$host_dir/flake.lock"
        fi ;;
    --help|-h) usage ;;
    *) usage >&2; exit 2 ;;
esac
