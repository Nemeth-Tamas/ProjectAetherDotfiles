import Quickshell
import Quickshell.Io
import QtQuick

// Project Aether sidebar shell (Hyprland). Started by `aether-shell start`; the Waybar profile is
// the alternative. Switch with `aetherctl shell sidebar|waybar|toggle`.
ShellRoot {
    id: root

    property bool overviewOpen: false

    Variants {
        model: Quickshell.screens

        delegate: Component {
            Sidebar {
                required property var modelData

                screen: modelData
                onOverviewRequested: root.overviewOpen = !root.overviewOpen
            }
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            Overview {
                required property var modelData

                screen: modelData
                open: root.overviewOpen
                onCloseRequested: root.overviewOpen = false
            }
        }
    }

    // `aether-shell` waits for this to answer before it considers the sidebar started.
    IpcHandler {
        target: "shell"

        function ping(): string {
            return "pong";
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
