import Quickshell.Services.Mpris
import Quickshell.Widgets
import QtQuick

// Now-playing tile: cover art, click to play or pause. Hidden when no player is running.
Item {
    id: root

    // Prefer a player that is actually playing, otherwise the first one.
    function pick() {
        let list = Mpris.players.values;
        for (let i = 0; i < list.length; i++) {
            if (list[i].isPlaying)
                return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    readonly property var player: root.pick()
    readonly property bool shown: root.player !== null

    implicitHeight: root.shown ? 64 : 0

    Card {
        anchors.fill: parent
        visible: root.shown

        ClippingRectangle {
            anchors.fill: parent
            anchors.margins: 6
            radius: 8
            color: Theme.surface

            Image {
                anchors.fill: parent
                source: root.player ? root.player.trackArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }

            Rectangle {
                anchors.fill: parent
                color: area.containsMouse ? "#99000000" : "#44000000"
            }

            Text {
                anchors.centerIn: parent
                text: root.player && root.player.isPlaying ? "\uf04c" : "\uf04b"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 16
            }

            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.player && root.player.canTogglePlaying)
                        root.player.togglePlaying();
                }
            }
        }
    }
}
