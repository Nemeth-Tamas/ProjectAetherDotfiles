#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export PATH="$tmp:$PATH" AETHER_TEST_LOG="$tmp/actions"
cat > "$tmp/rofi" <<'STUB'
#!/usr/bin/env bash
cat >/dev/null
printf '%s\n' "${AETHER_TEST_CHOICE:-}"
exit "${AETHER_TEST_ROFI_RC:-0}"
STUB
cat > "$tmp/systemctl" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$AETHER_TEST_LOG"
STUB
chmod +x "$tmp/rofi" "$tmp/systemctl"
menu=config/aether/power-menu.sh
export AETHER_TEST_CHOICE=Cancel
bash "$menu" shutdown
[[ ! -e "$AETHER_TEST_LOG" ]]
export AETHER_TEST_ROFI_RC=1 AETHER_TEST_CHOICE='Shut down'
bash "$menu" shutdown
[[ ! -e "$AETHER_TEST_LOG" ]]
export AETHER_TEST_ROFI_RC=0 AETHER_TEST_CHOICE='something else'
bash "$menu" reboot
[[ ! -e "$AETHER_TEST_LOG" ]]
export AETHER_TEST_CHOICE='Shut down'
bash "$menu" shutdown
export AETHER_TEST_CHOICE=Restart
bash "$menu" reboot
[[ $(cat "$AETHER_TEST_LOG") == $'poweroff\nreboot' ]]
if bash "$menu" invalid; then echo 'FAIL invalid action accepted'; exit 1; fi
echo 'PASS power menu: cancel, Escape, arbitrary input, shutdown, reboot, invalid action (mocked)'
