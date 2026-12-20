# Workspace overview and sidebar shell

[Back to README](../README.md) · [Keyboard shortcuts](keyboard-shortcuts.md) · [Quickshell configuration](../config/quickshell/aether/shell.qml)

Super + 1 through 9 switches workspaces instantly, always. On top of that, Aether has a mouse-friendly **workspace overview** built with Quickshell, and two desktop shells to choose from. Both shells are always installed; exactly one is the default.

| Shell | What you get |
| --- | --- |
| `waybar` (default) | The floating Waybar, plus the workspace overview. A grid button in Waybar and Super + O open it. The clock and widget column on the left exist only while the overview is open |
| `sidebar` | A persistent Quickshell left sidebar instead of Waybar: clock, a workspace minimap (one row per workspace, one icon per window), media, tray, battery and quick buttons. The same overview is available too |

## The overview

Every workspace is a wide card showing its windows live, stacked one below the other. The workspace you are on is in the middle; the rest are dimmed above and below, with a card for a new workspace at the end.

- Click a workspace or a window to go there.
- Drag a window onto another workspace to move it. Middle-click a window to close it.
- Scroll, or use the arrow keys, to browse; 1 through 9 jump; Enter confirms; Esc or a click on the background leaves.
- With the Waybar shell, the left column shows the clock, weather, media, tray, battery and the volume, network and power buttons while the overview is open, and disappears with it.

Open it with Super + O, the grid button in Waybar, `aetherctl overview`, or a four-finger swipe up on the touchpad. A four-finger swipe down closes it. With natural scrolling on, up means the fingers move up; if yours feels reversed, swap the two directions in `config/hypr/hyprland.lua`.

## Weather

Current conditions come from [wttr.in](https://wttr.in), refreshed every 30 minutes, and show in the left column and as a small card pinned to the top-left corner of the desktop (above the wallpaper, below all windows). The place is guessed from your IP address; to set it, put one ASCII place name in `~/.config/aether/weather-location`, for example `Celldomolk`. wttr.in sees your IP address and that place name, nothing else. If the lookup fails, the widgets stay hidden and it retries after five minutes.

## Choosing the default

```bash
bash bootstrap.sh --bare-metal --shell sidebar --apply   # at install time
./update.sh --desktop --shell waybar                     # at update time
aetherctl shell status | waybar | sidebar | toggle       # any time; swaps the running shell immediately
```

The choice is saved as `shell=` in `~/.local/state/aether/profile`. Updating without `--shell` keeps the saved choice. The KDE VM profile has no such choice.

## How it works

- `config/hypr/hyprland.lua` starts `~/.local/bin/aether-shell start` at login.
- `aether-shell` (`config/aether/shell.sh`) starts the saved shell. Quickshell always runs from `~/.config/quickshell/aether/` and is told the mode through `AETHER_SHELL_MODE`; in `waybar` mode it only provides the overview, in `sidebar` mode it also draws the persistent sidebar and Waybar is stopped.
- Quickshell stays alive with an error overlay when its configuration is broken, so readiness is the shell answering a `ping` IPC call. With the Waybar shell a Quickshell failure only costs the overview (you get a notification). With the sidebar shell it falls back to Waybar for that session and the saved default stays unchanged. The log is `~/.local/state/aether/shell.log`.
- `Hypr.qml` builds the workspace rows from Quickshell's Hyprland bindings and issues Lua or legacy dispatchers depending on `Hyprland.usingLua`; `Logic.js` holds the pure logic that `tests/test-shell-logic.js` exercises. `SidebarPanel.qml` is the widget column shared by the sidebar and the overview.
- Optional widget sections (media, tray, battery) load independently, so one failing does not take the rest down.

## Escape hatch

`aetherctl shell waybar` returns to plain Waybar plus the overview. With a broken session, run `~/.local/bin/aether-shell set waybar` from a TTY login.

## Status and limitations

Implemented; runtime acceptance on real Hyprland hardware is pending. The mocked tests (`tests/test-shell.sh`, `tests/test-shell-logic.js`, `tests/test-shell-qml.py`) cover the launcher, fallback, logic and file structure, not the QML itself, because Quickshell cannot run in CI.

- Overview card proportions assume the overview's own screen size, so multi-monitor layouts are approximate.
- Live previews of windows on inactive workspaces can be blank; the window icon is shown instead.
- Notifications still go through SwayNC; there is no notification card.
