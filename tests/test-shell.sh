#!/usr/bin/env bash
# Exercise aether-shell with stub qs/waybar/hyprctl; no compositor or Quickshell needed.
set -euo pipefail
cd "$(dirname "$0")/.."
(( EUID != 0 )) || { echo 'Run shell tests as a non-root user.' >&2; exit 1; }
tmp=$(mktemp -d)
cleanup() {
    local f
    for f in "$tmp"/run/aether-shell/*.pid; do
        [[ -r "$f" ]] && kill "$(< "$f")" 2>/dev/null || true
    done
    rm -rf "$tmp"
}
trap cleanup EXIT
mkdir -p "$tmp/bin" "$tmp/home/.local/state/aether" "$tmp/home/.config/quickshell/aether" "$tmp/run"
touch "$tmp/home/.config/quickshell/aether/shell.qml"
export HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp/run" XDG_CONFIG_HOME="$tmp/home/.config"
export PATH="$tmp/bin:$PATH" AETHER_TEST_LOG="$tmp/actions" AETHER_SHELL_TRIES=6 AETHER_SHELL_INTERVAL=0.05
unset HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY
cat > "$tmp/bin/qs" <<'STUB'
#!/usr/bin/env bash
case "$*" in
    '-c aether ipc call shell ping') [[ -e "$AETHER_TEST_UP" ]] && echo pong; exit 0 ;;
    '-c aether ipc call shell mode') [[ -e "$AETHER_TEST_UP" ]] && cat "$AETHER_TEST_UP"; exit 0 ;;
    '-c aether ipc call overview '*) printf 'qs %s\n' "$*" >> "$AETHER_TEST_LOG"; exit 0 ;;
    'kill -c aether') rm -f "$AETHER_TEST_UP"; exit 0 ;;
    '-c aether')
        printf 'qs launch %s\n' "${AETHER_SHELL_MODE:-unset}" >> "$AETHER_TEST_LOG"
        [[ -z "${AETHER_TEST_QS_FAIL:-}" ]] || exit 1
        printf '%s' "$AETHER_SHELL_MODE" > "$AETHER_TEST_UP"
        exec sleep 20 ;;
esac
exit 0
STUB
cat > "$tmp/bin/waybar" <<'STUB'
#!/usr/bin/env bash
printf 'waybar launch\n' >> "$AETHER_TEST_LOG"
exec sleep 20
STUB
cat > "$tmp/bin/hyprctl" <<'STUB'
#!/usr/bin/env bash
printf 'hyprctl %s\n' "$*" >> "$AETHER_TEST_LOG"
STUB
printf '#!/usr/bin/env bash\nexit 1\n' > "$tmp/bin/pgrep"
printf '#!/usr/bin/env bash\nexit 0\n' > "$tmp/bin/pkill"
chmod +x "$tmp/bin/"*
export AETHER_TEST_UP="$tmp/qs-up"
state="$HOME/.local/state/aether/profile"
shellcmd=(bash config/aether/shell.sh)
: > "$AETHER_TEST_LOG"

fail() { printf 'FAIL %s\n' "$1"; [[ ! -r "$tmp/out" ]] || cat "$tmp/out"; cat "$AETHER_TEST_LOG" "$state" 2>/dev/null || true; exit 1; }
run() { rc=0; "${shellcmd[@]}" "$@" > "$tmp/out" 2>&1 || rc=$?; }
expect_rc() { [[ "$rc" == "$1" ]] || fail "$2: exit $rc (expected $1)"; }
expect_out() { grep -Fxq -- "$1" "$tmp/out" || fail "$2: missing line '$1'"; }
expect_state() { grep -Fxq -- "$1" "$state" || fail "$2: state lacks '$1'"; }
expect_log() { # background stubs log asynchronously, so allow a moment
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        grep -Fxq -- "$1" "$AETHER_TEST_LOG" && return 0
        sleep 0.1
    done
    fail "$2: log lacks '$1'"
}
no_log() { ! grep -Fq -- "$1" "$AETHER_TEST_LOG" || fail "$2: log has '$1'"; }
reset() { : > "$AETHER_TEST_LOG"; rm -f "$AETHER_TEST_UP"; }
pass() { printf 'PASS shell %s\n' "$1"; }

run status; expect_rc 0 status-empty; expect_out shell=waybar status-empty; expect_out running=none status-empty
expect_out overview=unavailable status-empty
pass status-default-is-waybar
run set sidebar; expect_rc 1 set-no-profile
pass set-needs-profile
printf 'profile=vm\nlocale=en_US.UTF-8\nkeyboard=us\n' > "$state"
run set waybar; expect_rc 1 set-vm
pass set-rejects-vm
printf 'profile=bare-metal\nlocale=en_US.UTF-8\nkeyboard=hu\n' > "$state"
run set bogus; expect_rc 2 set-invalid
run overview sideways; expect_rc 2 overview-invalid
run nonsense; expect_rc 2 unknown-command
pass invalid-arguments
run set sidebar; expect_rc 0 set-offline; expect_state shell=sidebar set-offline; expect_state profile=bare-metal set-offline
expect_state keyboard=hu set-offline; expect_out 'Takes effect at the next Hyprland login.' set-offline
run set waybar; run set waybar; [[ $(grep -c '^shell=' "$state") == 1 ]] || fail 'shell= line duplicated'
pass set-saves-default-once

export HYPRLAND_INSTANCE_SIGNATURE=test
# Default shell: Waybar plus the overview daemon in waybar mode.
reset; run start; expect_rc 0 start-waybar; expect_log 'waybar launch' start-waybar; expect_log 'qs launch waybar' start-waybar
run status; expect_out running=waybar status-waybar; expect_out overview=available status-waybar
pass start-waybar-with-overview

run overview; expect_rc 0 overview-waybar; expect_log 'qs -c aether ipc call overview toggle' overview-waybar
run overview open; expect_log 'qs -c aether ipc call overview open' overview-open
pass overview-works-with-waybar

reset; run toggle; expect_rc 0 toggle-sidebar; expect_state shell=sidebar toggle-sidebar; expect_log 'qs launch sidebar' toggle-sidebar
run status; expect_out running=sidebar status-sidebar
[[ $(< "$AETHER_TEST_UP") == sidebar ]] || fail 'overview daemon not restarted in sidebar mode'
pass toggle-to-sidebar-restarts-quickshell
run overview; expect_log 'qs -c aether ipc call overview toggle' overview-sidebar
pass overview-works-with-sidebar

reset; run toggle; expect_rc 0 toggle-waybar; expect_state shell=waybar toggle-waybar; expect_log 'qs launch waybar' toggle-waybar
[[ $(< "$AETHER_TEST_UP") == waybar ]] || fail 'quickshell not back in waybar mode'
run status; expect_out running=waybar status-back
pass toggle-back-to-waybar

run stop; expect_rc 0 stop; [[ ! -e "$AETHER_TEST_UP" ]] || fail 'quickshell survived stop'
run overview; expect_rc 0 overview-down
pass overview-without-quickshell-is-silent

# Quickshell failing: Waybar default keeps its bar; sidebar default falls back to Waybar.
export AETHER_TEST_QS_FAIL=1
reset; run start; expect_rc 0 waybar-no-overview; expect_log 'waybar launch' waybar-no-overview
expect_log 'hyprctl notify 3 6000 rgb(f7768e) Aether workspace overview failed to start. See ~/.local/state/aether/shell.log' waybar-no-overview
pass waybar-survives-quickshell-failure
run set sidebar; expect_rc 1 set-failing-sidebar; expect_state shell=sidebar set-failing-sidebar
expect_log 'hyprctl notify 3 6000 rgb(f7768e) Aether sidebar failed to start; using Waybar. See ~/.local/state/aether/shell.log' sidebar-fallback
pass sidebar-failure-falls-back-to-waybar
unset AETHER_TEST_QS_FAIL
printf '=== SHELL TESTS PASSED ===\n'
