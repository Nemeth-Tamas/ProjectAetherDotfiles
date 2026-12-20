pragma ComponentBehavior: Bound

import Quickshell.Wayland
import QtQuick
import "Logic.js" as Logic

// One window inside a workspace card: live preview (icon until the first frame arrives),
// click to focus, middle click to close, drag onto another card to move it there.
Item {
    id: tile

    // Entry from Hypr.rows: { toplevel, address, appId, x, y, w, h, monitor }.
    required property var win
    // Card pixels per layout pixel.
    required property real zoom
    property bool live: true

    readonly property bool dragging: dragger.Drag.active
    readonly property var monitorOrigin: {
        let mon = tile.win.monitor;
        let ipc = mon && mon.lastIpcObject ? mon.lastIpcObject : null;
        return ipc ? { x: ipc.x, y: ipc.y } : { x: 0, y: 0 };
    }
    readonly property var geometry: Logic.tileRect(tile.win, tile.monitorOrigin, tile.zoom)

    signal activated()

    x: tile.geometry.x
    y: tile.geometry.y
    width: tile.geometry.w
    height: tile.geometry.h
    z: tile.dragging ? 1000 : 0

    Item {
        id: dragger

        // Read by the DropArea of the card it is dropped on.
        readonly property string address: tile.win.address

        width: tile.width
        height: tile.height

        Drag.active: area.drag.active
        Drag.source: dragger
        Drag.hotSpot.x: dragger.width / 2
        Drag.hotSpot.y: dragger.height / 2

        Rectangle {
            anchors.fill: parent
            radius: 6
            color: Theme.surface
            border.width: area.containsMouse ? 2 : 1
            border.color: area.containsMouse ? Theme.accent : Theme.border
        }

        AppIcon {
            anchors.centerIn: parent
            visible: !preview.hasContent
            appId: tile.win.appId
            size: Math.max(16, Math.min(40, Math.min(dragger.width, dragger.height) * 0.5))
        }

        ScreencopyView {
            id: preview
            anchors.fill: parent
            captureSource: tile.win.toplevel ? tile.win.toplevel.wayland : null
            live: tile.live
        }

        Rectangle {
            visible: dragger.width > 110 && dragger.height > 40
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 16
            color: "#99000000"

            Text {
                anchors.fill: parent
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: tile.win.toplevel ? tile.win.toplevel.title : ""
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 9
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            drag.target: dragger

            onClicked: mouse => {
                if (mouse.button === Qt.MiddleButton)
                    Hypr.closeWindow(tile.win.address);
                else
                    tile.activated();
            }

            onReleased: {
                dragger.Drag.drop();
                dragger.x = 0;
                dragger.y = 0;
            }
        }
    }
}
