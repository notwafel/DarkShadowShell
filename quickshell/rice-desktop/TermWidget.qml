import Quickshell
import Quickshell.Io
import QtQuick

// A terminal on the desktop (V9.8.1): btop, fastfetch, cava, any command, or your shell when there is none. rice-termw runs it and says
// what is on it; here it is only drawn: the text as text, lines, blocks and dots by hand, so they meet without gaps in every font.
// A click gives it the keyboard, a click anywhere else takes it back. It stands still while no one can see it.
// V10: a real one: in the colors of your terminal (kitty), with a title bar, text you mark with the mouse (let go: it is copied) and a
// bar at the side that shows how far back you are.
Item {
    id: tw
    property var win: null                 // its window (WidgetWindow.qml): the keyboard
    property real bg: 1
    property bool running: true
    property string cmd: ""                // "" = your shell
    property int px: 13                    // how big the letters are
    property bool editing: false
    readonly property bool typing: ear.activeFocus && !editing
    property string frame: "window"        // window (a title bar), tab (kitty's tab), plain, retro (an old screen)
    property string theme: "kitty"         // whose colors: your terminal's, or the shell's
    property string title: ""
    readonly property bool retro: frame === "retro"
    readonly property real headH: frame === "window" ? 38 : frame === "tab" ? 32 : 0

    // programs pick their colors for a dark terminal; yours may be a light one, then it is light here too
    WPal { id: wpal; dark: true; wall: 0.1; k: tw.bg * Look.widgetAlpha }
    NPal { id: np; theme: "shell"; alpha: 1; dark: true }
    function hex(c) { const h = function(v) { const s = Math.round(v * 255).toString(16); return s.length < 2 ? "0" + s : s }; return "#" + h(c.r) + h(c.g) + h(c.b) }
    property var kit: ({})
    FileView { path: tw.theme === "kitty" ? Quickshell.env("HOME") + "/.config/kitty/current-theme.conf" : ""; watchChanges: true; printErrors: false; onFileChanged: reload()
        onLoaded: { const k = {}; for (const l of text().split("\n")) { const m = /^\s*(\w+)\s+(#[0-9a-fA-F]{6})/.exec(l); if (m) k[m[1]] = m[2] } tw.kit = k } onLoadFailed: tw.kit = ({}) }
    readonly property bool own: theme === "kitty" && kit.background !== undefined && kit.foreground !== undefined
    readonly property var colors: {
        if (retro) return ["#0a1a0e", "#3fbf63", "#5dff8f", "#a8ffbf", "#4be07a", "#74ffa0", "#8affb0", "#9dffb8", "#2f8a4a", "#63e88c", "#8affae", "#c8ffd6", "#74ffa0", "#9dffb8", "#b4ffc9", "#e4ffea", "#6dff98", "#06110a"]
        const h = np.hue, s = np.sat, me = hex(np.primary), hi = hex(Qt.hsla(h, s, 0.88, 1))
        const l = ["#33363b", "#ffb4ab", "#a8d8a0", "#f0cf7a", me, "#d9b8ff", "#8fdcdc", "#dfe1e4", "#7b7f86", "#ffd0ca", "#c4eebc", "#ffe6a6", hi, "#ecd9ff", "#b6f2f2", "#ffffff",
                "#e6e7ea", hex(Qt.hsla(h, np.mono ? 0 : 0.14, 0.12, 1))]
        if (own) { for (let i = 0; i < 16; i++) if (kit["color" + i]) l[i] = kit["color" + i]; l[16] = kit.foreground; l[17] = kit.background }
        return l
    }
    readonly property color ink: colors[16]
    readonly property color paper: colors[17]
    readonly property color mark: retro ? "#6dff98" : own && kit.cursor ? kit.cursor : np.primary
    readonly property bool bright: paper.hslLightness > 0.5
    // what its card needs to know
    QtObject { id: pal; readonly property real k: wpal.k; readonly property bool light: tw.bright; readonly property real radius: tw.retro ? 30 : Math.min(22, wpal.radius); readonly property bool shine: false; readonly property int edgeWidth: 1
        readonly property color edge: Qt.alpha(tw.ink, 0.14 * k); readonly property color cardColor: Qt.alpha(tw.paper, tw.retro ? 1 : Math.min(1, (Look.flat ? 1 : tw.own ? 0.84 : 0.78) * k)) }
    onColorsChanged: say({ pal: colors })

    Card { anchors.fill: parent; pal: pal; k: pal.k }
    // the title bar: what runs in it, and three buttons (start it again, smaller and bigger letters)
    Item { id: head; visible: tw.headH > 0; width: parent.width; height: tw.headH; z: 1
        Rectangle { visible: tw.frame === "window"; anchors.fill: parent; topLeftRadius: Look.sq ? 0 : Look.rk * pal.radius; topRightRadius: topLeftRadius; color: Qt.alpha(tw.ink, tw.typing ? 0.09 : 0.055); Behavior on color { ColorAnimation { duration: 200 } } }
        Rectangle { visible: tw.frame === "window"; y: parent.height - 1; width: parent.width; height: 1; color: Qt.alpha(tw.ink, 0.1) }
        readonly property string name: tw.cmd !== "" ? (tw.title !== "" ? tw.title : tw.cmd) : tw.title !== "" ? tw.title : (Quickshell.env("SHELL") || "sh").split("/").pop()
        Row { visible: tw.frame === "window"; x: 15; anchors.verticalCenter: parent.verticalCenter; spacing: 8
            Repeater { model: [[1, "replay"], [3, "remove"], [2, "add"]]
                Rectangle { id: dt; required property var modelData; required property int index; width: 14; height: 14; radius: Look.sq ? 0 : Look.rk * 7; color: tw.typing || hm.hovered ? ["#ff5f57", "#febc2e", "#28c840"][index] : Qt.alpha(["#ff5f57", "#febc2e", "#28c840"][index], 0.72); Behavior on color { ColorAnimation { duration: 180 } }
                    MIcon { anchors.centerIn: parent; visible: hm.hovered; name: dt.modelData[1]; size: 11; color: "#99000000" }
                    MouseArea { id: dm; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: !tw.editing
                        onClicked: { Sfx.play("click"); if (dt.index === 0) { tw.quick = 0; tw.again() } else tw.sized(Math.max(8, Math.min(28, tw.px + (dt.index === 1 ? -1 : 1)))) } } } } }
        HoverHandler { id: hm; enabled: !tw.editing }
        Text { visible: tw.frame === "window"; anchors.centerIn: parent; width: parent.width - 200; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle; text: head.name; color: Qt.alpha(tw.ink, tw.typing ? 0.95 : 0.66); font.family: Fonts.mono; font.pixelSize: 13; font.weight: Font.DemiBold }
        Text { visible: tw.frame === "window" && parent.width > 420; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: tw.cols + "×" + tw.rows; color: Qt.alpha(tw.ink, 0.4); font.family: Fonts.mono; font.pixelSize: 11 }
        // a tab, the way kitty draws it
        Row { visible: tw.frame === "tab"; x: 12; y: 6; height: 24
            Rectangle { id: tb; width: tt.implicitWidth + 24; height: 24; topLeftRadius: Look.sq ? 0 : Look.rk * 7; bottomLeftRadius: topLeftRadius; color: tw.typing ? tw.mark : Qt.alpha(tw.ink, 0.28); Text { id: tt; anchors.centerIn: parent; text: "1: " + (head.name.length > 34 ? head.name.slice(0, 33) + "…" : head.name); color: tw.typing ? tw.paper : tw.ink; font.family: Fonts.mono; font.pixelSize: 13; font.weight: Font.Bold } }
            Canvas { width: 13; height: 24; property color c: tb.color; onCChanged: requestPaint(); onPaint: { const x = getContext("2d"); x.reset(); x.fillStyle = Qt.rgba(c.r, c.g, c.b, c.a); x.beginPath(); x.moveTo(0, 0); x.lineTo(12, 12); x.lineTo(0, 24); x.closePath(); x.fill() } } } }
    // an old screen: lines, and the light falls off towards the rim
    Loader { active: tw.retro; anchors.fill: parent; z: 2; sourceComponent: Item {
        Image { anchors.fill: parent; anchors.margins: 3; fillMode: Image.Tile; smooth: false; source: Qt.resolvedUrl("skins/scan.png"); opacity: 0.55 }
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * pal.radius; color: "transparent"; border.width: 7; border.color: "#1c211d" }
        Rectangle { anchors.fill: parent; anchors.margins: 7; radius: Look.sq ? 0 : Look.rk * (pal.radius - 6); color: "transparent"; border.width: 2; border.color: Qt.rgba(0.43, 1, 0.6, 0.16) }
        Rectangle { anchors.fill: parent; anchors.margins: 7; radius: Look.sq ? 0 : Look.rk * (pal.radius - 6); gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.07) } GradientStop { position: 0.3; color: Qt.rgba(1, 1, 1, 0.01) } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.22) } } } } }
    Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * pal.radius; color: "transparent"; border.width: 2; border.color: tw.mark; opacity: tw.typing && !tw.retro ? 0.9 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } } }
    function sized(n) { if (win && win.wid) Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/desktop-set", "wset", win.wid, "px", String(n)]) }

    // ---------- the grid ----------
    readonly property real pad: retro ? 24 : Look.sq ? 10 : 14
    TextMetrics { id: tm; font.family: Fonts.mono; font.pixelSize: tw.px; text: "MMMMMMMMMMMMMMMMMMMM" }
    FontMetrics { id: fm; font.family: Fonts.mono; font.pixelSize: tw.px }
    readonly property real cw: Math.max(3, tm.advanceWidth / 20)
    readonly property real chh: Math.max(5, Math.round(fm.height))
    readonly property int cols: Math.max(4, Math.floor((width - 2 * pad) / cw))
    readonly property int rows: Math.max(2, Math.floor((height - headH - 2 * pad + (headH > 0 ? 4 : 0)) / chh))
    onColsChanged: sizeT.restart()
    onRowsChanged: sizeT.restart()
    Timer { id: sizeT; interval: 200; onTriggered: { if (tw.over && tw.cmd !== "") tw.again(); else tw.say({ sz: [tw.cols, tw.rows] }) } }

    // ---------- the program ----------
    property bool over: false              // it has ended (what it wrote stays)
    property int code: 0
    property var cur: [0, 0, 0, 0]         // the cursor: column, row, shown; and whether the program wants the mouse
    property bool up: false
    property bool hold: true               // a moment without a program (the first size, a new start)
    Timer { id: startT; interval: 120; running: true; onTriggered: tw.hold = false }
    function again() { hold = true; startT.restart() }
    onCmdChanged: { quick = 0; again() }
    // the shell ended ("exit"): a new one. One that cannot even start is not tried for ever
    property int quick: 0
    property double since: 0
    function next() { if (hold) return; quick = Date.now() - since < 1500 ? quick + 1 : 0; if (quick < 4) again() }
    function say(o) { if (p.running && up) p.write(JSON.stringify(o) + "\n") }
    Process {
        id: p
        command: [Quickshell.env("HOME") + "/.local/bin/rice-termw", "run", String(tw.cols), String(tw.rows)].concat(tw.cmd !== "" ? [tw.cmd] : [])
        running: !tw.hold && tw.ever
        stdinEnabled: true
        onRunningChanged: if (!running) tw.up = false
        onStarted: { tw.since = Date.now(); tw.over = false; tw.up = true; for (let i = 0; i < rp.count; i++) rp.itemAt(i).d = {}
            tw.say({ pal: tw.colors }); tw.say({ sz: [tw.cols, tw.rows] }); if (!tw.running) tw.say({ sleep: 1 }) }
        stdout: SplitParser { onRead: function(l) {
            let j; try { j = JSON.parse(l) } catch (e) { return }
            if (j.x !== undefined) { tw.code = j.x; tw.over = true; if (tw.cmd === "") tw.next(); return }
            tw.cur = j.c
            if (j.t !== undefined) tw.title = j.t
            if (tw.sel !== null && !sm.drags && Object.keys(j.r).length) tw.sel = null
            for (const y in j.r) { const it = rp.itemAt(Number(y)); if (it) it.d = j.r[y] }
        } }
        onExited: if (!tw.hold && tw.cmd === "") tw.next()
    }
    property bool ever: false              // the first time it is seen
    onRunningChanged: { if (running) ever = true; say({ sleep: running ? 0 : 1 }) }
    Component.onCompleted: if (running) ever = true
    // one that writes and ends (fastfetch) writes again now and then
    Timer { interval: 600000; repeat: true; running: tw.over && tw.running && tw.cmd !== "" && tw.code === 0; onTriggered: tw.again() }

    Item {
        id: grid
        x: Math.round((tw.width - width) / 2); y: Math.round(tw.headH + (tw.height - tw.headH - height) / 2)
        width: tw.cols * tw.cw; height: tw.rows * tw.chh
        Repeater {
            id: rp
            model: tw.rows
            Item {
                id: ln
                required property int index
                property var d: ({})
                y: index * tw.chh; width: grid.width; height: tw.chh
                readonly property bool hand: d.b !== undefined || d.l !== undefined
                onDChanged: if (cv.item) cv.item.requestPaint()
                Loader { id: cv; anchors.fill: parent; property bool was: false; active: was; sourceComponent: cvC
                    readonly property bool want: ln.hand; onWantChanged: if (want) was = true
                    onLoaded: item.ln = ln }
                Text { visible: ln.d.t !== undefined; text: ln.d.t || ""; textFormat: Text.StyledText; color: tw.ink; font.family: Fonts.mono; font.pixelSize: tw.px; height: tw.chh; verticalAlignment: Text.AlignVCenter }
                Repeater { model: ln.d.o || []
                    Text { required property var modelData; x: modelData[0] * tw.cw; width: modelData[3] * tw.cw; height: tw.chh; text: modelData[1]; color: modelData[2]
                        font.family: Fonts.mono; font.pixelSize: tw.px; textFormat: Text.PlainText; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter } }
            }
        }
        // the marked text
        Repeater { model: tw.sel ? Math.abs(tw.sel[3] - tw.sel[1]) + 1 : 0
            Rectangle { required property int index; readonly property var s: tw.sorted(tw.sel); readonly property int row: s[1] + index; readonly property int a: index === 0 ? s[0] : 0; readonly property int b: row === s[3] ? s[2] + 1 : tw.cols
                x: a * tw.cw; y: row * tw.chh; width: Math.max(0, b - a) * tw.cw; height: tw.chh; color: tw.mark; opacity: 0.34 } }
        // the cursor, as in kitty: a line that blinks while you type, the frame of a block when the keyboard is somewhere else
        Rectangle {
            id: crs
            property bool lit: true
            visible: tw.cur[2] === 1 && !tw.over
            opacity: lit || !tw.typing ? 1 : 0
            x: tw.cur[0] * tw.cw; y: tw.cur[1] * tw.chh; width: tw.typing ? Math.max(2, tw.px * 0.16) : tw.cw; height: tw.chh; radius: Look.sq || tw.own ? 0 : Look.rk * 1
            color: tw.typing ? tw.mark : "transparent"; border.width: tw.typing ? 0 : 1; border.color: Qt.alpha(tw.mark, 0.6)
            Behavior on x { NumberAnimation { duration: tw.typing ? 70 : 0; easing.type: Easing.OutCubic } }
            onXChanged: { lit = true; bl.restart() } onYChanged: { lit = true; bl.restart() }
            Timer { id: bl; interval: 560; repeat: true; running: tw.typing && tw.running && !Look.covered; onTriggered: crs.lit = !crs.lit; onRunningChanged: if (!running) crs.lit = true }
        }
    }
    // how far back: the bar at the side, while you look at older lines (or point at its edge)
    Item { id: bar; visible: tw.cur[5] > 0 && !tw.retro; anchors.right: parent.right; anchors.rightMargin: 3; y: tw.headH + 8; width: 12; height: tw.height - y - 12; z: 3
        opacity: tw.cur[4] > 0 || bm.containsMouse || bm.pressed ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 220 } }
        readonly property real part: tw.rows / Math.max(tw.rows, tw.rows + (tw.cur[5] || 0))
        readonly property real th: Math.max(26, height * part)
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 2; width: bm.containsMouse || bm.pressed ? 7 : 5; height: bar.th; radius: Look.sq ? 0 : Look.rk * width / 2; color: Qt.alpha(tw.ink, 0.42); y: (bar.height - bar.th) * (1 - (tw.cur[4] || 0) / Math.max(1, tw.cur[5] || 1)) }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; enabled: !tw.editing
            function go(y) { tw.say({ to: Math.round((1 - Math.max(0, Math.min(1, (y - bar.th / 2) / Math.max(1, bar.height - bar.th)))) * tw.cur[5]) }) }
            onPressed: function(m) { go(m.y) } onPositionChanged: function(m) { if (pressed) go(m.y) } }
    }
    property var sel: null                 // what is marked: [column, row, column, row], from where the button went down
    function sorted(s) { return !s ? [0, 0, 0, 0] : s[3] < s[1] || s[3] === s[1] && s[2] < s[0] ? [s[2], s[3], s[0], s[1]] : s }

    // backgrounds, lines, blocks, braille dots and the arrows of a prompt
    Component {
        id: cvC
        Canvas {
            property var ln: null
            onPaint: {
                const c = getContext("2d"); c.reset()
                if (!ln) return
                const w = tw.cw, h = height, b = ln.d.b || [], l = ln.d.l || []
                for (const e of b) { c.fillStyle = e[2]; c.fillRect(e[0] * w, 0, e[1] * w + 0.4, h) }
                const thin = Math.max(1, Math.round(tw.px / 12)), my = Math.round(h / 2 - thin / 2)
                for (const e of l) {
                    c.fillStyle = e[3]
                    const g = e[2], n = e[1]
                    if (g < 512) {
                        const L = g & 3, R = g >> 2 & 3, U = g >> 4 & 3, D = g >> 6 & 3
                        if (L && R && !U && !D && L === R) { bar(c, e[0] * w, my, n * w + 0.4, thin, L, true); continue }
                        for (let i = 0; i < n; i++) {
                            const x = (e[0] + i) * w, mx = Math.round(x + w / 2 - thin / 2)
                            if (g & 256 && !Look.sq) {
                                // a round corner
                                const r = Math.min(w, h) / 2, cx = mx + thin / 2, cy = my + thin / 2
                                c.strokeStyle = e[3]; c.lineWidth = thin; c.beginPath()
                                c.moveTo(cx, D ? h : 0); c.lineTo(cx, D ? cy + r : cy - r); c.arcTo(cx, cy, R ? cx + r : cx - r, cy, r); c.lineTo(R ? x + w + 0.4 : x, cy); c.stroke()
                                continue
                            }
                            if (L) bar(c, x, my, mx - x + thin, thin, L, true)
                            if (R) bar(c, mx, my, x + w - mx + 0.4, thin, R, true)
                            if (U) bar(c, mx, 0, my + thin, thin, U, false)
                            if (D) bar(c, mx, my, h - my, thin, D, false)
                        }
                    } else for (let i = 0; i < (g >= 0x2580 && g <= 0x2588 ? 1 : n); i++) block(c, g, (e[0] + i) * w, w, h, n)
                }
            }
            // a line: its length along the way, k: 1 thin, 2 thick, 3 double
            function bar(c, x, y, len, t, k, flat) {
                if (k === 3) { if (flat) { c.fillRect(x, y - t, len, t); c.fillRect(x, y + t, len, t) } else { c.fillRect(x - t, y, t, len); c.fillRect(x + t, y, t, len) } return }
                const f = k === 2 ? t * 3 : t, o = k === 2 ? t : 0
                if (flat) c.fillRect(x, y - o, len, f); else c.fillRect(x - o, y, f, len)
            }
            function block(c, g, x, w, h, n) {
                const o = g - 0x2580
                if (g >= 0x2800) {
                    if (g >= 0xe0b0) {
                        c.beginPath()
                        if (g === 0xe0b0) { c.moveTo(x, 0); c.lineTo(x + w, h / 2); c.lineTo(x, h); c.closePath(); c.fill() }
                        else if (g === 0xe0b2) { c.moveTo(x + w, 0); c.lineTo(x, h / 2); c.lineTo(x + w, h); c.closePath(); c.fill() }
                        else { c.strokeStyle = c.fillStyle; c.lineWidth = 1; if (g === 0xe0b1) { c.moveTo(x, 0); c.lineTo(x + w, h / 2); c.lineTo(x, h) } else { c.moveTo(x + w, 0); c.lineTo(x, h / 2); c.lineTo(x + w, h) } c.stroke() }
                        return
                    }
                    const d = g - 0x2800, s = Math.max(1, Math.min(w / 2, h / 4) * 0.62)
                    const at = [[0, 0], [0, 1], [0, 2], [1, 0], [1, 1], [1, 2], [0, 3], [1, 3]]
                    for (let i = 0; i < 8; i++) if (d >> i & 1) c.fillRect(x + w * (0.25 + 0.5 * at[i][0]) - s / 2, h * (0.125 + 0.25 * at[i][1]) - s / 2, s, s)
                    return
                }
                if (o === 0) c.fillRect(x, 0, w * n + 0.4, h / 2)
                else if (o <= 8) c.fillRect(x, h - h * o / 8, w * n + 0.4, h * o / 8)
                else if (o <= 15) c.fillRect(x, 0, w * (16 - o) / 8, h)
                else if (o === 16) c.fillRect(x + w / 2, 0, w / 2 + 0.4, h)
                else if (o <= 19) { c.globalAlpha = (o - 16) * 0.25; c.fillRect(x, 0, w + 0.4, h); c.globalAlpha = 1 }
                else if (o === 20) c.fillRect(x, 0, w + 0.4, h / 8)
                else if (o === 21) c.fillRect(x + w * 7 / 8, 0, w / 8 + 0.4, h)
                else {
                    // quarters: upper left 1, upper right 2, lower left 4, lower right 8
                    const q = [4, 8, 1, 13, 9, 7, 11, 2, 6, 14][o - 22]
                    if (q & 1) c.fillRect(x, 0, w / 2, h / 2)
                    if (q & 2) c.fillRect(x + w / 2, 0, w / 2 + 0.4, h / 2)
                    if (q & 4) c.fillRect(x, h / 2, w / 2, h / 2)
                    if (q & 8) c.fillRect(x + w / 2, h / 2, w / 2 + 0.4, h / 2)
                }
            }
        }
    }

    // it could not be started: say so, and how to get it
    Column {
        visible: tw.over && tw.code === 127 && tw.cmd !== ""
        anchors.centerIn: parent; spacing: 6; width: parent.width - 40
        MIcon { anchors.horizontalCenter: parent.horizontalCenter; name: "terminal"; glyph: "\uf120"; size: 30; color: np.primary }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: Tr.t("%1 is not on this computer").replace("%1", tw.cmd.split(" ")[0]); color: "#e6e7ea"; font.family: Fonts.main; font.pixelSize: 15; font.weight: Font.DemiBold }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: Tr.t("Install it, then click here"); color: np.dim; font.family: Fonts.main; font.pixelSize: 12 }
    }
    Binding { target: grid; property: "opacity"; value: tw.over && tw.code === 127 && tw.cmd !== "" ? 0 : 1 }

    // ---------- the mouse and the keys ----------
    function copySel() { if (sel) say({ copy: sorted(sel) }) }
    MouseArea {
        id: sm
        anchors.fill: parent
        enabled: !tw.editing
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.IBeamCursor
        property bool drags: false
        property var from: [0, 0]
        onPressed: function(m) {
            if (tw.over && (tw.cmd !== "" || tw.quick >= 4)) { tw.quick = 0; tw.again(); return }
            ear.forceActiveFocus()
            if (tw.win) tw.win.typing = true
            tw.sel = null; drags = false; from = at(m)
            if (tw.cur[3] && !(m.modifiers & Qt.ShiftModifier)) tw.say({ click: [0].concat(at(m)) })
            else if (m.button === Qt.MiddleButton) tw.say({ paste: Quickshell.clipboardText })
            else if (m.button === Qt.LeftButton) drags = true
        }
        onPositionChanged: function(m) { if (!drags || !pressed) return; const a = at(m); if (tw.sel || a[0] !== from[0] || a[1] !== from[1]) tw.sel = [from[0], from[1], a[0], a[1]] }
        onReleased: { if (drags && tw.sel) tw.copySel(); drags = false }
        onDoubleClicked: function(m) { const a = at(m); tw.sel = [0, a[1], tw.cols - 1, a[1]]; drags = false; tw.copySel() }
        function at(m) { return [Math.max(0, Math.min(tw.cols - 1, Math.floor((m.x - grid.x) / tw.cw))), Math.max(0, Math.min(tw.rows - 1, Math.floor((m.y - grid.y) / tw.chh)))] }
        property real part: 0
        onWheel: function(w) { part += w.angleDelta.y / 120; const n = part > 0 ? Math.floor(part) : Math.ceil(part); if (n === 0) return; part -= n; const a = at(w); tw.say({ wheel: n, x: a[0], y: a[1] }) }
    }
    Item {
        id: ear
        onActiveFocusChanged: if (!activeFocus && tw.win) tw.win.typing = false
        readonly property var names: ({ [Qt.Key_Up]: "up", [Qt.Key_Down]: "down", [Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Home]: "home", [Qt.Key_End]: "end", [Qt.Key_Insert]: "ins",
            [Qt.Key_Delete]: "del", [Qt.Key_PageUp]: "pgup", [Qt.Key_PageDown]: "pgdn", [Qt.Key_Return]: "enter", [Qt.Key_Enter]: "enter", [Qt.Key_Tab]: "tab", [Qt.Key_Backtab]: "backtab",
            [Qt.Key_Escape]: "esc", [Qt.Key_Backspace]: "back" })
        Keys.onPressed: function(e) {
            const ctrl = (e.modifiers & Qt.ControlModifier) !== 0, shift = (e.modifiers & Qt.ShiftModifier) !== 0, alt = (e.modifiers & Qt.AltModifier) !== 0
            if (e.modifiers & Qt.MetaModifier) return
            e.accepted = true
            if (ctrl && shift && e.key === Qt.Key_V || shift && e.key === Qt.Key_Insert) { tw.say({ paste: Quickshell.clipboardText }); return }
            if (ctrl && shift && e.key === Qt.Key_C) { tw.copySel(); return }
            if (shift && (e.key === Qt.Key_PageUp || e.key === Qt.Key_PageDown)) { tw.say({ to: (tw.cur[4] || 0) + (e.key === Qt.Key_PageUp ? 1 : -1) * (tw.rows - 1) }); return }
            const n = names[e.key] || (e.key >= Qt.Key_F1 && e.key <= Qt.Key_F12 ? "f" + (e.key - Qt.Key_F1 + 1) : "")
            if (n !== "") { tw.say({ key: n, mod: 1 + (shift ? 1 : 0) + (alt ? 2 : 0) + (ctrl ? 4 : 0) }); return }
            let t = e.text
            if (ctrl && e.key >= Qt.Key_A && e.key <= Qt.Key_Z) t = String.fromCharCode(e.key - 64)
            else if (ctrl && e.key === Qt.Key_Space) t = "\u0000"
            if (t !== "") tw.say({ k: (alt ? "\u001b" : "") + t })
        }
    }
    // the window took the keyboard away (a click somewhere else)
    Connections { target: tw.win; function onTypingChanged() { if (!tw.win.typing && ear.activeFocus) tw.win.releaseKeys() } }
}
