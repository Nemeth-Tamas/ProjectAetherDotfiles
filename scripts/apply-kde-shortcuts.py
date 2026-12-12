#!/usr/bin/env python3
"""Aether's native Plasma 6 keyboard mappings, applied through KGlobalAccel."""
import os
import subprocess
from pathlib import Path

META, SHIFT, CTRL, ALT = 0x10000000, 0x02000000, 0x04000000, 0x08000000
ARROWS = {"Left": 0x01000012, "Up": 0x01000013, "Right": 0x01000014, "Down": 0x01000015}
RETURN, PRINT = 0x01000004, 0x01000009

def native(component, action, label, key):
    return ([component, action, "KWin" if component == "kwin" else "Session Management", label], key)

def mappings():
    result = [
        native("kwin", "Window Close", "Close Window", META | ord("Q")),
        native("kwin", "Window Fullscreen", "Make Window Fullscreen", META | ord("F")),
        native("kwin", "Window Above Other Windows", "Keep Window Above Others", META | ord("V")),
        native("kwin", "Edit Tiles", "Toggle Tiles Editor", META | ord("T")),
        native("kwin", "Grid View", "Toggle Grid View", META | SHIFT | ord("T")),
        native("ksmserver", "Log Out", "Show Logout Screen", META | SHIFT | ord("Q")),
    ]
    for n in range(1, 10):
        for action, modifiers in [(f"Switch to Desktop {n}", META), (f"Window to Desktop {n}", META | SHIFT)]:
            result.append(native("kwin", action, action, modifiers | ord(str(n))))
    for direction, key in ARROWS.items():
        tile = {"Up": "Top", "Down": "Bottom"}.get(direction, direction)
        resize = {"Left": "Shrink Horizontal", "Right": "Grow Horizontal", "Up": "Shrink Vertical", "Down": "Grow Vertical"}[direction]
        result.extend([
            native("kwin", f"Switch Window {direction}", f"Switch Window {direction}", META | key),
            native("kwin", f"Window Quick Tile {tile}", f"Quick Tile Window {tile}", META | SHIFT | key),
            native("kwin", f"Window {resize}", f"Window {resize}", META | CTRL | key),
            native("kwin", f"Window Pack {direction}", f"Move Window {direction}", META | ALT | key),
        ])
    return result

LAUNCHERS = [
    ("terminal", "Aether Terminal", "kitty", "utilities-terminal", META | RETURN),
    ("command-center", "Aether Command Center", "rofi -show drun", "system-search", META | ord("D")),
    ("files", "Aether Files", "dolphin", "system-file-manager", META | ord("E")),
    ("browser", "Aether Browser", "firefox", "web-browser", META | ord("B")),
    ("screenshot", "Aether Area Screenshot", "spectacle -r -b -c", "spectacle", PRINT),
]

def apply():
    import dbus
    bus = dbus.SessionBus()
    accel = dbus.Interface(bus.get_object("org.kde.kglobalaccel", "/kglobalaccel"), "org.kde.KGlobalAccel")
    desktop_obj = bus.get_object("org.kde.KWin", "/VirtualDesktopManager")
    desktop_iface = "org.kde.KWin.VirtualDesktopManager"
    props = dbus.Interface(desktop_obj, "org.freedesktop.DBus.Properties")
    desktops = dbus.Interface(desktop_obj, desktop_iface)
    count = int(props.Get(desktop_iface, "count"))
    for n in range(count, 9):
        desktops.createDesktop(dbus.UInt32(n), f"Desktop {n+1}")
    if int(props.Get(desktop_iface, "count")) < 9:
        raise RuntimeError("KWin did not create nine virtual desktops")
    props.Set(desktop_iface, "rows", dbus.UInt32(3))

    data = Path(os.environ.get("XDG_DATA_HOME", str(Path.home() / ".local/share")))
    bindings = [(action, key, False) for action, key in mappings()]
    # KMenuEdit uses desktop files under kglobalaccel for command launchers.
    for slug, name, command, icon, key in LAUNCHERS:
        filename = f"aether-kde-{slug}.desktop"
        directory = data / "kglobalaccel"
        directory.mkdir(parents=True, exist_ok=True)
        path = directory / filename
        content = f"[Desktop Entry]\nType=Application\nName={name}\nExec={command}\nIcon={icon}\nTerminal=false\nX-KDE-GlobalAccel-CommandShortcut=true\n"
        if not path.exists() or path.read_text() != content:
            path.write_text(content)
        bindings.append(([filename, "_launch", name, f"Launch {name}"], key, True))

    def keys(action):
        return [int(k) for k in accel.shortcut(dbus.Array(action, signature="s")) if int(k)]

    def assign(action, values, launch=False):
        aid = dbus.Array(action, signature="s")
        values = list(dict.fromkeys(values))
        vals = dbus.Array(values, signature="i")
        if launch:
            accel.doRegister(aid)
        # NoAutoloading (4); SetPresent (2) for new command launchers.
        actual = [int(k) for k in accel.setShortcut(aid, vals, dbus.UInt32(6 if launch else 4)) if int(k)]
        accel.setForeignShortcut(aid, dbus.Array(actual, signature="i"))
        if set(actual) != set(values):
            raise RuntimeError(f"Shortcut assignment rejected: {action[:2]} requested {values}, got {actual}")

    # Release only requested combinations from previous owners, keeping other aliases.
    desired = {key: tuple(action[:2]) for action, key, _ in bindings}
    for key, target in desired.items():
        owner = list(map(str, accel.action(dbus.Int32(key))))
        if len(owner) == 4 and tuple(owner[:2]) != target:
            assign(owner, [k for k in keys(owner) if k != key])

    for action, key, launch in bindings:
        old = keys(action)
        retained = [k for k in old if k not in desired or desired[k] == tuple(action[:2])]
        assign(action, retained + [key], launch)
        if key not in keys(action):
            raise RuntimeError(f"Readback failed for {action[:2]}")
    for key, target in desired.items():
        owner = tuple(map(str, accel.action(dbus.Int32(key))))
        if owner[:2] != target:
            raise RuntimeError(f"Shortcut ownership mismatch: {key}: {owner}, expected {target}")

    for name, value in [("CommandAllKey", "Meta"), ("CommandAll1", "Move"), ("CommandAll3", "Resize")]:
        subprocess.run(["kwriteconfig6", "--file", "kwinrc", "--group", "MouseBindings", "--key", name, value], check=True)
    subprocess.run(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.reconfigure"], check=True)
    print(f"KDE shortcuts: {len(bindings)} mappings verified; nine desktops, Meta mouse bindings configured.")

if __name__ == "__main__":
    apply()
