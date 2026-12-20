import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick

// System tray (nm-applet, 1Password, ...). Left click activates, middle click is the secondary
// action, right click opens the application's menu.
Item {
    id: root

    // Set by the sidebar so menus can anchor to its window.
    property var parentWindow: null
    readonly property bool shown: SystemTray.items.values.length > 0

    implicitHeight: root.shown ? trayColumn.implicitHeight + 12 : 0

    Card {
        anchors.fill: parent
        visible: root.shown

        Column {
            id: trayColumn
            anchors.centerIn: parent
            spacing: 6

            Repeater {
                model: SystemTray.items

                delegate: MouseArea {
                    id: item

                    required property var modelData

                    width: 22
                    height: 22
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor

                    function openMenu() {
                        let p = item.mapToItem(null, 0, 0);
                        menu.anchor.rect = Qt.rect(p.x, p.y, item.width, item.height);
                        menu.open();
                    }

                    onClicked: mouse => {
                        if (mouse.button === Qt.MiddleButton) {
                            item.modelData.secondaryActivate();
                        } else if (mouse.button === Qt.RightButton || item.modelData.onlyMenu) {
                            if (item.modelData.hasMenu)
                                item.openMenu();
                        } else {
                            item.modelData.activate();
                        }
                    }

                    IconImage {
                        anchors.fill: parent
                        implicitSize: 22
                        source: item.modelData.icon
                    }

                    QsMenuAnchor {
                        id: menu
                        menu: item.modelData.menu
                        anchor.window: root.parentWindow
                        anchor.edges: Edges.Right
                        anchor.gravity: Edges.Right
                    }
                }
            }
        }
    }
}
