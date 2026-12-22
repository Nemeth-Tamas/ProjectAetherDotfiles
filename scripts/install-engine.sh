#!/usr/bin/env bash
set -euo pipefail
umask 077
[[ $# == 3 ]] || { echo 'Invoke through bootstrap.sh --apply'; exit 2; }
profile=$1; locale=$2; keyboard=$3
case "$profile" in bare-metal|vm) ;; *) exit 2;; esac
case "$locale" in en_US.UTF-8|en_GB.UTF-8|hu_HU.UTF-8) ;; *) exit 2;; esac
case "$keyboard" in hu|us|gb|de) ;; *) exit 2;; esac
(( EUID != 0 )) || { echo 'Run as the intended desktop user, not root.'; exit 1; }
repo=$(cd "$(dirname "$0")/.." && pwd)
source "$repo/scripts/platform.sh"
aether_require_supported_os
state="$HOME/.local/state/aether"
backup=$(mktemp -d "$HOME/.aether-backup.XXXXXXXX")
mkdir -p "$state"
log="$state/install-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$log") 2>&1
trap 'rc=$?; echo "Install failed at line $LINENO (exit $rc); log: $log; backup: $backup" >&2' ERR
echo "=== AETHER INSTALL / $profile ==="
echo "Backup: $backup"
sudo -v
if [[ "$AETHER_OS" == arch ]]; then
manifest=hyprland
[[ "$profile" != vm ]] || manifest=kde
mapfile -t packages < <(cat "$repo/packages/shared.txt" "$repo/packages/$manifest.txt" | grep -Ev '^[[:space:]]*(#|$)' | sort -u)
echo '=== PACKAGES ==='
if command -v aether-snapshot >/dev/null && [[ $(findmnt -n -o FSROOT /) == /@ ]]; then
    sudo aether-snapshot pre-pacman || { echo 'Pre-deployment recovery snapshot failed.' >&2; exit 1; }
fi
sudo pacman -Syu --needed "${packages[@]}"
echo '=== LOCALE AND KEYBOARD ==='
sudo cp -a /etc/locale.gen "$backup/locale.gen"
for f in /etc/locale.conf /etc/vconsole.conf; do
    if [[ -f "$f" ]]; then sudo cp -a "$f" "$backup/"; fi
done
locale_tmp=$(mktemp)
bash "$repo/scripts/normalize-locales.sh" /etc/locale.gen > "$locale_tmp"
sudo install -m 644 "$locale_tmp" /etc/locale.gen
rm -f "$locale_tmp"
sudo locale-gen
for required in en_US en_GB hu_HU; do
    locale -a | grep -Fxq "$required.utf8" || { echo "Missing generated locale: $required" >&2; exit 1; }
done
sudo localectl set-locale "LANG=$locale"
case "$keyboard" in gb) console=uk;; de) console=de-latin1;; *) console=$keyboard;; esac
sudo localectl --no-convert set-keymap "$console"
sudo localectl --no-convert set-x11-keymap "$keyboard"
else
echo '=== PACKAGES, LOCALE AND KEYBOARD ==='
echo 'Managed by the NixOS configuration (scripts/nixos.sh); skipping pacman and localectl.'
fi

echo '=== USER CONFIGURATION ==='
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
deploy() {
    local src=$1 dest=$2 key=$3 tmp
    mkdir -p "$(dirname "$dest")"
    if [[ -e "$dest" || -L "$dest" ]]; then
        if [[ ! -L "$dest" ]] && cmp -s "$src" "$dest"; then return 0; fi
        mkdir -p "$(dirname "$backup/$key")"
        cp -a -- "$dest" "$backup/$key"
    fi
    tmp=$(mktemp "$(dirname "$dest")/.aether.XXXXXXXX")
    cat "$src" > "$tmp"
    chmod 644 "$tmp"
    mv -fT -- "$tmp" "$dest"
}
ctl_tmp=$(mktemp)
printf '#!/usr/bin/env bash\nexec bash %q "$@"\n' "$repo/aetherctl" > "$ctl_tmp"
deploy "$ctl_tmp" "$HOME/.local/bin/aetherctl" aether/aetherctl
chmod 755 "$HOME/.local/bin/aetherctl"
rm -f "$ctl_tmp"
deploy "$repo/config/kitty/kitty.conf" "$config_home/kitty/kitty.conf" kitty/kitty.conf
deploy "$repo/config/starship.toml" "$config_home/starship.toml" starship.toml
# Per-user Nix settings enable flakes without editing the system-wide /etc/nix/nix.conf.
deploy "$repo/config/nix/nix.conf" "$config_home/nix/nix.conf" nix/nix.conf
deploy "$repo/config/zshrc" "$HOME/.zshrc" zshrc
if [[ "$AETHER_OS" == arch ]]; then sudo chsh -s /usr/bin/zsh "$USER"; fi

echo '=== SHARED WALLPAPER ==='
if [[ -f "$config_home/aether/wallpaper.png" ]]; then
    mkdir -p "$backup/aether"
    cp -a "$config_home/aether/wallpaper.png" "$backup/aether/wallpaper.png"
fi
bash "$repo/scripts/prepare-wallpaper.sh"

echo '=== SHARED COMMAND CENTER ==='
tmp=$(mktemp -d)
data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
if [[ "$profile" == vm ]]; then
    # KWin Wayland does not universally expose Rofi's window-management protocol.
    sed 's/modes: "drun,window,filebrowser,ssh,run";/modes: "drun,filebrowser,ssh,run";/' "$repo/config/rofi/config.rasi" > "$tmp/rofi.rasi"
    deploy "$tmp/rofi.rasi" "$config_home/rofi/config.rasi" rofi/config.rasi
else
    deploy "$repo/config/rofi/config.rasi" "$config_home/rofi/config.rasi" rofi/config.rasi
fi
deploy "$repo/config/rofi/confirm.rasi" "$config_home/rofi/confirm.rasi" rofi/confirm.rasi
deploy "$repo/config/rofi/clipboard.rasi" "$config_home/rofi/clipboard.rasi" rofi/clipboard.rasi
deploy "$repo/config/aether/power-menu.sh" "$HOME/.local/bin/aether-power-menu" aether/power-menu.sh
chmod 755 "$HOME/.local/bin/aether-power-menu"
for action in shutdown reboot; do
    sed "s|@POWER_MENU@|$HOME/.local/bin/aether-power-menu|g" "$repo/config/desktop/aether-$action.desktop" > "$tmp/aether-$action.desktop"
    deploy "$tmp/aether-$action.desktop" "$data_home/applications/aether-$action.desktop" "applications/aether-$action.desktop"
done
for mode in filebrowser ssh run calc; do
    deploy "$repo/config/desktop/aether-rofi-$mode.desktop" "$data_home/applications/aether-rofi-$mode.desktop" "applications/aether-rofi-$mode.desktop"
done
if [[ "$profile" == bare-metal ]]; then
    deploy "$repo/config/desktop/aether-rofi-window.desktop" "$data_home/applications/aether-rofi-window.desktop" applications/aether-rofi-window.desktop
else
    printf '[Desktop Entry]\nType=Application\nName=Switch Windows\nComment=Search windows using KDE Overview\nExec=qdbus6 org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut Overview\nIcon=preferences-system-windows\nTerminal=false\nCategories=Utility;\n' > "$tmp/aether-rofi-window.desktop"
    deploy "$tmp/aether-rofi-window.desktop" "$data_home/applications/aether-rofi-window.desktop" applications/aether-rofi-window.desktop
fi
deploy "$repo/config/aether/tools.sh" "$HOME/.local/bin/aether-tools" aether/tools.sh
chmod 755 "$HOME/.local/bin/aether-tools"
while IFS='|' read -r action name comment icon; do
    [[ -n "$action" ]] || continue
    # KDE has native Klipper; avoid running two persistent history watchers.
    if [[ "$profile" == vm && "$action" == clipboard* ]]; then continue; fi
    printf '[Desktop Entry]\nType=Application\nName=%s\nComment=%s\nExec=/bin/bash "%s" %s\nIcon=%s\nTerminal=false\nCategories=Utility;\n' "$name" "$comment" "$HOME/.local/bin/aether-tools" "$action" "$icon" > "$tmp/aether-$action.desktop"
    deploy "$tmp/aether-$action.desktop" "$data_home/applications/aether-$action.desktop" "applications/aether-$action.desktop"
done < "$repo/config/desktop/command-center.txt"
rm -rf "$tmp"

if [[ "$profile" == bare-metal ]]; then
    tmp=$(mktemp -d)
    sed "s/@KEYBOARD@/$keyboard/g" "$repo/config/hypr/hyprland.lua" > "$tmp/hyprland.lua"
    deploy "$tmp/hyprland.lua" "$config_home/hypr/hyprland.lua" hypr/hyprland.lua
    deploy "$repo/config/hypr/hyprlock.conf" "$config_home/hypr/hyprlock.conf" hypr/hyprlock.conf
    # Hyprpaper expands ~; use a quoted absolute path for non-default XDG_CONFIG_HOME.
    printf 'wallpaper {\n    monitor =\n    path = %s\n    fit_mode = cover\n}\n' "$config_home/aether/wallpaper.png" > "$tmp/hyprpaper.conf"
    deploy "$tmp/hyprpaper.conf" "$config_home/hypr/hyprpaper.conf" hypr/hyprpaper.conf
    deploy "$repo/config/waybar/config.jsonc" "$config_home/waybar/config.jsonc" waybar/config.jsonc
    deploy "$repo/config/waybar/style.css" "$config_home/waybar/style.css" waybar/style.css
    # Both desktop shells are always installed; the saved `shell=` choice only selects which one starts.
    for qml in "$repo"/config/quickshell/aether/*; do
        deploy "$qml" "$config_home/quickshell/aether/$(basename "$qml")" "quickshell/aether/$(basename "$qml")"
    done
    deploy "$repo/config/aether/shell.sh" "$HOME/.local/bin/aether-shell" aether/shell.sh
    chmod 755 "$HOME/.local/bin/aether-shell"
    deploy "$repo/config/aether/aether-clipboard.service" "$config_home/systemd/user/aether-clipboard.service" systemd/user/aether-clipboard.service
    systemctl --user daemon-reload || true
    if [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
        systemctl --user import-environment WAYLAND_DISPLAY
        systemctl --user restart aether-clipboard.service
    fi
    deploy "$repo/config/swayosd/style.css" "$config_home/swayosd/style.css" swayosd/style.css
    deploy "$repo/config/hypr/hypridle.conf" "$config_home/hypr/hypridle.conf" hypr/hypridle.conf
    deploy "$repo/config/aether/idle-suspend.sh" "$HOME/.local/bin/aether-idle-suspend" aether/idle-suspend.sh
    deploy "$repo/config/aether/aether-idle-suspend.service" "$config_home/systemd/user/aether-idle-suspend.service" systemd/user/aether-idle-suspend.service
    deploy "$repo/config/gtk-3.0/settings.ini" "$config_home/gtk-3.0/settings.ini" gtk-3.0/settings.ini
    deploy "$repo/config/gtk-4.0/settings.ini" "$config_home/gtk-4.0/settings.ini" gtk-4.0/settings.ini
    for qtver in 5 6; do
        deploy "$repo/config/qt${qtver}ct/tokyo-night.conf" "$config_home/qt${qtver}ct/colors/tokyo-night.conf" "qt${qtver}ct/colors/tokyo-night.conf"
        sed "s|@COLOR_SCHEME@|$config_home/qt${qtver}ct/colors/tokyo-night.conf|g" "$repo/config/qt${qtver}ct/qt${qtver}ct.conf" > "$tmp/qt${qtver}ct.conf"
        deploy "$tmp/qt${qtver}ct.conf" "$config_home/qt${qtver}ct/qt${qtver}ct.conf" "qt${qtver}ct/qt${qtver}ct.conf"
    done
    if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        hyprctl hyprpaper wallpaper ",$config_home/aether/wallpaper.png,cover" || echo "Wallpaper refresh deferred to next Hyprland login."
    fi
    if [[ "$AETHER_OS" == arch ]]; then bash "$repo/scripts/install-system.sh"; fi
    rm -rf "$tmp"
else
    echo '=== KDE APPEARANCE ==='
    data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
    deploy "$repo/config/kde/AetherTokyoNight.colors" "$data_home/color-schemes/AetherTokyoNight.colors" color-schemes/AetherTokyoNight.colors
    deploy "$repo/scripts/apply-kde-appearance.sh" "$HOME/.local/bin/aether-kde-appearance" aether/kde-appearance.sh
    chmod 755 "$HOME/.local/bin/aether-kde-appearance"
    deploy "$repo/scripts/apply-kde-shortcuts.py" "$HOME/.local/bin/aether-kde-shortcuts" aether/kde-shortcuts.py
    chmod 755 "$HOME/.local/bin/aether-kde-shortcuts"
    tmp=$(mktemp -d)
    printf '[Desktop Entry]\nType=Application\nName=Aether Appearance\nExec=/bin/bash "%s"\nOnlyShowIn=KDE;\nTerminal=false\n' "$HOME/.local/bin/aether-kde-appearance" > "$tmp/aether-appearance.desktop"
    deploy "$tmp/aether-appearance.desktop" "$config_home/autostart/aether-appearance.desktop" autostart/aether-appearance.desktop
    rm -rf "$tmp"
    for f in kdeglobals plasma-org.kde.plasma.desktop-appletsrc kscreenlockerrc kglobalshortcutsrc kwinrc; do
        if [[ -f "$config_home/$f" ]]; then cp -a "$config_home/$f" "$backup/$f"; fi
    done
    touch "$state/kde-appearance.pending"
    if [[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* && -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]]; then
        bash "$HOME/.local/bin/aether-kde-appearance" || echo 'KDE appearance pending; will retry next login.'
    else
        echo 'KDE appearance staged for next graphical login.'
    fi
    if command -v kwriteconfig6 >/dev/null; then
        kwriteconfig6 --file kxkbrc --group Layout --key Use true
        kwriteconfig6 --file kxkbrc --group Layout --key LayoutList "$keyboard"
    fi
fi
if [[ "$AETHER_OS" == arch ]]; then
echo '=== SHARED SNAPSHOT PROVISIONING ==='
bash "$repo/scripts/install-snapshots.sh"
fi
echo '=== SHARED SDDM GREETER ==='
if [[ -f /etc/sddm.conf.d/90-aether-theme.conf ]]; then
    sudo cp -a /etc/sddm.conf.d/90-aether-theme.conf "$backup/90-aether-theme.conf"
fi
bash "$repo/scripts/install-greeter.sh" --stage
bash "$repo/scripts/install-greeter.sh" --enable
if [[ "$AETHER_OS" == arch ]]; then
echo '=== SERVICES ==='
# Preserve the existing network and SSH setup; never restart them over SSH.
sudo systemctl enable NetworkManager.service sshd.service bluetooth.service
# Official Arch nix package: start the daemon and create /nix/store if the package did not.
bash "$repo/scripts/ensure-nix.sh"
sudo systemctl enable sddm.service
sudo systemctl set-default graphical.target
fi
previous_shell=
if [[ -r "$state/profile" ]]; then previous_shell=$(sed -n 's/^shell=//p' "$state/profile" | tail -n 1); fi
shell_choice=
if [[ "$profile" == bare-metal ]]; then
    shell_choice=${AETHER_SHELL:-$previous_shell}
    case "$shell_choice" in sidebar|waybar) ;; *) shell_choice=waybar ;; esac
fi
printf 'profile=%s\nlocale=%s\nkeyboard=%s\n' "$profile" "$locale" "$keyboard" > "$state/profile"
if [[ -n "$shell_choice" ]]; then printf 'shell=%s\n' "$shell_choice" >> "$state/profile"; fi
# Apply the default right away inside a live Hyprland session when it changed (first install of the
# shell included, so the overview starts without a re-login).
if [[ -n "$shell_choice" && -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" && "$shell_choice" != "$previous_shell" ]]; then
    "$HOME/.local/bin/aether-shell" start || echo 'Desktop shell swap failed; run: aetherctl shell status' >&2
fi
echo '=== AETHER INSTALL COMPLETE ==='
echo "Log: $log"
echo "Backup: $backup"
echo 'Reboot manually after reviewing the output.'
