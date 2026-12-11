#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
sudo install -Dm755 "$repo/system/aether-power" /usr/local/lib/aether/aether-power
sudo install -Dm644 "$repo/system/aether-power.service" /etc/systemd/system/aether-power.service
sudo install -Dm644 "$repo/system/aether-power.timer" /etc/systemd/system/aether-power.timer
sudo install -Dm644 "$repo/system/90-aether-power.conf" /etc/systemd/logind.conf.d/90-aether-power.conf
sudo systemctl daemon-reload
sudo systemctl enable --now power-profiles-daemon.service
sudo systemctl enable --now aether-power.timer
sudo rm -f /run/aether-power-source
sudo systemctl start aether-power.service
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
echo 'Logind lid policy takes effect after reboot. Existing SSH is not restarted.'
