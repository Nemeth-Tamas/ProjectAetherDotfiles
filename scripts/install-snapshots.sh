#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
if [[ $(findmnt -n -o FSTYPE /) == btrfs && $(findmnt -n -o FSROOT /) == /@ && $(findmnt -n -o FSROOT --mountpoint /.snapshots) == /@snapshots && $(findmnt -n -o FSTYPE --mountpoint /boot) == vfat ]]; then
    sudo install -Dm755 "$repo/system/aether-snapshot" /usr/local/bin/aether-snapshot
    sudo install -Dm644 "$repo/system/aether-snapshot.service" /etc/systemd/system/aether-snapshot.service
    sudo install -Dm644 "$repo/system/aether-snapshot.timer" /etc/systemd/system/aether-snapshot.timer
    sudo install -Dm644 "$repo/system/10-aether-snapshot.hook" /etc/pacman.d/hooks/10-aether-snapshot.hook
    sudo systemctl daemon-reload
    sudo systemctl enable --now aether-snapshot.timer
    sudo /usr/local/bin/aether-snapshot daily
else
    echo 'Snapshot automation skipped: this is not the expected Aether Btrfs layout.'
fi
