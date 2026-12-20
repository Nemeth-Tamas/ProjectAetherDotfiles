import QtQuick

// Square-ish icon button for the sidebar footer. Wheel input is forwarded through scrolled().
Rectangle {
    id: root

    property string glyph: ""
    property color tint: Theme.fgDim

    signal clicked()
    signal scrolled(int direction)

    implicitHeight: 32
    radius: 10
    color: area.containsMouse ? Theme.selection : "transparent"

    Text {
        anchors.centerIn: parent
        text: root.glyph
        color: area.containsMouse ? Theme.fg : root.tint
        font.family: Theme.font
        font.pixelSize: 15
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
        onWheel: wheel => root.scrolled(wheel.angleDelta.y > 0 ? 1 : -1)
    }
}
