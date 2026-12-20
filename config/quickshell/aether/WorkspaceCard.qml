pragma ComponentBehavior: Bound

import QtQuick

// One workspace in the overview, drawn at screen aspect ratio with its windows scaled inside.
Rectangle {
    id: card

    // Row from Hypr.rows, or the trailing "new workspace" row ({ id, windows: [], isNew: true }).
    required property var row
    required property real zoom
    property bool live: true

    readonly property bool active: card.row.id === Hypr.focusedId
    property bool dragging: false

    signal workspaceChosen(int workspaceId)
    signal windowChosen(string address)

    radius: 16
    color: Theme.bgAlt
    border.width: card.active ? 3 : 1
    border.color: drop.containsDrag ? Theme.green : (card.active ? Theme.accent : Theme.border)

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: card.workspaceChosen(card.row.id)
    }

    Text {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: 12
        text: card.row.isNew ? "+" : card.row.id
        color: card.active ? Theme.accent : Theme.muted
        font.family: Theme.font
        font.pixelSize: 18
        font.bold: true
    }

    Text {
        anchors.centerIn: parent
        visible: card.row.windows.length === 0
        text: card.row.isNew ? "New workspace" : "Empty"
        color: Theme.muted
        font.family: Theme.font
        font.pixelSize: 14
    }

    Repeater {
        model: card.row.windows

        delegate: WindowTile {
            id: tileItem

            required property var modelData

            win: tileItem.modelData
            zoom: card.zoom
            live: card.live
            onActivated: card.windowChosen(tileItem.modelData.address)
            onDraggingChanged: card.dragging = tileItem.dragging
        }
    }

    DropArea {
        id: drop
        anchors.fill: parent

        onDropped: event => {
            if (event.source && event.source.address)
                Hypr.moveWindow(event.source.address, card.row.id);
        }
    }
}
