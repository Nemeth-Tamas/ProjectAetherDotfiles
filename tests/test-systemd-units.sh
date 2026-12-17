#!/usr/bin/env bash
# Verify system unit syntax and executable references without installing them.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
for exe in aether-charge aether-snapshot aether-power; do
    install -m 755 "system/$exe" "$tmp/bin/$exe"
done
for f in system/*.service system/*.timer; do
    sed -e "s|/usr/local/bin/aether-charge|$tmp/bin/aether-charge|" \
        -e "s|/usr/local/bin/aether-snapshot|$tmp/bin/aether-snapshot|" \
        -e "s|/usr/local/lib/aether/aether-power|$tmp/bin/aether-power|" "$f" > "$tmp/${f##*/}"
done
systemd-analyze verify "$tmp"/*.service "$tmp"/*.timer
echo 'PASS staged systemd units (no services started)'
