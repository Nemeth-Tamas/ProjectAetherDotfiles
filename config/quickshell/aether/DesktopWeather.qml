import Quickshell
import Quickshell.Wayland
import QtQuick

// The same weather, pinned to the top-left corner of the desktop. It sits above the wallpaper and
// below every window, so it is only visible on an uncovered desktop.
PanelWindow {
    id: win

    // Extra left margin when the persistent sidebar occupies the edge.
    property int sidebarOffset: 0

    visible: Weather.valid
    anchors {
        top: true
        left: true
    }
    margins.top: 52
    margins.left: 20 + win.sidebarOffset
    implicitWidth: 236
    implicitHeight: box.implicitHeight
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "aether-weather"

    Rectangle {
        id: box

        anchors.fill: parent
        implicitHeight: content.implicitHeight + 24
        radius: Theme.radius
        color: Theme.bg
        opacity: 0.9
        border.width: 1
        border.color: Theme.border

        Row {
            id: content

            anchors.centerIn: parent
            spacing: 14

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Weather.icon
                color: Theme.yellow
                font.family: Theme.font
                font.pixelSize: 38
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                Text {
                    text: Weather.temp + "\u00b0C"
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 26
                    font.bold: true
                }

                Text {
                    width: 140
                    elide: Text.ElideRight
                    text: Weather.desc
                    color: Theme.fgDim
                    font.family: Theme.font
                    font.pixelSize: 11
                }

                Text {
                    width: 140
                    elide: Text.ElideRight
                    text: Weather.city
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 10
                }

                Text {
                    text: Weather.low + "\u00b0 / " + Weather.high + "\u00b0   " + Weather.wind + " km/h"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 10
                }
            }
        }
    }
}
