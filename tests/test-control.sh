#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"
mkdir -p "$HOME" "$tmp/project"
bash "$repo/aetherctl" --help | grep -q 'Aether Control'
bash "$repo/aetherctl" status | grep -q null
bash "$repo/aetherctl" diff | grep -q 'No deployment baseline'
cd "$tmp/project"
bash "$repo/aetherctl" nix init
cmp flake.nix "$repo/templates/nix/flake.nix"
if bash "$repo/aetherctl" nix init; then echo 'FAIL overwrites project' >&2; exit 1; fi
source "$repo/scripts/lock.sh"
aether_lock
if env -u AETHER_LOCK_HELD bash -c 'source "$1"; aether_lock' _ "$repo/scripts/lock.sh"; then
    echo 'FAIL concurrent lock' >&2; exit 1
fi
echo 'PASS CLI, Nix template non-overwrite and lock contention'
