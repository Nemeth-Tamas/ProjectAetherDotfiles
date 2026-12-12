#!/usr/bin/env bash
# Read-only acceptance report. Does not suspend, power off, change profiles or create snapshots.
set -u
echo '=== AETHER POWER ==='
powerprofilesctl list
powerprofilesctl get
busctl --system get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery
brightnessctl -c backlight info
systemctl is-enabled aether-power.timer aether-snapshot.timer
systemctl is-active aether-power.timer aether-snapshot.timer
journalctl -u aether-power.service -b -n 12 --no-pager
systemd-analyze cat-config systemd/logind.conf | grep -E '^HandleLidSwitch|^IdleAction'
echo '=== SNAPSHOT LAYOUT ==='
for target in / /.snapshots /boot; do findmnt --mountpoint "$target" -o TARGET,SOURCE,FSTYPE,FSROOT; done
systemctl list-timers aether-snapshot.timer --no-pager
sudo bash -c '
    shopt -s nullglob
    for d in /.snapshots/*/; do
        if [[ -f "$d/info" && -f "$d/boot.tar" && -d "$d/root" ]]; then
            printf "%s: " "$d"
            btrfs property get -ts "$d/root" ro
            if tar -tf "$d/boot.tar" >/dev/null; then echo "EFI archive readable"; else echo "EFI archive INVALID"; fi
        else
            printf "Incomplete snapshot: %s\n" "$d"
        fi
    done
'
echo '=== SYSTEM ==='
systemctl --failed --no-pager
echo '=== ROUTER LAB INVENTORY (read only) ==='
ip -br link
ip -br addr
ip -4 route
nmcli -f DEVICE,TYPE,STATE,CONNECTION device status
lsusb
for tool in dnsmasq in.tftpd tcpdump dumpcap ethtool; do
    command -v "$tool" || printf 'Not found: %s\n' "$tool"
done
echo '=== END REPORT ==='
echo 'Physical idle suspend, USB-C detection and restore remain manual acceptance tests.'
