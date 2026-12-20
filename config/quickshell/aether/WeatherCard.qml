import QtQuick
import QtQuick.Layouts

// Compact weather tile for the widget column.
Card {
    id: root

    readonly property bool shown: Weather.valid

    implicitHeight: col.implicitHeight + 14

    ColumnLayout {
        id: col

        anchors.centerIn: parent
        width: parent.width - 8
        spacing: 0

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Weather.icon
            color: Theme.yellow
            font.family: Theme.font
            font.pixelSize: 20
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Weather.temp + "\u00b0"
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 15
            font.bold: true
        }

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: Weather.desc
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 9
        }
    }
}
