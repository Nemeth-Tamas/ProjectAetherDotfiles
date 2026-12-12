#!/usr/bin/env bash
set -euo pipefail
umask 077
state="${XDG_STATE_HOME:-$HOME/.local/state}/aether/clipboard"
config="${XDG_CONFIG_HOME:-$HOME/.config}"
export CLIPHIST_DB_PATH="$state/db" CLIPHIST_MAX_ITEMS=500
single_theme='mainbox { children: [inputbar, message, listview]; }'
menu() { rofi -dmenu -i -no-custom -theme-str "$single_theme" "$@"; }
notify() { command -v notify-send >/dev/null && notify-send Aether "$1" || true; }
choose_path() {
    local prompt=$1 idx p
    shift
    (( $# > 0 )) || { notify "No results found."; return 1; }
    idx=$(for p in "$@"; do printf '%s\n' "${p//$'\n'/ }"; done | menu -p "$prompt" -format i) || return 1
    [[ "$idx" =~ ^[0-9]+$ ]] && (( idx < $# )) || return 1
    local -a choices=("$@")
    selected="${choices[idx]}"
}
case "${1:-}" in
    file-search)
        # Limit the initial scan to ordinary home files, avoiding expensive generated trees.
        mapfile -d '' -t paths < <(fd -0 -a -t f -t d --max-results 20000 -E node_modules -E target -E .venv -E .git . "$HOME")
        choose_path "Find in home" "${paths[@]}" || exit 0
        exec xdg-open "$selected"
        ;;
    git-projects)
        base="$HOME/projects"
        [[ -d "$base" ]] || { notify "No ~/projects directory."; exit 0; }
        repos=()
        while IFS= read -r -d '' marker; do repos+=("${marker%/.git}"); done < <(
            find "$base" -maxdepth 6 \( -name .git -print0 -prune \) -o \( -name node_modules -o -name target -o -name .venv \) -prune
        )
        choose_path "Git projects" "${repos[@]}" || exit 0
        exec kitty --directory "$selected"
        ;;
    serial)
        shopt -s nullglob
        devices=(/dev/serial/by-id/*)
        for device in /dev/ttyUSB* /dev/ttyACM*; do
            duplicate=false
            for known in "${devices[@]}"; do
                if [[ "$known" -ef "$device" ]]; then duplicate=true; break; fi
            done
            "$duplicate" || devices+=("$device")
        done
        choose_path "Serial device" "${devices[@]}" || exit 0
        device=$selected
        baud=$(printf '%s\n' 115200 9600 57600 38400 19200 230400 460800 921600 | menu -p "Baud rate") || exit 0
        [[ "$baud" =~ ^(115200|9600|57600|38400|19200|230400|460800|921600)$ ]] || exit 0
        exec kitty -e picocom -b "$baud" "$device"
        ;;
    web)
        query=$(rofi -dmenu -p "Web search" -theme-str "$single_theme listview { lines: 0; }" </dev/null) || exit 0
        [[ -n "$query" ]] || exit 0
        url=$(python -c 'import sys, urllib.parse; print("https://www.google.com/search?" + urllib.parse.urlencode({"q":sys.argv[1]}))' "$query")
        exec xdg-open "$url"
        ;;
    links)
        labels=("Arch Wiki" "GitHub" "MikroTik documentation" "OpenWrt documentation")
        urls=("https://wiki.archlinux.org/" "https://github.com/" "https://help.mikrotik.com/docs/" "https://openwrt.org/docs/start")
        if [[ -f "$config/aether/links.tsv" ]]; then
            while IFS=$'\t' read -r label url; do
                [[ -n "$label" && "$label" != \#* && "$url" =~ ^https?://[^[:space:]]+$ ]] || continue
                labels+=("$label"); urls+=("$url")
            done < "$config/aether/links.tsv"
        fi
        idx=$(printf '%s\n' "${labels[@]}" | menu -p "Quick links" -format i) || exit 0
        [[ "$idx" =~ ^[0-9]+$ ]] && (( idx < ${#urls[@]} )) || exit 0
        exec xdg-open "${urls[idx]}"
        ;;
    system)
        choice=$(printf '%s\n' "Network manager" "Bluetooth" "Audio mixer" "System monitor" "System journal" "USB devices" | menu -p "System tools") || exit 0
        case "$choice" in
            "Network manager") exec kitty -e nmtui ;;
            "Bluetooth") exec kitty -e bluetoothctl ;;
            "Audio mixer") exec pavucontrol ;;
            "System monitor") exec kitty -e btop ;;
            "System journal") exec kitty -e journalctl -b -e ;;
            "USB devices") exec kitty --hold -e lsusb ;;
        esac
        ;;
    clipboard-watch)
        mkdir -p "$state"
        chmod 700 "$state"
        # cliphist itself ignores clipboard items marked sensitive by wl-clipboard.
        exec wl-paste --type text --watch cliphist store
        ;;
    clipboard)
        mkdir -p "$state"; chmod 700 "$state"
        choice=$(cliphist list | menu -p "Clipboard history") || exit 0
        [[ -n "$choice" ]] || exit 0
        printf '%s\n' "$choice" | cliphist decode | wl-copy
        ;;
    clipboard-clear)
        choice=$(printf '%s\n' Cancel "Clear history" | menu -p "Clear clipboard history?" -selected-row 0) || exit 0
        [[ "$choice" == "Clear history" ]] || exit 0
        wl-copy --clear
        cliphist wipe
        notify "Clipboard history cleared."
        ;;
    calc)
        exec rofi -modes calc -show calc -no-show-match -no-sort -theme-str "$single_theme"
        ;;
    emoji)
        exec rofi -modes emoji -show emoji -emoji-mode copy -theme-str "$single_theme"
        ;;
    *) printf 'Usage: %s file-search|git-projects|serial|web|links|system|clipboard|clipboard-clear|clipboard-watch|calc|emoji\n' "$0" >&2; exit 2 ;;
esac
