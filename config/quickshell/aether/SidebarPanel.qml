pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import QtQuick.Layouts
import "Logic.js" as Logic

// The widget column: clock, optional workspace minimap, media, tray, battery and quick launchers.
// Used by the persistent sidebar (Sidebar.qml) and shown inside the overview (Overview.qml), where
// it only exists while the overview is open.
Item {
    id: panel

    // Window that hosts the panel; tray menus are anchored to it.
    property var parentWindow: null
    property bool showMinimap: true
    property bool showOverviewButton: true

    signal overviewRequested()

    readonly property string home: Quickshell.env("HOME")

    implicitWidth: Theme.sidebarWindowWidth

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // One workspace step per wheel notch, whatever the device sends.
    Timer {
        id: wheelCooldown
        interval: 140
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.gap
        spacing: Theme.gap

        Card {
            Layout.fillWidth: true
            implicitHeight: clockColumn.implicitHeight + 16

            ColumnLayout {
                id: clockColumn
                anchors.centerIn: parent
                spacing: 0

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatTime(clock.date, "HH:mm")
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 16
                    font.bold: true
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(clock.date, "ddd d")
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 10
                }
            }
        }

        Loader {
            Layout.fillWidth: true
            source: "WeatherCard.qml"
            visible: item !== null && item.shown
        }

        Card {
            id: minimap
            Layout.fillWidth: true
            visible: panel.showMinimap
            implicitHeight: rowsColumn.implicitHeight + 12

            WheelHandler {
                onWheel: event => {
                    if (wheelCooldown.running || event.angleDelta.y === 0)
                        return;
                    wheelCooldown.restart();
                    Hypr.stepWorkspace(event.angleDelta.y > 0 ? -1 : 1);
                }
            }

            Column {
                id: rowsColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 6
                spacing: 4

                Repeater {
                    model: Hypr.rows

                    delegate: Rectangle {
                        id: row

                        required property var modelData
                        readonly property bool active: row.modelData.id === Hypr.focusedId

                        width: rowsColumn.width
                        height: Theme.rowHeight
                        radius: 8
                        color: row.active ? Theme.accentSoft : (rowArea.containsMouse ? Theme.selection : "transparent")
                        border.width: row.modelData.urgent ? 1 : 0
                        border.color: Theme.red

                        MouseArea {
                            id: rowArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Hypr.focusWorkspace(row.modelData.id)
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 4

                            Repeater {
                                model: Logic.cells(row.modelData, 3)

                                delegate: Item {
                                    id: cell

                                    required property var modelData

                                    width: Theme.iconSize
                                    height: Theme.iconSize

                                    AppIcon {
                                        anchors.fill: parent
                                        visible: cell.modelData.kind === "window"
                                        appId: cell.modelData.kind === "window" ? cell.modelData.window.appId : ""
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: cell.modelData.kind === "more"
                                        text: cell.modelData.kind === "more" ? "+" + cell.modelData.more : ""
                                        color: Theme.fgDim
                                        font.family: Theme.font
                                        font.pixelSize: 10
                                    }

                                    Rectangle {
                                        anchors.centerIn: parent
                                        visible: cell.modelData.kind === "empty"
                                        width: 4
                                        height: 4
                                        radius: 2
                                        color: row.active ? Theme.accent : Theme.muted
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: cell.modelData.kind === "window"
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Hypr.focusWindow(cell.modelData.window.address)
                                    }
                                }
                            }
                        }
                    }
                }

                // Mouse access to an unused workspace; Super + 1..9 still jumps straight there.
                Rectangle {
                    visible: Hypr.freeId > 0
                    width: rowsColumn.width
                    height: Theme.rowHeight
                    radius: 8
                    color: newArea.containsMouse ? Theme.selection : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pixelSize: 14
                    }

                    MouseArea {
                        id: newArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Hypr.focusWorkspace(Hypr.freeId)
                    }
                }
            }
        }

        // Optional sections. A failure in one of them must not take the sidebar down.
        Loader {
            Layout.fillWidth: true
            source: "Media.qml"
            visible: item !== null && item.shown
        }

        Item {
            Layout.fillHeight: true
        }

        Loader {
            Layout.fillWidth: true
            source: "Tray.qml"
            visible: item !== null && item.shown
            onLoaded: item.parentWindow = panel.parentWindow
        }

        Loader {
            Layout.fillWidth: true
            source: "Battery.qml"
            visible: item !== null && item.shown
        }

        Card {
            Layout.fillWidth: true
            implicitHeight: footer.implicitHeight + 8

            ColumnLayout {
                id: footer
                anchors.fill: parent
                anchors.margins: 4
                spacing: 2

                GlyphButton {
                    Layout.fillWidth: true
                    visible: panel.showOverviewButton
                    glyph: "\uf009"
                    tint: Theme.accent
                    onClicked: panel.overviewRequested()
                }

                GlyphButton {
                    Layout.fillWidth: true
                    glyph: "\uf028"
                    onClicked: Quickshell.execDetached(["pavucontrol"])
                    onScrolled: direction => Quickshell.execDetached(
                        ["swayosd-client", "--output-volume", direction > 0 ? "+5" : "-5"])
                }

                GlyphButton {
                    Layout.fillWidth: true
                    glyph: "\uf1eb"
                    onClicked: Quickshell.execDetached(["kitty", "-e", "nmtui"])
                }

                GlyphButton {
                    Layout.fillWidth: true
                    glyph: "\uf011"
                    tint: Theme.red
                    onClicked: Quickshell.execDetached([panel.home + "/.local/bin/aether-power-menu"])
                }
            }
        }
    }
}
