#!/usr/bin/env bash
# Apply only pending provisioning changes, not on every Plasma login.
set -euo pipefail
state="$HOME/.local/state/aether"
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
[[ -e "$state/kde-appearance.pending" ]] || exit 0
[[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* ]] || exit 0
plasma-apply-colorscheme AetherTokyoNight
# Use KDE's native icon refresh utility where available.
kwriteconfig6 --notify --file kdeglobals --group Icons --key Theme Papirus-Dark
if [[ -x /usr/lib/plasma-changeicons ]]; then
    /usr/lib/plasma-changeicons Papirus-Dark || echo 'Icon refresh deferred until next login.'
fi
# Qt 6 serialized QFont values; keep the terminal's own font settings independent.
ui_font='Noto Sans,10,-1,5,400,0,0,0,0,0'
mono_font='JetBrainsMono Nerd Font,10,-1,5,400,0,0,0,0,0'
for key in font menuFont toolBarFont; do
    kwriteconfig6 --notify --file kdeglobals --group General --key "$key" "$ui_font"
done
kwriteconfig6 --notify --file kdeglobals --group General --key fixed "$mono_font"
echo 'KDE appearance: Papirus-Dark, Noto Sans and JetBrainsMono Nerd Font configured.'
# Keep Plasma's native locker and authentication; change only its wallpaper.
kwriteconfig6 --file kscreenlockerrc --group Greeter --key WallpaperPlugin org.kde.image
kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file://$config_home/aether/wallpaper.png"
echo 'KDE appearance: native lock screen wallpaper configured.'
# Plasma shell may not yet be ready during autostart.
for ((i=0;i<20;i++)); do
    if plasma-apply-wallpaperimage "$config_home/aether/wallpaper.png" &&
       qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
           var existing = panels();
           if (existing.length === 0) {
               throw new Error("No Plasma panel available yet");
           }
           if (existing.length === 1) {
               var p = existing[0];
               p.location = "top";
               p.height = 36;
               p.floating = true;
               p.lengthMode = "fill";
           } else {
               print("Aether: multiple panels detected; preserving custom layout.");
           }
       '; then
        echo 'KDE appearance: single-panel geometry applied; multi-panel layouts left unchanged.'
        "$HOME/.local/bin/aether-kde-shortcuts" || { echo 'Aether: KDE shortcut provisioning failed; pending for next login.' >&2; exit 1; }
        rm -f "$state/kde-appearance.pending"
        exit 0
    fi
    sleep 2
done
echo 'Aether: wallpaper or panel application deferred until next Plasma login.' >&2
exit 1
