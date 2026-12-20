import Quickshell.Services.UPower
import QtQuick

// Battery percentage for laptops. Hidden when UPower reports no battery.
Item {
    id: root

    readonly property var device: UPower.displayDevice
    readonly property bool shown: root.device !== null && root.device.ready && root.device.isPresent
    readonly property real percent: {
        if (!root.shown)
            return 0;
        // UPower reports 0..100; some Quickshell builds scale it to 0..1.
        var p = root.device.percentage;
        return p <= 1 ? p * 100 : p;
    }
    readonly property bool charging: root.shown && root.device.state === UPowerDeviceState.Charging

    implicitHeight: root.shown ? 30 : 0

    Card {
        anchors.fill: parent
        visible: root.shown

        Text {
            anchors.centerIn: parent
            text: (root.charging ? "\uf0e7 " : "") + Math.round(root.percent) + "%"
            color: root.percent <= 10 ? Theme.red : (root.percent <= 25 ? Theme.yellow : Theme.green)
            font.family: Theme.font
            font.pixelSize: 11
        }
    }
}
