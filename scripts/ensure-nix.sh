#!/usr/bin/env bash
# Start the Nix daemon and make sure the store exists.
# The Arch nix package ships no tmpfiles rule for /nix/store, so on a fresh install
# every nix command fails with: opening file "/nix/store": No such file or directory.
set -euo pipefail
store=${AETHER_NIX_STORE:-/nix/store}
sudo systemctl enable --now nix-daemon.service
[[ -d "$store" ]] && exit 0
getent group nixbld >/dev/null || { echo 'Group nixbld is missing; reinstall the nix package.' >&2; exit 1; }
echo "Creating $store (not provided by the Arch nix package)."
sudo install -d -m 1775 -o root -g nixbld "$store"
sudo systemctl restart nix-daemon.service
