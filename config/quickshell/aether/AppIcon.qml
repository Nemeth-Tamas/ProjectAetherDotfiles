import Quickshell
import Quickshell.Widgets
import QtQuick

// Application icon resolved from a Wayland app id through the desktop entries and icon theme.
Item {
    id: root

    property string appId: ""
    property int size: Theme.iconSize

    implicitWidth: size
    implicitHeight: size

    readonly property var entry: root.appId !== "" ? DesktopEntries.heuristicLookup(root.appId) : null
    readonly property string iconName: root.entry && root.entry.icon ? root.entry.icon : root.appId.toLowerCase()

    IconImage {
        anchors.fill: parent
        implicitSize: root.size
        source: Quickshell.iconPath(root.iconName, "application-x-executable")
    }
}
