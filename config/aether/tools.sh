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
# Place the popup next to the mouse pointer, kept inside the usable area of that monitor.
# Outside Hyprland (or on any query failure) rofi keeps the centred theme position.
popup_position() {
    local cursor monitors out name x y
    cursor=$(hyprctl cursorpos -j 2>/dev/null) && monitors=$(hyprctl monitors -j 2>/dev/null) || return 0
    out=$(jq -rn --argjson c "$cursor" --argjson m "$monitors" --argjson w 480 --argjson h 500 '
        def clamp($max): if . > $max then $max else . end | if . < 0 then 0 else . end | floor;
        [ $m[]
          | (if (.transform % 2) == 1 then [.height, .width] else [.width, .height] end) as $s
          | . + {lw: ($s[0] / .scale), lh: ($s[1] / .scale)}
          | select($c.x >= .x and $c.x < .x + .lw and $c.y >= .y and $c.y < .y + .lh) ][0]
        | select(. != null) | . as $o
        | (($c.x - $o.x - $o.reserved[0]) | clamp($o.lw - $o.reserved[0] - $o.reserved[2] - $w)) as $px
        | (($c.y - $o.y - $o.reserved[1]) | clamp($o.lh - $o.reserved[1] - $o.reserved[3] - $h)) as $py
        | "\($o.name) \($px) \($py)"
    ' 2>/dev/null) || return 0
    [[ -n "$out" ]] || return 0
    read -r name x y <<<"$out"
    position=(-monitor "$name" -theme-str "window { location: northwest; anchor: northwest; x-offset: ${x}px; y-offset: ${y}px; }")
}
# Terminals paste with Ctrl+Shift+V, everything else with Ctrl+V.
paste_into() {
    command -v wtype >/dev/null || return 0
    sleep 0.15  # let the popup close and focus return to the previous window
    case "${1,,}" in
        kitty|foot|alacritty|org.wezfurlong.wezterm|com.mitchellh.ghostty)
            wtype -M ctrl -M shift -k v -m shift -m ctrl ;;
        *) wtype -M ctrl -k v -m ctrl ;;
    esac
}
clipboard_popup() {
    local theme="$config/rofi/clipboard.rasi" target line id preview idx status row=0 images
    local -a position=() lines
    # A second Super+V closes the popup.
    pkill -f -- "rofi.* -theme $theme" && return 0
    # Remember the focused window before the popup takes the keyboard.
    target=$(hyprctl activewindow -j 2>/dev/null | jq -r '.class // empty' 2>/dev/null) || target=
    popup_position
    # Thumbnails live only while the popup is open, in the private runtime directory.
    thumbs=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/aether-clipboard.XXXXXXXX")
    trap 'rm -rf -- "${thumbs:-}"' EXIT  # thumbs is global so the trap can still see it
    while true; do
        mapfile -t lines < <(cliphist list)
        (( ${#lines[@]} > 0 )) || { notify "Clipboard history is empty."; return 0; }
        (( row < ${#lines[@]} )) || row=$(( ${#lines[@]} - 1 ))
        images=0
        status=0
        idx=$(
            for line in "${lines[@]}"; do
                id=${line%%$'\t'*}
                preview=${line#*$'\t'}
                if [[ "$preview" =~ ^\[\[\ binary\ data\ (.+)\ (png|jpg|jpeg|bmp|gif)\ ([0-9]+x[0-9]+)\ \]\]$ ]]; then
                    local size=${BASH_REMATCH[1]} ext=${BASH_REMATCH[2]} dims=${BASH_REMATCH[3]} icon=image-x-generic
                    # Decode only the newest images so the popup stays instant.
                    if (( images++ < 25 )); then
                        [[ -s "$thumbs/$id.$ext" ]] || printf '%s\n' "$line" | cliphist decode > "$thumbs/$id.$ext"
                        icon="$thumbs/$id.$ext"
                    fi
                    printf 'Image  %s  ·  %s\0icon\x1f%s\n' "$dims" "$size" "$icon"
                else
                    printf '%s\0icon\x1f%s\n' "$preview" edit-paste
                fi
            done | rofi -dmenu -i -no-custom -show-icons -format i -p "Clipboard" -selected-row "$row" \
                -theme "$theme" "${position[@]}" \
                -mesg "Enter paste · Shift+Enter copy · Shift+Del remove · Ctrl+1-9 quick" \
                -kb-accept-alt "" -kb-delete-entry "" \
                -kb-custom-1 "Shift+Delete" -kb-custom-2 "Shift+Return" -kb-custom-3 "Control+Shift+Delete" \
                -kb-custom-4 "" -kb-custom-5 "" -kb-custom-6 "" -kb-custom-7 "" -kb-custom-8 "" -kb-custom-9 "" -kb-custom-10 "" \
                -kb-select-1 "Control+1" -kb-select-2 "Control+2" -kb-select-3 "Control+3" \
                -kb-select-4 "Control+4" -kb-select-5 "Control+5" -kb-select-6 "Control+6" \
                -kb-select-7 "Control+7" -kb-select-8 "Control+8" -kb-select-9 "Control+9" -kb-select-10 ""
        ) || status=$?
        # 0: paste, 10: delete entry, 11: copy only, 12: clear all. Anything else closes.
        case "$status" in 0|10|11|12) ;; *) return 0 ;; esac
        if (( status == 12 )); then
            rm -rf -- "$thumbs"
            exec "$BASH" "${BASH_SOURCE[0]}" clipboard-clear
        fi
        [[ "$idx" =~ ^[0-9]+$ ]] && (( idx < ${#lines[@]} )) || return 0
        if (( status == 10 )); then
            printf '%s\n' "${lines[idx]}" | cliphist delete
            row=$idx
            continue
        fi
        printf '%s\n' "${lines[idx]}" | cliphist decode | wl-copy
        if (( status == 0 )) && [[ -n "$target" ]]; then paste_into "$target"; fi
        return 0
    done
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
        # One watcher per type; if either exits, fail so systemd restarts both.
        wl-paste --type text --watch cliphist store &
        wl-paste --type image --watch cliphist store &
        wait -n || true
        exit 1  # systemd stops the surviving watcher with the rest of the unit
        ;;
    clipboard)
        mkdir -p "$state"; chmod 700 "$state"
        clipboard_popup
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
