import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#1a1b26"
    property string errorMessage: ""
    property bool busy: false
    function login() {
        if (busy || username.text.length === 0 || sessions.currentIndex < 0) return
        busy = true
        errorMessage = ""
        sddm.login(username.text, password.text, sessions.currentIndex)
    }
    Image {
        anchors.fill: parent
        source: "background.png"
        fillMode: Image.PreserveAspectCrop
    }
    Rectangle { anchors.fill: parent; color: "#1a1b26"; opacity: 0.42 }
    Column {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: 48
        spacing: 8
        Text { text: "A E T H E R"; color: "#7aa2f7"; font.pixelSize: 26; font.bold: true }
        Text { text: Qt.formatDateTime(clock.now, "dddd, d MMMM"); color: "#c0caf5"; font.pixelSize: 20 }
        Text { text: Qt.formatTime(clock.now, "HH:mm"); color: "#c0caf5"; font.pixelSize: 68; font.weight: Font.Light }
    }
    Timer { id: clock; property date now: new Date(); interval: 1000; repeat: true; running: true; onTriggered: now = new Date() }
    Rectangle {
        width: Math.min(420, parent.width - 48)
        height: form.implicitHeight + 64
        anchors.centerIn: parent
        radius: 20
        color: "#ed1a1b26"
        border.color: "#414868"
        border.width: 1
        ColumnLayout {
            id: form
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 32
            spacing: 14
            Text { text: "Welcome back"; color: "#c0caf5"; font.pixelSize: 28; font.bold: true }
            Text { text: "Sign in to your workstation"; color: "#a9b1d6"; font.pixelSize: 14 }
            TextField {
                id: username
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                text: userModel.lastUser || ""
                placeholderText: "Username"
                color: "#c0caf5"
                placeholderTextColor: "#a9b1d6"
                background: Rectangle { radius: 8; color: "#24283b"; border.color: username.activeFocus ? "#7aa2f7" : "#414868" }
                onAccepted: password.forceActiveFocus()
            }
            TextField {
                id: password
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                echoMode: TextInput.Password
                placeholderText: "Password"
                color: "#c0caf5"
                placeholderTextColor: "#a9b1d6"
                background: Rectangle { radius: 8; color: "#24283b"; border.color: password.activeFocus ? "#7aa2f7" : "#414868" }
                onAccepted: root.login()
            }
            ComboBox {
                id: sessions
                Layout.fillWidth: true
                model: sessionModel
                textRole: "name"
                currentIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
            }
            Button {
                id: loginButton
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                enabled: !root.busy
                text: root.busy ? "Signing in..." : "Sign in"
                contentItem: Text { text: loginButton.text; color: "#1a1b26"; font.bold: true; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                background: Rectangle { color: loginButton.down ? "#7dcfff" : "#7aa2f7"; radius: 8 }
                onClicked: root.login()
            }
            Text { Layout.fillWidth: true; text: root.errorMessage; color: "#f7768e"; wrapMode: Text.Wrap; visible: text.length > 0 }
        }
    }
    Row {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: 32
        spacing: 10
        Button { text: "Restart"; enabled: sddm.canReboot; onClicked: sddm.reboot() }
        Button { text: "Power off"; enabled: sddm.canPowerOff; onClicked: sddm.powerOff() }
    }
    Connections {
        target: sddm
        function onLoginFailed() { root.busy = false; root.errorMessage = "Login failed. Check your credentials."; password.clear(); password.forceActiveFocus() }
    }
    Component.onCompleted: {
        if (username.text.length > 0) password.forceActiveFocus()
        else username.forceActiveFocus()
    }
}
