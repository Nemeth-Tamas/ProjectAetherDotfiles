pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "Logic.js" as Logic

// Current weather from wttr.in, refreshed every half hour (every five minutes after a failure).
// The place is found from the IP address unless ~/.config/aether/weather-location holds one
// (for example "Celldomolk"). Only that place name and your IP address reach wttr.in.
Singleton {
    id: root

    property bool valid: false
    property string temp: ""
    property string feels: ""
    property string humidity: ""
    property string wind: ""
    property string desc: ""
    property string city: ""
    property string high: ""
    property string low: ""
    property string icon: "\uf0c2"

    readonly property string script: 'f="${XDG_CONFIG_HOME:-$HOME/.config}/aether/weather-location"; '
        + 'loc=$(head -n 1 "$f" 2>/dev/null | tr -d "\\r" | sed "s/[^A-Za-z0-9 ,._-]//g; s/ /+/g"); '
        + 'curl -fsS --max-time 15 "https://wttr.in/${loc}?format=j1"'

    function apply(text) {
        const w = Logic.parseWeather(text);
        if (!w) {
            refresh.interval = 300000;
            return;
        }
        refresh.interval = 1800000;
        root.temp = w.temp;
        root.feels = w.feels;
        root.humidity = w.humidity;
        root.wind = w.wind;
        root.desc = w.desc;
        root.city = w.city;
        root.high = w.high;
        root.low = w.low;
        root.icon = Logic.weatherIcon(w.code);
        root.valid = true;
    }

    Process {
        id: fetcher

        command: ["sh", "-c", root.script]
        stdout: StdioCollector {
            onStreamFinished: root.apply(this.text)
        }
    }

    Timer {
        id: refresh

        interval: 1800000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!fetcher.running)
                fetcher.running = true;
        }
    }
}
