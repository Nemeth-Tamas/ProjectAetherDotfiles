pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "Logic.js" as Logic

// Workspace and window state for the sidebar and the overview, plus the dispatchers they use.
// Everything that talks to Hyprland goes through here so both Hyprland protocols (legacy and
// the Lua mode of 0.55+) are handled in one place.
Singleton {
    id: root

    readonly property int focusedId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1

    // Rows for the minimap and overview, rebuilt only when something structural changed.
    property var rows: []
    // Lowest unused workspace id (1..9) for the "new workspace" tile; 0 when all are in use.
    property int freeId: 1
    property string lastSignature: ""

    function rebuild() {
        let workspaces = [];
        let list = Hyprland.workspaces.values;
        for (let i = 0; i < list.length; i++)
            workspaces.push({ id: list[i].id, urgent: list[i].urgent });

        let windows = [];
        let tops = Hyprland.toplevels.values;
        for (let j = 0; j < tops.length; j++) {
            let t = tops[j];
            let ipc = t.lastIpcObject || {};
            let at = ipc.at || [0, 0];
            let size = ipc.size || [0, 0];
            windows.push({
                toplevel: t,
                address: t.address,
                wsId: t.workspace ? t.workspace.id : -1,
                appId: t.wayland && t.wayland.appId ? t.wayland.appId : (ipc["class"] || ""),
                x: at[0], y: at[1], w: size[0], h: size[1],
                monitor: t.monitor
            });
        }

        let built = Logic.buildRows(workspaces, windows, root.focusedId);
        let free = Logic.nextFreeId(built, 9);
        let sig = Logic.signature(built, free);
        if (sig === root.lastSignature)
            return;
        root.lastSignature = sig;
        root.freeId = free;
        root.rows = built;
    }

    // Many Hyprland actions send no event; ask for fresh data, then rebuild once it arrived.
    function refresh() {
        Hyprland.refreshWorkspaces();
        Hyprland.refreshToplevels();
        Hyprland.refreshMonitors();
        settle.restart();
    }

    function send(kind, args) {
        let request = Logic.dispatcher(kind, args, Hyprland.usingLua);
        if (request !== "")
            Hyprland.dispatch(request);
    }

    function focusWorkspace(id) { send("workspace", { id: id }); }
    function stepWorkspace(delta) { send("step", { delta: delta }); }
    function focusWindow(address) { send("focus", { address: address }); }
    function closeWindow(address) { send("close", { address: address }); refresh(); }
    function moveWindow(address, id) { send("move", { address: address, id: id }); refresh(); }

    Timer {
        id: debounce
        interval: 60
        onTriggered: root.rebuild()
    }

    Timer {
        id: settle
        interval: 150
        onTriggered: root.rebuild()
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            debounce.restart();
        }
    }

    Connections {
        target: Hyprland.workspaces

        function onValuesChanged() {
            debounce.restart();
        }
    }

    Connections {
        target: Hyprland.toplevels

        function onValuesChanged() {
            debounce.restart();
        }
    }

    Component.onCompleted: root.refresh()
}
