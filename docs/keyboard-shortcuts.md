# Aether keyboard and desktop shortcuts

[Back to README](../README.md) · [Hyprland configuration](../config/hypr/hyprland.lua) · [Waybar configuration](../config/waybar/config.jsonc)

This reference describes the shortcuts actually defined by the Hyprland profile. **Super** is the Windows/logo key. The Hyprland bindings below are unchanged. See [KDE Plasma VM shortcuts](#kde-plasma-vm-shortcuts) for native equivalents and KDE-specific behavior.

## Launch applications

| Shortcut | Action |
| --- | --- |
| Super + Enter | Open Kitty terminal |
| Super + D | Open Aether Command Center (Rofi) |
| Super + E | Open Thunar file manager |
| Super + B | Open Firefox |

## Aether Command Center

Super + D or the Arch icon opens Apps. Click any mode tab, or use Tab / Shift + Tab to switch modes. Use Up / Down for results, Enter to select, Escape to close.

| Mode | Purpose |
| --- | --- |
| Apps | Installed GUI apps, safe power actions and searchable mode shortcuts |
| Windows | Find and focus open windows (Wayland compositor support required) |
| Files | Browse directories, open files in their default apps; hidden files off by default |
| SSH | Saved hosts from OpenSSH config and known_hosts; opens Kitty |
| Run | Executables on PATH; Ctrl + Enter executes typed input, Shift + Enter launches selected command in Kitty |


Search Apps for "Browse Files", "SSH Connections", "Run Command", "Calculator" or "Switch Windows" to jump straight to that mode instead of cycling. SSH aliases are configured locally in ~/.ssh/config; do not commit credentials or host-specific data. Use Kitty directly for pipelines, shell expansions and interactive commands. The file browser is not a recursive Spotlight index. Rofi run/SSH history and entry history are disabled; clipboard history is now enabled for ordinary text. Calculator plugin history is independent of Rofi's history. Calculator runs separately to avoid plugin state leaking into the tab cycle. Ctrl+U clears the search field.

### Searchable quick actions (Apps tab)

| Search | Action |
| --- | --- |
| Calculator | Standalone calculator with live results |
| Find Files | Recursive search of up to 20,000 non-hidden home files/folders; respects ignore rules and excludes generated trees |
| Git Projects | Find Git repositories under ~/projects (six levels); open Kitty in the selected repo |
| Serial Console | Select a connected serial device and baud rate, then open Picocom |
| Web Search | Enter a Google query in the default browser |
| Quick Links | Documentation and locally configured links |
| System Tools | Network, audio, Bluetooth, monitor, journal and USB tools |
| Emoji Picker | Search and copy emojis |
| Clipboard History | Search and copy a previous text entry |
| Clear Clipboard History | Confirm clearing the history and current clipboard |

Add your own HTTP(S) links in ~/.config/aether/links.tsv as one label, literal tab, URL per line. Keep local links and secrets out of Git. Clipboard history stores up to 500 ordinary text and image items locally in `$XDG_STATE_HOME/aether/clipboard/db` (default ~/.local/state/aether/clipboard/db). It is not encrypted. Cliphist skips entries explicitly marked sensitive, but unmarked passwords and tokens may still be saved; never use it as a password manager. Stop the watcher with `systemctl --user stop aether-clipboard.service`; it starts again on next Hyprland login. Clear history is not secure disk erasure.

## Clipboard history popup

Hyprland only. Super + V opens it next to the mouse pointer; type to search.

| Key | Action |
| --- | --- |
| Enter | Paste into the previously focused window (Ctrl+Shift+V in terminals) |
| Shift + Enter | Copy without pasting |
| Ctrl + 1..9 | Paste one of the first nine visible rows |
| Shift + Delete | Remove the selected entry |
| Ctrl + Shift + Delete | Clear all history (asks first) |
| Super + V / Esc | Close |

## Windows and workspaces

| Shortcut | Action |
| --- | --- |
| Super + Q | Close focused window |
| Super + V | Open clipboard history popup (see below) |
| Super + Shift + V | Toggle floating state of focused window |
| Super + F | Toggle true fullscreen for focused window (hide Waybar; press again to restore) |
| Super + Tab | Cycle to next window (including Monocle) |
| Super + Shift + Tab | Cycle to previous window (including Monocle) |
| Super + T | Cycle the current workspace layout: Dwindle, Master, Scrolling, Monocle |
| Super + Shift + T | Layout-specific: toggle split in Dwindle, cycle orientation in Master, cycle focused column width in Scrolling (no action in Monocle) |
| Super + Arrow keys | Focus the neighboring window |
| Super + Shift + Arrow keys | Swap focused window with its neighbor in that direction |
| Super + Ctrl + Left / Right | Reduce / increase focused window width by 40 pixels per step |
| Super + Ctrl + Up / Down | Reduce / increase focused window height by 40 pixels per step |
| Super + Alt + Arrow keys | Move focused window in that direction using layout-aware movement |
| Super + left mouse drag | Move window interactively |
| Super + right mouse drag | Resize window interactively |
| Super + 1 through 9 | Focus workspace 1 through 9 |
| Super + Shift + 1 through 9 | Move focused window to workspace 1 through 9 |

Hold the resize shortcut to repeat it. Tiled resizing and movement depend on the layout and available space; directional focus or movement may cross monitors at an edge. Swap exchanges positions, while move can rearrange the layout. Use Super + Shift + V first if you prefer freely moving a floating window.

Workspace bindings use physical number-row keycodes rather than character names, so they are intended to work regardless of the selected Hungarian, US, UK or German layout. Use the number row above the letters, not the numeric keypad.

## Layout styles

- Dwindle: the existing recursive tiling layout.
- Master: centered main pane (34% width) and side stacks; with three tiled windows this is intended to give approximately equal columns. With fewer windows, the standard fallback applies.
- Scrolling: new columns default to about one-third of the screen width, with additional columns scrolling off-screen.
- Monocle: focus one window at a time; use Super + Tab and Super + Shift + Tab to bring the next or previous tiled window to the front.

Layouts are selected per workspace for the current session; persistence across reloads or restarts is not provided. Exact geometry depends on the window count, available space and application constraints.

## Kitty and Zsh command-line editing

| Shortcut | Action |
| --- | --- |
| Ctrl + Left | Move cursor backward by one word |
| Ctrl + Right | Move cursor forward by one word |
| Delete | Delete character after cursor |
| Home / End | Jump to beginning / end of command line (End can accept a suggestion) |
| Right (at end of command) | Accept the inline suggestion |
| Ctrl + Right (at end of command) | Accept the next suggested word |
| Tab | Complete input or open the completion selection menu |
| Tab / Shift + Tab or arrows (in completion menu) | Move between matches |
| Enter (in completion menu) | Accept selected completion |

Inline suggestions use history first and completion second, displayed in muted Tokyo Night gray. Syntax highlighting distinguishes recognized commands, arguments and unknown commands while typing. The visible multi-candidate menu is opened with Tab; there is no continuously expanding list while typing. Both profiles install the plugins from Arch's official repositories.

These bindings are implemented in Zsh's line editor (Emacs and vi insert keymaps), not globally in Kitty. Full-screen terminal applications and remote shells retain their own keybindings.

## Kitty transparency

Kitty defaults to 68% background opacity, with fully opaque text. In a newly opened Kitty window, use Ctrl + Shift + A followed by M to increase opacity, or Ctrl + Shift + A followed by L to decrease opacity (Kitty's built-in shortcuts). Existing windows must be reopened once to enable dynamic opacity.

## Power actions

Open Super + D and search for **Shut down** or **Restart**. Both appear as normal desktop entries and require an explicit second selection in the confirmation dialog. Cancel is selected by default. Escape or Enter on Cancel does nothing. Save your work before selecting the action.

## Session and screenshots

| Shortcut | Action |
| --- | --- |
| Super + L | Lock with Hyprlock |
| Super + O | Toggle the workspace overview (also the grid button in Waybar) |
| Four-finger swipe up / down (touchpad) | Open / close the workspace overview |
| Super + Shift + Q | Exit Hyprland session (save your work first) |
| Print Screen | Select an area with Slurp; Grim captures it to the clipboard via wl-copy |

The screenshot binding does not save a file automatically. Paste it into an application, or save the clipboard explicitly:

```bash
wl-paste --type image/png > screenshot.png
```

## Laptop function keys

Use the relevant Fn combination if required by the laptop firmware.

| Key event | Action |
| --- | --- |
| XF86AudioRaiseVolume | Increase volume by 5 percentage points, capped at 100% |
| XF86AudioLowerVolume | Decrease volume by 5 percentage points |
| XF86AudioMute | Toggle output mute |
| XF86MonBrightnessUp | Increase brightness by 5 percentage points |
| XF86MonBrightnessDown | Decrease brightness by 5 percentage points |

Volume and brightness changes use SwayOSD for visual feedback.

## Workspace overview and sidebar mouse controls

See [Workspace overview and sidebar shell](sidebar.md). Super + 1 through 9 still jumps straight to a workspace.

| Where | Interaction |
| --- | --- |
| Overview | Click a workspace or window to go there; drag a window onto another workspace to move it; middle-click a window to close it; scroll or arrows to browse; 1 through 9 jump; Enter confirms; Esc closes |
| Overview, left column | Clock, weather, media, tray, battery; volume (click Pavucontrol, scroll to adjust), network (nmtui) and power menu buttons. Only shown while the overview is open |
| Sidebar shell: minimap row | Click to switch to that workspace; scroll over the minimap to step through workspaces |
| Sidebar shell: window icon | Click to focus that window |
| Sidebar shell: `+` tile | Click to open the lowest unused workspace |

Choose Waybar or the persistent sidebar with `aetherctl shell waybar|sidebar|toggle`.

## Waybar mouse controls

| Module | Interaction |
| --- | --- |
| Arch logo | Click to open Rofi |
| Workspaces | Click to activate a workspace |
| Clock | Click to toggle time/date; hover for full date |
| CPU / RAM | Click to open Btop in Kitty |
| Network | Click to open nmtui; hover for connection details |
| Brightness | Scroll up/down to adjust |
| Volume | Click to open Pavucontrol; scroll to adjust |
| Battery | Hover for percentage and estimated time |
| Power profile | Click to cycle available profiles; hover for current profile |
| System tray | Application-specific menus |
| Lock | Click to request session lock |

## Inspect and customize

Run from a terminal inside the graphical Hyprland session:

```bash
hyprctl binds
hyprctl configerrors
hyprctl reload
```

Edit the repository's `config/hypr/hyprland.lua` to change bindings, then deploy with the bootstrap. The installed file is normally `~/.config/hypr/hyprland.lua`. Local edits to managed files are backed up and may be replaced during deployment.

There is currently no custom workspace 10 binding. Application-specific shortcuts remain controlled by the applications themselves.

## KDE Plasma VM shortcuts

The KDE profile provisions these native shortcuts at graphical login or desktop update. Super is Meta. Existing unrelated shortcuts are retained where possible; these managed combinations take precedence. Nine virtual desktops are provisioned in three rows; existing desktops are never removed.

| Shortcut | KDE action |
| --- | --- |
| Super + Enter | Kitty |
| Super + D | Aether Command Center (Rofi) |
| Super + E | Dolphin |
| Super + B | Firefox |
| Super + Q | Close window |
| Super + Shift + Q | Show logout confirmation |
| Super + F | Toggle fullscreen |
| Super + V | Keep window above others (KDE has no Hyprland floating toggle) |
| Super + T | Open native tile editor |
| Super + Shift + T | Toggle desktop grid (native equivalent, not Hyprland layout cycling) |
| Super + Tab / Super + Shift + Tab | Native window cycling |
| Super + L | Native lock screen |
| Super + Arrows | Directional window focus |
| Super + Shift + Arrows | Quick tile active window (not a literal swap) |
| Super + Ctrl + Arrows | Shrink/grow window horizontally or vertically |
| Super + Alt + Arrows | Pack/move window in direction |
| Super + left/right mouse drag | Move/resize window |
| Super + 1–9 | Switch virtual desktop |
| Super + Shift + 1–9 | Move active window to virtual desktop |
| Print Screen | Spectacle area capture to clipboard |

KDE-specific shortcuts: Alt+Tab remains an alternative to window cycling; Meta+W opens Overview; Meta+G opens Grid View; Alt+F2 opens KRunner where available. KDE's native tiling is not Hyprland's dynamic layout engine: pane swapping, fixed-pixel resize and layout cycling are not identical. Modifier and number-row mappings use Qt logical keys and need keyboard-layout and Hyper-V host interception testing. Initial VM testing passed most shortcuts; moving windows between numbered desktops remains unresolved. The KDE Command Center shares the Rofi theme and Apps, Files, SSH and Run modes; use Switch Windows to open KDE Overview. KDE uses native Klipper rather than Aether's separate persistent clipboard watcher. Search Apps for Calculator and the shared engineering actions.
