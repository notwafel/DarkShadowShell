import Quickshell
import Quickshell.Io
import QtQuick

// V8.10: the tiles of the control center, as you like them (the pencil at the top; ~/.config/rice/tiles.json): drag a tile and
// the others make room, pull its corner to make it wider or taller, take it away or add another. A tile shows as much as
// it has room for: an icon, a name, a line under it; a slider that is taller than wide stands up.
Item {
    id: g
    property var cc: null                      // the control center: colors, data, what a switch does
    property bool edit: false
    property int savedCols: 0
    readonly property int cols: savedCols || (cc && cc.attached && width >= 480 ? 6 : 4)
    readonly property real gap: 10
    readonly property real cw: (width - (cols - 1) * gap) / cols
    readonly property real ch: 70
    readonly property var stock: [["wifi", 2, 1], ["volume", 1, 2], ["bright", 1, 2], ["bluetooth", 2, 1], ["dnd", 1, 1], ["nightlight", 1, 1], ["awake", 1, 1], ["record", 1, 1],
                                  ["shot", 1, 1], ["profile", 2, 1], ["airplane", 1, 1], ["mode", 6, 1], ["media", 4, 2]]
    // [name, icon, default size, smallest size, largest size]
    readonly property var defs: ({
        wifi: ["Wi-Fi", "wifi", [2, 1], [1, 1], [4, 2]], bluetooth: ["Bluetooth", "bluetooth", [2, 1], [1, 1], [4, 2]],
        volume: ["Volume", "volume_up", [4, 1], [1, 1], [6, 2]], bright: ["Brightness", "brightness_6", [4, 1], [1, 1], [6, 2]], mic: ["Microphone", "mic", [2, 1], [1, 1], [6, 2]],
        dnd: ["Do Not Disturb", "do_not_disturb_on", [1, 1], [1, 1], [4, 2]], nightlight: ["Night light", "nightlight", [1, 1], [1, 1], [4, 2]], awake: ["Keep awake", "coffee", [1, 1], [1, 1], [4, 2]],
        mode: ["Modes", "tune", [2, 1], [1, 1], [6, 2]],
        tone: ["Light mode", "light_mode", [1, 1], [1, 1], [4, 2]],
        vpn: ["VPN", "vpn_key", [2, 1], [1, 1], [4, 2]],
        airplane: ["Airplane", "airplanemode_active", [1, 1], [1, 1], [4, 2]], record: ["Record", "radio_button_checked", [1, 1], [1, 1], [4, 2]], shot: ["Screenshot", "screenshot_region", [1, 1], [1, 1], [4, 2]],
        profile: ["Power mode", "balance", [2, 1], [1, 1], [4, 2]], battery: ["Battery", "battery_full", [2, 1], [1, 1], [4, 2]], terminal: ["Terminal", "terminal", [1, 1], [1, 1], [4, 2]],
        files: ["Files", "folder", [1, 1], [1, 1], [4, 2]], picker: ["Color picker", "colorize", [1, 1], [1, 1], [4, 2]], wallpaper: ["Wallpaper", "wallpaper", [1, 1], [1, 1], [4, 2]],
        lock: ["Lock", "lock", [1, 1], [1, 1], [4, 2]], weather: ["Weather", "partly_cloudy_day", [2, 1], [1, 1], [4, 2]], media: ["Music", "music_note", [4, 2], [2, 1], [6, 2]]
    })
    property var tiles: stock                  // [key, w, h] in order
    function clean(l) {
        const seen = {}, o = []
        for (const t of l || []) {
            if (!Array.isArray(t) || !defs[t[0]] || seen[t[0]]) continue
            seen[t[0]] = true
            const d = defs[t[0]]
            o.push([t[0], Math.max(d[3][0], Math.min(cols, d[4][0], Math.round(t[1]) || 1)), Math.max(d[3][1], Math.min(d[4][1], Math.round(t[2]) || 1))])
        }
        return o
    }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/rice/tiles.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: { if (g.held !== "") return; try { const j = JSON.parse(text()); g.savedCols = j.cols ? Math.max(3, Math.min(6, j.cols)) : 0; g.tiles = g.clean(j.tiles) } catch (e) { } }
    }
    function save() { file.setText(JSON.stringify({ cols: savedCols || cols, tiles: tiles }) + "\n") }
    function reset() { savedCols = 0; tiles = stock; save() }
    function setCols(n) { savedCols = Math.max(3, Math.min(6, n)); tiles = clean(tiles); save() }
    function add(k) { tiles = tiles.concat([[k].concat(clean([[k].concat(defs[k][2])])[0].slice(1))]); save() }
    function drop(k) { tiles = tiles.filter(function(t) { return t[0] !== k }); save() }
    readonly property var spare: Object.keys(defs).filter(function(k) { return !tiles.some(function(t) { return t[0] === k }) })

    // ---------- where every tile goes: the first place it fits, row by row ----------
    function here(k) { return k === "bright" ? cc.bright >= 0 : k === "profile" ? !!(cc.sv.have && cc.sv.have.powerprofilesctl === true) : k === "battery" ? cc.hasBatt : k === "media" ? Player.has : true }
    function pack(l) {
        const used = [], at = {}
        let rows = 0
        for (const t of l) {
            const w = Math.min(cols, t[1]), h = t[2]
            for (let y = 0, done = false; !done && y < 60; y++) for (let x = 0; x <= cols - w && !done; x++) {
                let ok = true
                for (let j = y; j < y + h && ok; j++) for (let i = x; i < x + w; i++) if (used[j * 16 + i]) { ok = false; break }
                if (!ok) continue
                for (let j = y; j < y + h; j++) for (let i = x; i < x + w; i++) used[j * 16 + i] = true
                at[t[0]] = { x: x, y: y, w: w, h: h, n: Object.keys(at).length }; rows = Math.max(rows, y + h); done = true
            }
        }
        return { at: at, rows: rows }
    }
    readonly property var shown: edit ? tiles : tiles.filter(function(t) { return here(t[0]) })
    readonly property var plan: pack(shown)
    implicitHeight: Math.max(1, plan.rows) * (ch + gap) - gap + (edit ? 26 : 0)
    Behavior on implicitHeight { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }

    // ---------- moving one ----------
    property string held: ""
    function moveTo(k, px, py) {
        // the place in the order that puts it closest to the pointer
        const me = tiles.find(function(t) { return t[0] === k }), rest = tiles.filter(function(t) { return t[0] !== k })
        let best = -1, bd = 1e9
        for (let i = 0; i <= rest.length; i++) {
            const l = rest.slice(); l.splice(i, 0, me)
            const a = pack(l).at[k], d = Math.hypot((a.x + a.w / 2) * (cw + gap) - px, (a.y + a.h / 2) * (ch + gap) - py)
            if (d < bd - 0.5) { bd = d; best = i }
        }
        const l = rest.slice(); l.splice(best, 0, me)
        if (l.some(function(t, i) { return t[0] !== tiles[i][0] })) tiles = l
    }
    function size(k, w, h) {
        const d = defs[k]
        w = Math.max(d[3][0], Math.min(cols, d[4][0], w)); h = Math.max(d[3][1], Math.min(d[4][1], h))
        const t = tiles.find(function(t) { return t[0] === k })
        if (t[1] === w && t[2] === h) return
        tiles = tiles.map(function(t) { return t[0] === k ? [k, w, h] : t })
    }

    // the empty cells, while you edit
    Repeater {
        model: g.edit ? (Math.max(1, g.plan.rows)) * g.cols : 0
        Rectangle { required property int index; x: (index % g.cols) * (g.cw + g.gap); y: Math.floor(index / g.cols) * (g.ch + g.gap); width: g.cw; height: g.ch; radius: Look.sq ? 0 : 22
            color: "transparent"; border.width: 1; border.color: g.cc.fg; opacity: 0.09 }
    }
    Repeater {
        model: ScriptModel { values: g.shown.map(function(t) { return t[0] }) }
        delegate: Item {
            id: tl
            required property string modelData
            readonly property string k: modelData
            property var p: ({ x: 0, y: 0, w: 1, h: 1, n: 0 })
            readonly property var pp: g.plan.at[k]
            onPpChanged: if (pp) p = pp
            Component.onCompleted: { if (pp) p = pp; born = true }
            property bool born: false
            readonly property bool drag: g.held === k
            readonly property real tx: p.x * (g.cw + g.gap)
            readonly property real ty: p.y * (g.ch + g.gap)
            property real dx: 0
            property real dy: 0
            x: drag && !grip.pressed ? dx : tx; y: drag && !grip.pressed ? dy : ty
            width: p.w * (g.cw + g.gap) - g.gap; height: p.h * (g.ch + g.gap) - g.gap
            z: drag ? 5 : 1
            Behavior on x { enabled: tl.born && g.cc.t > 0.95 && !(tl.drag && !grip.pressed); NumberAnimation { duration: Look.ms(340); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
            Behavior on y { enabled: tl.born && g.cc.t > 0.95 && !(tl.drag && !grip.pressed); NumberAnimation { duration: Look.ms(340); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
            Behavior on width { enabled: tl.born && g.cc.t > 0.95; NumberAnimation { duration: Look.ms(340); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
            Behavior on height { enabled: tl.born && g.cc.t > 0.95; NumberAnimation { duration: Look.ms(340); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
            readonly property real in_: g.cc.stg(1 + Math.min(9, p.y * 1.6 + p.x * 0.7))
            opacity: in_ * (g.edit && !g.here(k) ? 0.45 : 1)
            scale: (0.82 + 0.18 * in_) * (drag ? 1.05 : 1)
            Behavior on scale { enabled: g.edit; NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
            CcTile {
                anchors.fill: parent
                cc: g.cc; k: tl.k; w: tl.p.w; h: tl.p.h; def: g.defs[tl.k]; live: !g.edit
            }
            // ---------- the frame while you edit: drag it anywhere, its corner makes it bigger ----------
            Item {
                anchors.fill: parent; visible: g.edit
                Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : 24; color: "transparent"; border.width: tl.drag ? 2.5 : 1.5; border.color: g.cc.primary; opacity: tl.drag || mv.containsMouse ? 1 : 0.45; Behavior on opacity { NumberAnimation { duration: 140 } } }
                MouseArea {
                    id: mv
                    anchors.fill: parent; hoverEnabled: true; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor; preventStealing: true
                    property real ox: 0
                    property real oy: 0
                    onPressed: function(m) { ox = m.x; oy = m.y; tl.dx = tl.x; tl.dy = tl.y; g.held = tl.k }
                    onPositionChanged: function(m) {
                        if (!pressed) return
                        const q = mapToItem(g, m.x, m.y)
                        tl.dx = q.x - ox; tl.dy = q.y - oy
                        g.moveTo(tl.k, tl.dx + tl.width / 2, tl.dy + tl.height / 2)
                    }
                    onReleased: { g.held = ""; g.save() }
                    onCanceled: g.held = ""
                }
                Rectangle {
                    x: -6; y: -6; width: 24; height: 24; radius: Look.sq ? 0 : 12; color: xm.containsMouse ? Look.bad : g.cc.cardHi
                    border.width: 2; border.color: Qt.rgba(g.cc.surface.r, g.cc.surface.g, g.cc.surface.b, 1)
                    MIcon { anchors.centerIn: parent; size: 13; name: "close"; glyph: ""; color: xm.containsMouse ? "#3b0a0a" : g.cc.fg }
                    MouseArea { id: xm; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("remove"); g.drop(tl.k) } }
                }
                Rectangle {
                    anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: -5; width: 22; height: 22; radius: Look.sq ? 0 : 11; color: g.cc.primary
                    border.width: 2; border.color: Qt.rgba(g.cc.surface.r, g.cc.surface.g, g.cc.surface.b, 1)
                    scale: grip.pressed ? 1.25 : 1; Behavior on scale { NumberAnimation { duration: 140 } }
                    MIcon { anchors.centerIn: parent; size: 12; rotation: 90; name: "open_in_full"; glyph: ""; color: g.cc.inkPrimary }
                    MouseArea { id: grip; anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.SizeFDiagCursor; preventStealing: true
                        onPressed: g.held = tl.k
                        onPositionChanged: function(m) { const q = mapToItem(g, m.x, m.y); g.size(tl.k, Math.round((q.x - tl.tx + g.gap) / (g.cw + g.gap)), Math.round((q.y - tl.ty + g.gap) / (g.ch + g.gap))) }
                        onReleased: { g.held = ""; g.save() } }
                }
            }
        }
    }
}
