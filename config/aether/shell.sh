#!/usr/bin/env bash
# aether-shell: run the Hyprland desktop shell chosen in ~/.local/state/aether/profile (shell=).
#   waybar   (default) the floating Waybar, plus the Quickshell workspace overview (Super + O),
#            whose clock and widget column appear only while the overview is open
#   sidebar  a persistent Quickshell left sidebar with a workspace minimap, plus the same overview
# The saved choice is the default at every login; `set`/`toggle` change it and swap live.
# Quickshell always runs (config/quickshell/aether) and is told which mode to use through
# AETHER_SHELL_MODE. If it cannot start, Waybar is used for this session and the saved choice is
# left alone; with the waybar shell, Waybar is unaffected by a Quickshell failure.
set -uo pipefail

state="$HOME/.local/state/aether"
profile_file="$state/profile"
run_dir="${XDG_RUNTIME_DIR:-$state}/aether-shell"
log="$state/shell.log"
instance=aether
tries=${AETHER_SHELL_TRIES:-34}
interval=${AETHER_SHELL_INTERVAL:-0.3}

usage() {
    cat <<'HELP'
Usage: aether-shell COMMAND
  status              Saved default and what is running now
  set waybar|sidebar  Save the default shell and switch to it now (inside a Hyprland session)
  toggle              Switch between Waybar and the sidebar
  start               Start the saved shell (used at login)
  stop                Stop the shell and the overview
  overview [toggle|open|close]
                      Workspace overview (Super + O), available with both shells
HELP
}

say() { printf '%s\n' "$*"; }
warn() { printf 'aether-shell: %s\n' "$*" >&2; }
in_session() { [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" || -n "${WAYLAND_DISPLAY:-}" ]]; }

ensure_dirs() {
    mkdir -p "$state" "$run_dir" && chmod 700 "$run_dir"
}

valid_mode() { [[ "$1" == sidebar || "$1" == waybar ]]; }

saved_mode() {
    local value=
    if [[ -r "$profile_file" ]]; then value=$(sed -n 's/^shell=//p' "$profile_file" | tail -n 1); fi
    if valid_mode "$value"; then printf '%s' "$value"; else printf 'waybar'; fi
}

saved_profile() {
    [[ -r "$profile_file" ]] && sed -n 's/^profile=//p' "$profile_file" | tail -n 1
}

save_mode() {
    local tmp
    [[ -r "$profile_file" ]] || { warn 'No saved profile; run bootstrap.sh --apply first.'; return 1; }
    [[ $(saved_profile) == bare-metal ]] || { warn 'The Aether shell choice applies to the Hyprland (bare-metal) profile only.'; return 1; }
    tmp=$(mktemp "$state/.shell.XXXXXXXX") || return 1
    grep -v '^shell=' "$profile_file" > "$tmp" || true
    printf 'shell=%s\n' "$1" >> "$tmp"
    mv -fT -- "$tmp" "$profile_file"
}

notify() {
    if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprctl >/dev/null 2>&1; then
        hyprctl notify 3 6000 "rgb(f7768e)" "$1" >/dev/null 2>&1 || true
    fi
}

pid_alive() { # pid_alive FILE
    local pid
    [[ -r "$1" ]] || return 1
    pid=$(< "$1")
    [[ "$pid" =~ ^[0-9]+$ ]] && kill -0 "$pid" 2>/dev/null
}

# Mode the running Quickshell instance was started with ("sidebar" or "waybar"); empty when it
# is not running or does not answer.
qs_mode() {
    local reply
    command -v qs >/dev/null 2>&1 || return 0
    reply=$(timeout 3 qs -c "$instance" ipc call shell ping 2>/dev/null) || return 0
    [[ "$reply" == pong ]] || return 0
    timeout 3 qs -c "$instance" ipc call shell mode 2>/dev/null || true
}

waybar_alive() {
    pid_alive "$run_dir/waybar.pid" || pgrep -u "$(id -u)" -x waybar >/dev/null 2>&1
}

stop_qs() {
    command -v qs >/dev/null 2>&1 && timeout 3 qs kill -c "$instance" >/dev/null 2>&1
    if pid_alive "$run_dir/qs.pid"; then kill "$(< "$run_dir/qs.pid")" 2>/dev/null; fi
    rm -f "$run_dir/qs.pid"
    return 0
}

stop_waybar() {
    if pid_alive "$run_dir/waybar.pid"; then kill "$(< "$run_dir/waybar.pid")" 2>/dev/null; fi
    rm -f "$run_dir/waybar.pid"
    # Also catches a Waybar started by an older hyprland.lua.
    pkill -u "$(id -u)" -x waybar >/dev/null 2>&1
    return 0
}

start_waybar() {
    command -v waybar >/dev/null 2>&1 || { warn 'waybar is not installed.'; return 1; }
    waybar_alive && return 0
    waybar >> "$log" 2>&1 &
    printf '%s' "$!" > "$run_dir/waybar.pid"
    disown 2>/dev/null || true
    return 0
}

# start_qs MODE: make sure Quickshell runs in MODE. Quickshell keeps running with an error overlay
# when its configuration is broken, so readiness means answering its own IPC call, not that the
# process exists.
start_qs() {
    local want=$1 i
    command -v qs >/dev/null 2>&1 || { warn 'quickshell (qs) is not installed.'; return 1; }
    [[ -f "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/$instance/shell.qml" ]] || { warn 'Quickshell configuration is not deployed.'; return 1; }
    [[ $(qs_mode) == "$want" ]] && return 0
    stop_qs
    AETHER_SHELL_MODE=$want qs -c "$instance" >> "$log" 2>&1 &
    printf '%s' "$!" > "$run_dir/qs.pid"
    disown 2>/dev/null || true
    for (( i = 0; i < tries; i++ )); do
        sleep "$interval"
        [[ $(qs_mode) == "$want" ]] && return 0
        pid_alive "$run_dir/qs.pid" || break
    done
    stop_qs
    return 1
}

cmd_start() {
    local mode
    mode=$(saved_mode)
    ensure_dirs
    : > "$log"
    if [[ "$mode" == sidebar ]]; then
        if start_qs sidebar; then
            stop_waybar
            return 0
        fi
        warn "sidebar failed to start (see $log); starting Waybar for this session."
        notify 'Aether sidebar failed to start; using Waybar. See ~/.local/state/aether/shell.log'
        start_waybar
        return $?
    fi
    start_waybar || return 1
    # The overview is an add-on to Waybar: a failure only costs Super + O.
    if ! start_qs waybar; then
        warn "workspace overview unavailable (see $log); Waybar is running."
        notify 'Aether workspace overview failed to start. See ~/.local/state/aether/shell.log'
    fi
    return 0
}

cmd_stop() {
    ensure_dirs
    stop_qs
    stop_waybar
}

cmd_status() {
    local running=none qm
    ensure_dirs 2>/dev/null || true
    qm=$(qs_mode)
    if [[ "$qm" == sidebar ]]; then running=sidebar; elif waybar_alive; then running=waybar; fi
    say "shell=$(saved_mode)"
    say "running=$running"
    if [[ -n "$qm" ]]; then say 'overview=available'; else say 'overview=unavailable'; fi
    if command -v qs >/dev/null 2>&1; then say 'quickshell=installed'; else say 'quickshell=missing'; fi
}

cmd_set() {
    valid_mode "${1:-}" || { usage >&2; return 2; }
    ensure_dirs
    save_mode "$1" || return 1
    say "Default shell: $1"
    if in_session; then
        cmd_start
        if [[ $1 == sidebar && $(qs_mode) == sidebar ]]; then
            say 'Running: sidebar'
        elif [[ $1 == waybar ]] && waybar_alive; then
            say 'Running: waybar'
        else
            warn "the default is saved, but $1 is not running; see $log"
            return 1
        fi
    else
        say 'Takes effect at the next Hyprland login.'
    fi
}

cmd_toggle() {
    if [[ $(saved_mode) == sidebar ]]; then cmd_set waybar; else cmd_set sidebar; fi
}

cmd_overview() {
    local action=${1:-toggle}
    case "$action" in toggle|open|close) ;; *) usage >&2; return 2 ;; esac
    if [[ -z $(qs_mode) ]]; then
        notify 'The workspace overview is not running: aetherctl shell status'
        return 0
    fi
    qs -c "$instance" ipc call overview "$action" >/dev/null 2>&1 || true
}

(( EUID != 0 )) || { warn 'Run as your normal desktop user.'; exit 1; }
case "${1:-}" in
    status)   [[ $# == 1 ]] || { usage >&2; exit 2; }; cmd_status ;;
    set)      [[ $# == 2 ]] || { usage >&2; exit 2; }; cmd_set "$2" ;;
    toggle)   [[ $# == 1 ]] || { usage >&2; exit 2; }; cmd_toggle ;;
    start)    [[ $# == 1 ]] || { usage >&2; exit 2; }; cmd_start ;;
    stop)     [[ $# == 1 ]] || { usage >&2; exit 2; }; cmd_stop ;;
    overview) [[ $# -le 2 ]] || { usage >&2; exit 2; }; cmd_overview "${2:-toggle}" ;;
    --help|-h) usage ;;
    *) usage >&2; exit 2 ;;
esac
