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
echo 'Logind lid policy takes effect after reboot. Existing SSH is not restarted.'
