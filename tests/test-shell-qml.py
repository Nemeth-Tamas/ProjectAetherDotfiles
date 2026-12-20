"""Structural checks for the Quickshell config. This does not run QML (that needs Quickshell and a
compositor); it catches the mistakes that would only show up at runtime: unbalanced braces,
references to Theme/Hypr members that do not exist, and local component types that are missing."""
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1] / "config/quickshell/aether"
files = sorted(root.glob("*.qml"))
assert files, "no QML files found"
errors = []


def strip(text):
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = re.sub(r'"(?:\\.|[^"\\\n])*"', '""', text)
    text = re.sub(r"'(?:\\.|[^'\\\n])*'", "''", text)
    return re.sub(r"//[^\n]*", "", text)


bare = {f.stem: strip(f.read_text()) for f in files}

for name, text in bare.items():
    for open_, close in ("{}", "()", "[]"):
        if text.count(open_) != text.count(close):
            errors.append(f"{name}.qml: unbalanced {open_}{close}")

members = lambda text: set(re.findall(r"(?:readonly\s+)?property\s+\w+\s+(\w+)|function\s+(\w+)", text))
def names(text):
    return {a or b for a, b in members(text)}

theme, hypr, weather = names(bare["Theme"]), names(bare["Hypr"]), names(bare["Weather"])
if "pragma Singleton" not in (root / "Theme.qml").read_text():
    errors.append("Theme.qml must be a singleton")
if "pragma Singleton" not in (root / "Hypr.qml").read_text():
    errors.append("Hypr.qml must be a singleton")
if "pragma Singleton" not in (root / "Weather.qml").read_text():
    errors.append("Weather.qml must be a singleton")
for name, text in bare.items():
    if name != "Weather":
        for m in set(re.findall(r"\bWeather\.(\w+)", text)):
            if m not in weather:
                errors.append(f"{name}.qml uses Weather.{m} which Weather.qml does not define")
    if name != "Theme":
        for m in set(re.findall(r"\bTheme\.(\w+)", text)):
            if m not in theme:
                errors.append(f"{name}.qml uses Theme.{m} which Theme.qml does not define")
    if name != "Hypr":
        for m in set(re.findall(r"\bHypr\.(\w+)", text)):
            if m not in hypr:
                errors.append(f"{name}.qml uses Hypr.{m} which Hypr.qml does not define")

local = set(bare)
builtin_roots = {"Quickshell", "Hyprland", "Mpris", "UPower", "SystemTray"}
for name, text in bare.items():
    for typ in set(re.findall(r"^\s*([A-Z]\w+)\s*\{", text, flags=re.M)):
        if typ in local or typ in {
            "Item", "Rectangle", "Text", "Row", "Column", "Repeater", "ListView", "MouseArea", "Timer",
            "Connections", "Loader", "PanelWindow", "Variants", "IpcHandler", "ShellRoot", "ScreencopyView",
            "IconImage", "SystemClock", "QsMenuAnchor", "WheelHandler", "DropArea", "Drag", "Image",
            "Behavior", "NumberAnimation", "ColorAnimation", "Singleton", "Scope", "Component",
            "Shortcut", "HoverHandler", "TapHandler", "Keys", "ClippingRectangle", "ColumnLayout",
            "RowLayout", "Layout", "Process", "StdioCollector",
        }:
            continue
        errors.append(f"{name}.qml instantiates unknown type {typ}")

shell = bare["shell"]
for needed in ("Sidebar", "Overview", "IpcHandler"):
    if needed not in shell:
        errors.append(f"shell.qml does not use {needed}")
if 'target: "shell"' not in (root / "shell.qml").read_text() or '"pong"' not in (root / "shell.qml").read_text():
    errors.append("shell.qml must answer the ping IPC that aether-shell uses as its readiness check")

text = (root / "shell.qml").read_text()
for needed in ("function mode(): string", "AETHER_SHELL_MODE", "withPanel"):
    if needed not in text:
        errors.append(f"shell.qml lacks {needed}")
if "SidebarPanel" not in bare["Overview"]:
    errors.append("Overview.qml must embed the SidebarPanel widget column for the Waybar shell")

if errors:
    print("\n".join("FAIL " + e for e in errors))
    sys.exit(1)
print(f"PASS shell-qml {len(files)} files: braces balanced, Theme/Hypr references resolve, ping IPC present")
