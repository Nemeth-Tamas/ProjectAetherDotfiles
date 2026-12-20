pragma Singleton

import Quickshell
import QtQuick

// Tokyo Night palette shared with Waybar, Rofi and the terminal.
Singleton {
    readonly property color bg: "#1a1b26"
    readonly property color bgAlt: "#16161e"
    readonly property color card: "#ee1a1b26"
    readonly property color surface: "#24283b"
    readonly property color border: "#414868"
    readonly property color selection: "#33467c"
    readonly property color fg: "#c0caf5"
    readonly property color fgDim: "#a9b1d6"
    readonly property color muted: "#565f89"
    readonly property color accent: "#7aa2f7"
    readonly property color accentSoft: "#557aa2f7"
    readonly property color purple: "#bb9af7"
    readonly property color cyan: "#7dcfff"
    readonly property color green: "#9ece6a"
    readonly property color yellow: "#e0af68"
    readonly property color red: "#f7768e"
    readonly property color scrim: "#cc15161e"

    readonly property string font: "JetBrainsMono Nerd Font"

    // Sidebar geometry. The window is panelWidth plus a gap on every side.
    readonly property int panelWidth: 64
    readonly property int gap: 8
    readonly property int radius: 12
    readonly property int sidebarWindowWidth: panelWidth + 2 * gap
    readonly property int rowHeight: 24
    readonly property int iconSize: 16
}
