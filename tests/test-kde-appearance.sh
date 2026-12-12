#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_CURRENT_DESKTOP=KDE
export AETHER_TEST_LOG="$tmp/commands"
mkdir -p "$HOME/.local/state/aether" "$HOME/.local/bin" "$tmp/bin"
printf '#!/bin/bash\nexit 0\n' > "$HOME/.local/bin/aether-kde-shortcuts"
chmod +x "$HOME/.local/bin/aether-kde-shortcuts"
export PATH="$tmp/bin:$PATH"
for cmd in plasma-apply-colorscheme plasma-apply-wallpaperimage kwriteconfig6 qdbus6; do
    cat > "$tmp/bin/$cmd" <<'STUB'
#!/usr/bin/env bash
printf '%s %s\n' "$(basename "$0")" "$*" >> "$AETHER_TEST_LOG"
STUB
    chmod +x "$tmp/bin/$cmd"
done
pending="$HOME/.local/state/aether/kde-appearance.pending"
bash "$repo/scripts/apply-kde-appearance.sh"
[[ ! -e "$AETHER_TEST_LOG" ]]
touch "$pending"
XDG_CURRENT_DESKTOP=Hyprland bash "$repo/scripts/apply-kde-appearance.sh"
[[ -e "$pending" && ! -e "$AETHER_TEST_LOG" ]]
bash "$repo/scripts/apply-kde-appearance.sh"
grep -Fx 'plasma-apply-colorscheme AetherTokyoNight' "$AETHER_TEST_LOG"
grep -F -- '--group Icons --key Theme Papirus-Dark' "$AETHER_TEST_LOG"
grep -F -- '--group General --key font Noto Sans,' "$AETHER_TEST_LOG"
grep -F -- '--group General --key fixed JetBrainsMono Nerd Font,' "$AETHER_TEST_LOG"
grep -Fx 'kwriteconfig6 --file kscreenlockerrc --group Greeter --key WallpaperPlugin org.kde.image' "$AETHER_TEST_LOG"
grep -Fx "kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image file://$XDG_CONFIG_HOME/aether/wallpaper.png" "$AETHER_TEST_LOG"
grep -Fx "plasma-apply-wallpaperimage $XDG_CONFIG_HOME/aether/wallpaper.png" "$AETHER_TEST_LOG"
grep -F 'p.location = "top";' "$AETHER_TEST_LOG"
grep -F 'p.height = 36;' "$AETHER_TEST_LOG"
grep -F 'p.floating = true;' "$AETHER_TEST_LOG"
grep -F 'p.lengthMode = "fill";' "$AETHER_TEST_LOG"
grep -F 'existing.length === 1' "$AETHER_TEST_LOG"
[[ ! -e "$pending" ]]
count=$(wc -l < "$AETHER_TEST_LOG")
bash "$repo/scripts/apply-kde-appearance.sh"
[[ $(wc -l < "$AETHER_TEST_LOG") == "$count" ]]
echo 'KDE appearance regression checks passed.'
