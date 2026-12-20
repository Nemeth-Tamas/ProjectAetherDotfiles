#!/usr/bin/env bash
# aether-shell: run the Hyprland desktop shell chosen in ~/.local/state/aether/profile (shell=).
#   sidebar  Quickshell sidebar with workspace minimap and overview (config/quickshell/aether)
#   waybar   the original floating top bar
# The saved choice is the default at every login; `set`/`toggle` change it and swap live.
# Only one of the two runs at a time. If the sidebar cannot start, Waybar is started instead
# for this session and the saved choice is left alone.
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
  set sidebar|waybar  Save the default shell and switch to it now (inside a Hyprland session)
  toggle              Switch between sidebar and Waybar
  start               Start the saved shell (used at login)
  stop                Stop both shells
  overview [toggle|open|close]
                      Control the sidebar's workspace overview (Super + O)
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
    if valid_mode "$value"; then printf '%s' "$value"; else printf 'sidebar'; fi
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

sidebar_alive() {
    command -v qs >/dev/null 2>&1 || return 1
    [[ $(timeout 3 qs -c "$instance" ipc call shell ping 2>/dev/null) == pong ]]
}

waybar_alive() {
    pid_alive "$run_dir/waybar.pid" || pgrep -u "$(id -u)" -x waybar >/dev/null 2>&1
}

stop_sidebar() {
    command -v qs >/dev/null 2>&1 && timeout 3 qs kill -c "$instance" >/dev/null 2>&1
    if pid_alive "$run_dir/sidebar.pid"; then kill "$(< "$run_dir/sidebar.pid")" 2>/dev/null; fi
    rm -f "$run_dir/sidebar.pid"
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
    stop_sidebar
    waybar_alive && return 0
    waybar >> "$log" 2>&1 &
    printf '%s' "$!" > "$run_dir/waybar.pid"
    disown 2>/dev/null || true
    return 0
}

start_sidebar() {
    local i
    command -v qs >/dev/null 2>&1 || { warn 'quickshell (qs) is not installed.'; return 1; }
    [[ -f "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/$instance/shell.qml" ]] || { warn 'Sidebar configuration is not deployed.'; return 1; }
    stop_waybar
    sidebar_alive && return 0
    stop_sidebar
    qs -c "$instance" >> "$log" 2>&1 &
    printf '%s' "$!" > "$run_dir/sidebar.pid"
    disown 2>/dev/null || true
    # Quickshell keeps running with an error popup when the configuration fails to load, so
    # readiness means the shell answers its own IPC call, not that the process exists.
    for (( i = 0; i < tries; i++ )); do
        sleep "$interval"
        sidebar_alive && return 0
        pid_alive "$run_dir/sidebar.pid" || break
    done
    stop_sidebar
    return 1
}

cmd_start() {
    local mode
    mode=$(saved_mode)
    ensure_dirs
    : > "$log"
    if [[ "$mode" == sidebar ]]; then
        if start_sidebar; then return 0; fi
        warn "sidebar failed to start (see $log); starting Waybar for this session."
        notify 'Aether sidebar failed to start; using Waybar. See ~/.local/state/aether/shell.log'
        start_waybar
        return $?
    fi
    start_waybar
}

cmd_stop() {
    ensure_dirs
    stop_sidebar
    stop_waybar
}

cmd_status() {
    local running=none
    ensure_dirs 2>/dev/null || true
    if sidebar_alive; then running=sidebar; elif waybar_alive; then running=waybar; fi
    say "shell=$(saved_mode)"
    say "running=$running"
    if command -v qs >/dev/null 2>&1; then say 'quickshell=installed'; else say 'quickshell=missing'; fi
}

cmd_set() {
    valid_mode "${1:-}" || { usage >&2; return 2; }
    ensure_dirs
    save_mode "$1" || return 1
    say "Default shell: $1"
    if in_session; then
        cmd_start
        if [[ $1 == sidebar ]] && sidebar_alive; then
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
    if [[ $(saved_mode) != sidebar ]]; then
        notify 'The overview belongs to the sidebar shell: aetherctl shell sidebar'
        return 0
    fi
    sidebar_alive || return 0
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
