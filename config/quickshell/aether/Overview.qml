pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick

// Full-screen workspace overview: every workspace as a wide card, stacked one below the other,
// with live window previews. Click a card or window to switch, middle-click a window to close it,
// drag a window onto another card to move it, scroll to browse. Super + 1..9 keeps switching
// instantly, with or without it.
// With the Waybar shell the widget column (clock, media, tray, battery, launchers) slides in on the
// left only while the overview is open (withPanel). With the persistent sidebar it is already there.
PanelWindow {
    id: win

    property bool open: false
    property bool withPanel: true

    signal closeRequested()

    // Rows plus a trailing card for the lowest unused workspace.
    readonly property var cards: Hypr.freeId > 0
        ? Hypr.rows.concat([{ id: Hypr.freeId, urgent: false, windows: [], isNew: true }])
        : Hypr.rows

    function activeIndex() {
        for (let i = 0; i < win.cards.length; i++) {
            if (win.cards[i].id === Hypr.focusedId)
                return i;
        }
        return 0;
    }

    function step(delta) {
        let next = list.currentIndex + delta;
        list.currentIndex = Math.max(0, Math.min(win.cards.length - 1, next));
    }

    function choose(workspaceId) {
        Hypr.focusWorkspace(workspaceId);
        win.closeRequested();
    }

    visible: win.open
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // Leave the persistent sidebar uncovered so its minimap keeps working while the overview is open.
    margins.left: win.withPanel ? 0 : Theme.sidebarWindowWidth
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: win.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onOpenChanged: {
        if (win.open) {
            Hypr.refresh();
            list.currentIndex = win.activeIndex();
        }
    }

    // Switching workspace by any other means (Super + 1..9, the sidebar) ends the overview.
    Connections {
        target: Hypr

        function onFocusedIdChanged() {
            if (win.open)
                win.closeRequested();
        }
    }

    // Wheels send ticks (120 per notch); touchpads send many small deltas. Collect them and take
    // one workspace step per threshold, then pause briefly so one swipe does not fly through all.
    property real wheelSum: 0

    function wheelInput(angle, pixel) {
        if (wheelCooldown.running)
            return;
        const usesAngle = angle !== 0;
        win.wheelSum += usesAngle ? angle : pixel * 2;
        wheelReset.restart();
        if (Math.abs(win.wheelSum) >= 120) {
            win.step(win.wheelSum > 0 ? -1 : 1);
            win.wheelSum = 0;
            wheelCooldown.restart();
        }
    }

    Timer {
        id: wheelCooldown
        interval: 140
    }

    Timer {
        id: wheelReset
        interval: 250
        onTriggered: win.wheelSum = 0
    }

    Rectangle {
        id: stage

        readonly property real screenWidth: win.screen ? win.screen.width : 1920
        readonly property real screenHeight: win.screen ? win.screen.height : 1080
        readonly property real aspect: stage.screenWidth / stage.screenHeight
        readonly property real areaWidth: stage.width - panelHolder.width
        readonly property real cardHeight: Math.min(stage.height * 0.62, (stage.areaWidth * 0.8) / stage.aspect)
        readonly property real cardWidth: stage.cardHeight * stage.aspect
        readonly property real zoom: stage.cardWidth / stage.screenWidth

        anchors.fill: parent
        color: Theme.scrim
        focus: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                win.closeRequested();
            } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                win.choose(event.key - Qt.Key_0);
            } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Left) {
                win.step(-1);
            } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Right) {
                win.step(1);
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (win.cards.length > 0)
                    win.choose(win.cards[list.currentIndex].id);
            } else {
                return;
            }
            event.accepted = true;
        }

        MouseArea {
            anchors.fill: parent
            onClicked: win.closeRequested()
            onWheel: wheel => win.wheelInput(wheel.angleDelta.y, wheel.pixelDelta.y)
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => win.wheelInput(event.angleDelta.y, event.pixelDelta.y)
        }

        ListView {
            id: list

            anchors.left: panelHolder.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            clip: true
            // Wheel and keys drive the view; flicking would steal drags from the window tiles.
            interactive: false
            spacing: 28
            model: win.cards
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: (list.height - stage.cardHeight) / 2
            preferredHighlightEnd: (list.height + stage.cardHeight) / 2
            highlightMoveDuration: 200

            delegate: Item {
                id: slot

                required property var modelData
                required property int index

                width: list.width
                height: stage.cardHeight
                z: card.dragging ? 100 : 0
                opacity: slot.index === list.currentIndex ? 1 : 0.55

                Behavior on opacity {
                    NumberAnimation {
                        duration: 150
                    }
                }

                // Workspace number, in the margin so a window preview can never cover it.
                Text {
                    anchors.right: card.left
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: slot.modelData.isNew ? "+" : slot.modelData.id
                    color: slot.modelData.id === Hypr.focusedId ? Theme.accent : Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 34
                    font.bold: true
                }

                WorkspaceCard {
                    id: card

                    anchors.horizontalCenter: parent.horizontalCenter
                    width: stage.cardWidth
                    height: stage.cardHeight
                    row: slot.modelData
                    zoom: stage.zoom
                    live: win.open
                    onWorkspaceChosen: workspaceId => win.choose(workspaceId)
                    onWindowChosen: address => {
                        Hypr.focusWindow(address);
                        win.closeRequested();
                    }
                }
            }
        }

        // Widget column, only present while the overview is open and the sidebar is not running.
        Item {
            id: panelHolder

            visible: win.withPanel
            width: win.withPanel ? Theme.sidebarWindowWidth : 0
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom

            // Swallow clicks on the gaps so they do not close the overview.
            MouseArea {
                anchors.fill: parent
            }

            SidebarPanel {
                anchors.fill: parent
                parentWindow: win
                showMinimap: false
                showOverviewButton: false
            }
        }

        Text {
            anchors.horizontalCenter: list.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            text: "Esc close   1-9 jump   scroll browse   drag a window onto a workspace to move it   middle-click closes"
            color: Theme.muted
            font.family: Theme.font
            font.pixelSize: 11
        }
    }
}
