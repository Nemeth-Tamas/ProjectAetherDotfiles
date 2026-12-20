# Sidebar shell and workspace overview

[Back to README](../README.md) · [Keyboard shortcuts](keyboard-shortcuts.md) · [Quickshell configuration](../config/quickshell/aether/shell.qml)

Project Aether on bare-metal Hyprland has two desktop shells. Both are always installed, and exactly one runs at a time:

| Shell | What it is |
| --- | --- |
| `sidebar` (default) | A Quickshell left sidebar: clock, a workspace minimap (one row per workspace with one icon per window), media, tray, battery and quick buttons, plus a full-screen workspace overview with live window previews |
| `waybar` | The original floating Waybar |

Super + 1 through 9 is unchanged in both: it switches workspaces instantly. The minimap and overview are the mouse path; they never replace the keyboard binds.

## Choosing the default

```bash
bash bootstrap.sh --bare-metal --shell waybar --apply   # at install time
./update.sh --desktop --shell sidebar                   # at update time
aetherctl shell status | sidebar | waybar | toggle      # any time; swaps the running shell immediately
```

The choice is saved as `shell=` in `~/.local/state/aether/profile`. Updating without `--shell` keeps the saved choice. The KDE VM profile has no such choice.

## Using the overview

Super + O, `aetherctl overview` or the grid button at the bottom of the sidebar opens it. Click a workspace or window to go there, drag a window onto another workspace to move it, middle-click a window to close it, press Esc to leave. With Waybar active, Super + O only shows a hint.

## How it works

- `config/hypr/hyprland.lua` starts `~/.local/bin/aether-shell start` instead of Waybar.
- `aether-shell` (`config/aether/shell.sh`) starts the saved shell and stops the other. Quickshell stays alive with an error overlay when its configuration is broken, so readiness is the shell answering a `ping` IPC call. If that fails, the sidebar is stopped, a notification is shown and Waybar starts for this session while the saved default stays unchanged. The log is `~/.local/state/aether/shell.log`.
- The QML lives in `config/quickshell/aether/` and is deployed to `~/.config/quickshell/aether/`. `Hypr.qml` builds the rows from Quickshell's Hyprland bindings and issues Lua or legacy dispatchers depending on `Hyprland.usingLua`; `Logic.js` holds the pure logic that `tests/test-shell-logic.js` exercises.
- Sidebar sections that depend on optional services (media, tray, battery) load independently, so one failing does not take down the sidebar.

## Escape hatch

If the sidebar misbehaves: `aetherctl shell waybar` (or, with a broken session, run `~/.local/bin/aether-shell set waybar` from a TTY login).

## Status and limitations

Implemented; runtime acceptance on real Hyprland hardware is pending. The mocked tests (`tests/test-shell.sh`, `tests/test-shell-logic.js`, `tests/test-shell-qml.py`) cover the launcher, fallback, logic and file structure, not the QML itself, because Quickshell cannot run in CI.

- Overview card proportions assume the overview's own screen size, so multi-monitor layouts are approximate.
- Live previews of windows on inactive workspaces can be blank; the window icon is shown instead.
- Notifications still go through SwayNC; there is no notification card in the sidebar.
