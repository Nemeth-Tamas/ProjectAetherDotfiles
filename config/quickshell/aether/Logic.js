.pragma library

// Pure helpers for the Aether Quickshell sidebar and overview.
// No Quickshell types in here so the logic can be tested with plain Node (tests/test-shell-logic.js).

var MAX_WORKSPACE = 9;

// workspaces: [{ id, urgent }]  windows: [{ wsId, address, ... }]  focusedId: int
// Returns the rows shown in the sidebar minimap and the overview: every workspace that has
// windows, the focused one, and any with an urgent window. Special (scratchpad) workspaces
// have a non-positive id and are skipped.
function buildRows(workspaces, windows, focusedId) {
    var byId = {};
    var i;
    for (i = 0; i < workspaces.length; i++) {
        var ws = workspaces[i];
        if (!(ws.id > 0))
            continue;
        byId[ws.id] = { id: ws.id, urgent: !!ws.urgent, windows: [] };
    }
    for (i = 0; i < windows.length; i++) {
        var win = windows[i];
        if (!(win.wsId > 0))
            continue;
        if (!byId[win.wsId])
            byId[win.wsId] = { id: win.wsId, urgent: false, windows: [] };
        byId[win.wsId].windows.push(win);
    }
    if (focusedId > 0 && !byId[focusedId])
        byId[focusedId] = { id: focusedId, urgent: false, windows: [] };

    var rows = [];
    for (var key in byId) {
        var row = byId[key];
        if (row.windows.length > 0 || row.id === focusedId || row.urgent)
            rows.push(row);
    }
    rows.sort(function (a, b) { return a.id - b.id; });
    return rows;
}

// Lowest workspace id (1..max) that has no row yet; 0 when every id is taken.
function nextFreeId(rows, max) {
    var limit = max || MAX_WORKSPACE;
    var used = {};
    for (var i = 0; i < rows.length; i++)
        used[rows[i].id] = true;
    for (var id = 1; id <= limit; id++) {
        if (!used[id])
            return id;
    }
    return 0;
}

// Minimap cells for one row: up to `count` entries. Windows first, then empty dots.
// When windows do not fit, the last cell becomes an overflow counter.
function cells(row, count) {
    var out = [];
    var wins = row.windows;
    var overflow = wins.length > count;
    var shown = overflow ? count - 1 : wins.length;
    var i;
    for (i = 0; i < shown; i++)
        out.push({ kind: "window", window: wins[i] });
    if (overflow)
        out.push({ kind: "more", more: wins.length - shown });
    while (out.length < count)
        out.push({ kind: "empty" });
    return out;
}

// Stable text signature of the structural parts of the rows. Used to avoid rebuilding the
// models (and dropping live previews) on events that did not change anything visible.
function signature(rows, freeId) {
    var parts = [];
    for (var i = 0; i < rows.length; i++) {
        var r = rows[i];
        var w = [];
        for (var j = 0; j < r.windows.length; j++) {
            var x = r.windows[j];
            w.push([x.address, x.x, x.y, x.w, x.h].join(","));
        }
        parts.push(r.id + (r.urgent ? "!" : "") + "[" + w.join(";") + "]");
    }
    return parts.join("|") + "#" + freeId;
}

// Scale a window rectangle (global layout coordinates) into a workspace card.
// mon: { x, y }  scale: card pixels per screen pixel. Always returns a positive-size rect.
function tileRect(win, mon, scale) {
    var mx = mon && mon.x ? mon.x : 0;
    var my = mon && mon.y ? mon.y : 0;
    return {
        x: (win.x - mx) * scale,
        y: (win.y - my) * scale,
        w: Math.max(4, win.w * scale),
        h: Math.max(4, win.h * scale)
    };
}

// Hyprland addresses reach the dispatchers inside a Lua string, so accept hex only.
function normalizeAddress(address) {
    var a = String(address || "");
    if (!/^(0x)?[0-9a-fA-F]+$/.test(a))
        return "";
    return a.indexOf("0x") === 0 ? a : "0x" + a;
}

// Workspace ids are interpolated into dispatcher strings; accept plain positive integers only.
function normalizeId(id) {
    var n = parseInt(id, 10);
    return (isFinite(n) && n > 0 && n < 1000) ? n : 0;
}

// Dispatcher strings for both Hyprland protocols. Lua mode is Hyprland 0.55+.
function dispatcher(kind, args, lua) {
    var id, addr;
    switch (kind) {
    case "workspace":
        id = normalizeId(args.id);
        if (!id) return "";
        return lua ? 'hl.dsp.focus({ workspace = "' + id + '" })' : "workspace " + id;
    case "step":
        var sel = args.delta > 0 ? "e+1" : "e-1";
        return lua ? 'hl.dsp.focus({ workspace = "' + sel + '" })' : "workspace " + sel;
    case "focus":
        addr = normalizeAddress(args.address);
        if (!addr) return "";
        return lua ? 'hl.dsp.focus({ window = "address:' + addr + '" })' : "focuswindow address:" + addr;
    case "move":
        id = normalizeId(args.id);
        addr = normalizeAddress(args.address);
        if (!id || !addr) return "";
        return lua
            ? 'hl.dsp.window.move({ workspace = "' + id + '", follow = false, window = "address:' + addr + '" })'
            : "movetoworkspacesilent " + id + ",address:" + addr;
    case "close":
        addr = normalizeAddress(args.address);
        if (!addr) return "";
        return lua ? 'hl.dsp.window.close({ window = "address:' + addr + '" })' : "closewindow address:" + addr;
    }
    return "";
}

// Glyphs from the Nerd Font Font Awesome range, picked from wttr.in (World Weather Online) codes.
function weatherIcon(code) {
    var c = parseInt(code, 10);
    if (c === 113)
        return "\uf185";                                   // clear: sun
    if (c === 200 || (c >= 386 && c <= 395))
        return "\uf0e7";                                   // thunder: bolt
    if (c === 179 || c === 182 || c === 185 || c === 227 || c === 230 || c === 281 || c === 284
            || (c >= 311 && c <= 338) || c === 350 || (c >= 362 && c <= 377))
        return "\uf2dc";                                   // snow, sleet, ice: snowflake
    if (c === 176 || c === 263 || c === 266 || (c >= 293 && c <= 308) || (c >= 353 && c <= 359))
        return "\uf0e9";                                   // rain, drizzle, showers: umbrella
    return "\uf0c2";                                       // clouds, fog and anything unknown: cloud
}

// Parses wttr.in "?format=j1" output. Returns null when the text is not usable.
function parseWeather(text) {
    var data;
    try {
        data = JSON.parse(text);
    } catch (e) {
        return null;
    }
    var cur = data && data.current_condition && data.current_condition[0];
    if (!cur || cur.temp_C === undefined)
        return null;
    var area = data.nearest_area && data.nearest_area[0];
    var day = data.weather && data.weather[0];
    return {
        temp: String(cur.temp_C),
        feels: String(cur.FeelsLikeC),
        humidity: String(cur.humidity),
        wind: String(cur.windspeedKmph),
        code: String(cur.weatherCode),
        desc: cur.weatherDesc && cur.weatherDesc[0] ? String(cur.weatherDesc[0].value) : "",
        city: area && area.areaName && area.areaName[0] ? String(area.areaName[0].value) : "",
        high: day ? String(day.maxtempC) : "",
        low: day ? String(day.mintempC) : ""
    };
}
