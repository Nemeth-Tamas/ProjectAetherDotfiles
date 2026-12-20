// Plain-Node tests for the pure logic behind the Quickshell sidebar and overview.
'use strict';
const assert = require('assert');
const fs = require('fs');
const path = require('path');

const file = path.join(__dirname, '..', 'config/quickshell/aether/Logic.js');
const source = fs.readFileSync(file, 'utf8').replace(/^\.pragma library\s*$/m, '');
const L = new Function(source + '\nreturn { buildRows, nextFreeId, cells, signature, tileRect, normalizeAddress, normalizeId, dispatcher, weatherIcon, parseWeather };')();

let passed = 0;
function test(name, fn) {
    fn();
    console.log('PASS shell-logic ' + name);
    passed++;
}
const win = (wsId, address, x = 0, y = 0, w = 100, h = 100) => ({ wsId, address, x, y, w, h });
const ids = (rows) => rows.map((r) => r.id);

test('rows keep workspaces with windows plus the focused one, sorted', () => {
    const rows = L.buildRows([{ id: 5 }, { id: 1 }, { id: 2 }], [win(5, '0xa'), win(1, '0xb'), win(1, '0xc')], 2);
    assert.deepStrictEqual(ids(rows), [1, 2, 5]);
    assert.strictEqual(rows[0].windows.length, 2);
    assert.strictEqual(rows[1].windows.length, 0);
});
test('empty unfocused workspaces are dropped, urgent ones are kept', () => {
    const rows = L.buildRows([{ id: 1 }, { id: 2 }, { id: 3, urgent: true }], [win(1, '0xa')], 1);
    assert.deepStrictEqual(ids(rows), [1, 3]);
});
test('special workspaces never become rows', () => {
    const rows = L.buildRows([{ id: -98 }, { id: 1 }], [win(-98, '0xa'), win(1, '0xb')], 1);
    assert.deepStrictEqual(ids(rows), [1]);
});
test('windows on workspaces missing from the list still get a row', () => {
    assert.deepStrictEqual(ids(L.buildRows([], [win(7, '0xa')], 0)), [7]);
});
test('next free id is the lowest unused, 0 when full', () => {
    assert.strictEqual(L.nextFreeId([{ id: 1 }, { id: 2 }, { id: 4 }], 9), 3);
    assert.strictEqual(L.nextFreeId([], 9), 1);
    const all = Array.from({ length: 9 }, (_, i) => ({ id: i + 1 }));
    assert.strictEqual(L.nextFreeId(all, 9), 0);
});
test('cells pad with empty dots and show an overflow counter', () => {
    const none = L.cells({ windows: [] }, 3);
    assert.deepStrictEqual(none.map((c) => c.kind), ['empty', 'empty', 'empty']);
    const two = L.cells({ windows: [win(1, '0xa'), win(1, '0xb')] }, 3);
    assert.deepStrictEqual(two.map((c) => c.kind), ['window', 'window', 'empty']);
    const many = L.cells({ windows: [1, 2, 3, 4, 5].map((n) => win(1, '0x' + n)) }, 3);
    assert.deepStrictEqual(many.map((c) => c.kind), ['window', 'window', 'more']);
    assert.strictEqual(many[2].more, 3);
});
test('signature changes with structure and is stable otherwise', () => {
    const a = L.buildRows([{ id: 1 }], [win(1, '0xa')], 1);
    const b = L.buildRows([{ id: 1 }], [win(1, '0xa')], 1);
    const c = L.buildRows([{ id: 1 }], [win(1, '0xa', 5)], 1);
    assert.strictEqual(L.signature(a, 2), L.signature(b, 2));
    assert.notStrictEqual(L.signature(a, 2), L.signature(c, 2));
    assert.notStrictEqual(L.signature(a, 2), L.signature(a, 3));
});
test('tile rectangles are monitor relative, scaled, and never degenerate', () => {
    const r = L.tileRect(win(1, '0xa', 1920, 100, 960, 540), { x: 1920, y: 0 }, 0.25);
    assert.deepStrictEqual(r, { x: 0, y: 25, w: 240, h: 135 });
    const tiny = L.tileRect(win(1, '0xa', 0, 0, 1, 1), null, 0.1);
    assert.ok(tiny.w >= 4 && tiny.h >= 4);
});
test('addresses and ids are validated before reaching a dispatcher', () => {
    assert.strictEqual(L.normalizeAddress('5581a2'), '0x5581a2');
    assert.strictEqual(L.normalizeAddress('0xABC'), '0xABC');
    for (const bad of ['', null, undefined, '0x', 'zz', '0x1" }) os.execute("x', '1;2'])
        assert.strictEqual(L.normalizeAddress(bad), '', String(bad));
    assert.strictEqual(L.normalizeId('3'), 3);
    for (const bad of [0, -1, 1000, 'x', null, '2"})'])
        assert.strictEqual(L.normalizeId(bad), bad === '2"})' ? 2 : 0, String(bad));
});
test('lua dispatchers', () => {
    assert.strictEqual(L.dispatcher('workspace', { id: 3 }, true), 'hl.dsp.focus({ workspace = "3" })');
    assert.strictEqual(L.dispatcher('step', { delta: 1 }, true), 'hl.dsp.focus({ workspace = "e+1" })');
    assert.strictEqual(L.dispatcher('step', { delta: -1 }, true), 'hl.dsp.focus({ workspace = "e-1" })');
    assert.strictEqual(L.dispatcher('focus', { address: '0xab' }, true), 'hl.dsp.focus({ window = "address:0xab" })');
    assert.strictEqual(L.dispatcher('move', { id: 4, address: 'ab' }, true),
        'hl.dsp.window.move({ workspace = "4", follow = false, window = "address:0xab" })');
    assert.strictEqual(L.dispatcher('close', { address: '0xab' }, true), 'hl.dsp.window.close({ window = "address:0xab" })');
});
test('legacy dispatchers', () => {
    assert.strictEqual(L.dispatcher('workspace', { id: 3 }, false), 'workspace 3');
    assert.strictEqual(L.dispatcher('step', { delta: 1 }, false), 'workspace e+1');
    assert.strictEqual(L.dispatcher('focus', { address: '0xab' }, false), 'focuswindow address:0xab');
    assert.strictEqual(L.dispatcher('move', { id: 4, address: '0xab' }, false), 'movetoworkspacesilent 4,address:0xab');
    assert.strictEqual(L.dispatcher('close', { address: '0xab' }, false), 'closewindow address:0xab');
});
test('invalid input produces no dispatcher at all', () => {
    for (const lua of [true, false]) {
        assert.strictEqual(L.dispatcher('workspace', { id: 0 }, lua), '');
        assert.strictEqual(L.dispatcher('focus', { address: 'nope' }, lua), '');
        assert.strictEqual(L.dispatcher('move', { id: 2, address: '' }, lua), '');
        assert.strictEqual(L.dispatcher('move', { id: 0, address: '0xab' }, lua), '');
        assert.strictEqual(L.dispatcher('close', { address: '"' }, lua), '');
        assert.strictEqual(L.dispatcher('unknown', {}, lua), '');
    }
});
test('weather icons by wttr code', () => {
    assert.strictEqual(L.weatherIcon('113'), '\uf185');
    assert.strictEqual(L.weatherIcon(296), '\uf0e9');
    assert.strictEqual(L.weatherIcon('338'), '\uf2dc');
    assert.strictEqual(L.weatherIcon('389'), '\uf0e7');
    assert.strictEqual(L.weatherIcon('122'), '\uf0c2');
    assert.strictEqual(L.weatherIcon('garbage'), '\uf0c2');
});
test('weather parsing accepts wttr j1 output and rejects junk', () => {
    const json = JSON.stringify({
        current_condition: [{ temp_C: '7', FeelsLikeC: '4', humidity: '81', windspeedKmph: '12', weatherCode: '116', weatherDesc: [{ value: 'Partly cloudy' }] }],
        nearest_area: [{ areaName: [{ value: 'Celldomolk' }] }],
        weather: [{ maxtempC: '9', mintempC: '2' }]
    });
    assert.deepStrictEqual(L.parseWeather(json), { temp: '7', feels: '4', humidity: '81', wind: '12', code: '116', desc: 'Partly cloudy', city: 'Celldomolk', high: '9', low: '2' });
    for (const bad of ['', 'not json', '{}', '{"current_condition":[]}', 'Unknown location'])
        assert.strictEqual(L.parseWeather(bad), null, bad);
    const sparse = L.parseWeather('{"current_condition":[{"temp_C":"1"}]}');
    assert.strictEqual(sparse.temp, '1');
    assert.strictEqual(sparse.city, '');
});
console.log('=== ' + passed + ' SHELL LOGIC TESTS PASSED ===');
