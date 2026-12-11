#!/usr/bin/env bash
set -euo pipefail
while pgrep -u "$UID" -x hypridle >/dev/null; do
    source=$(busctl --system get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery 2>/dev/null || true)
    if [[ "$source" == "b true" ]]; then
        loginctl lock-session || true
        # Recheck external power immediately before requesting sleep.
        if [[ $(busctl --system get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery 2>/dev/null || true) == "b true" ]]; then
            systemctl suspend
        fi
        exit
    fi
    sleep 15
done
