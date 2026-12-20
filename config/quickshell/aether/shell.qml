import Quickshell
import Quickshell.Io
import QtQuick

// Project Aether desktop shell parts (Hyprland), started by `aether-shell start` with
// AETHER_SHELL_MODE set to the saved choice:
//   waybar   (default) Waybar stays the bar; this only provides the workspace overview, whose left
//            widget column (clock, media, tray, battery, launchers) exists only while it is open.
//   sidebar  persistent left sidebar with a workspace minimap, plus the same overview.
// Switch with `aetherctl shell sidebar|waybar|toggle`.
ShellRoot {
    id: root

    readonly property string mode: Quickshell.env("AETHER_SHELL_MODE") === "sidebar" ? "sidebar" : "waybar"
    readonly property bool persistent: root.mode === "sidebar"

    property bool overviewOpen: false

    Variants {
        model: root.persistent ? Quickshell.screens : []

        delegate: Component {
            Sidebar {
                required property var modelData

                screen: modelData
                onOverviewRequested: root.overviewOpen = !root.overviewOpen
            }
        }
    }

    // Weather pinned to the desktop corner of the first screen.
    Variants {
        model: Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : []

        delegate: Component {
            DesktopWeather {
                required property var modelData

                screen: modelData
                sidebarOffset: root.persistent ? Theme.sidebarWindowWidth : 0
            }
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            Overview {
                required property var modelData

                screen: modelData
                withPanel: !root.persistent
                open: root.overviewOpen
                onCloseRequested: root.overviewOpen = false
            }
        }
    }

    // `aether-shell` waits for ping to answer before it considers the shell parts started.
    IpcHandler {
        target: "shell"

        function ping(): string {
            return "pong";
        }

        function mode(): string {
            return root.mode;
        }
    }

    IpcHandler {
        target: "overview"

        function toggle(): void {
            root.overviewOpen = !root.overviewOpen;
        }

        function open(): void {
            root.overviewOpen = true;
        }

        function close(): void {
            root.overviewOpen = false;
        }
    }
}
