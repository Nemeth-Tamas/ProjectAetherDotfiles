import Quickshell
import QtQuick

// Persistent left sidebar (the "sidebar" desktop shell): the widget column plus the workspace
// minimap, one row per workspace and one icon per window.
PanelWindow {
    id: win

    signal overviewRequested()

    anchors {
        top: true
        bottom: true
        left: true
    }
    implicitWidth: Theme.sidebarWindowWidth
    color: "transparent"

    SidebarPanel {
        anchors.fill: parent
        parentWindow: win
        showMinimap: true
        showOverviewButton: true
        onOverviewRequested: win.overviewRequested()
    }
}
