import Quickshell
import Quickshell.Wayland
import QtQuick

// V10: the title bars of Desktop mode, one of these windows on every screen: over each app its name and its buttons (minimize, maximize,
// close). Hold a title bar to move the window; let go at an edge of the screen and it fills that part (you see where before you
// let go). Two clicks maximize it, the right button or a moment on the maximize button opens its layouts. It lies over the apps
// and lets every click through but the ones on a title bar.
PanelWindow {
    id: dw
    property var host: null                                    // Front.qml: the bar and the dock
    readonly property string out: screen ? screen.name : ""
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "rice-winbars"
    color: "transparent"
    visible: DeskMode.bars && DeskMode.full.indexOf(out) < 0 && !Look.locked
    NPal { id: pal; theme: "shell"; alpha: Math.max(0.93, Look.panel) }
    readonly property int barH: DeskMode.barH
    readonly property int gap: DeskMode.gap
    readonly property var cfg: DeskMode.cfg

    // ---------- the room between the bar and the taskbar ----------
    readonly property bool main: Mon.screen === screen
    readonly property var bar: host ? host.bar : null
    readonly property var dock: host ? host.dock : null
    readonly property bool hasBar: !!bar && bar.bc.enabled !== false && !bar.hideOn && (main || Mon.everywhere)
    readonly property int barRoom: hasBar ? (bar.vertical ? (bar.bc.height || 38) + 20 : bar.barH + bar.gap * 2) : 0
    readonly property bool hasDock: !!dock && dock.reserve && main
    readonly property int dockRoom: hasDock ? dock.thick + dock.off : 0
    readonly property var room: {
        const p = bar ? bar.bc.position || "top" : "top", e = dock ? dock.edge : "bottom", m = 8
        return [m + (barRoom && p === "left" ? barRoom : 0) + (dockRoom && e === "left" ? dockRoom : 0), m + (barRoom && (p === "top" || ["left", "right", "bottom"].indexOf(p) < 0) ? barRoom : 0),
            width - m - (barRoom && p === "right" ? barRoom : 0) - (dockRoom && e === "right" ? dockRoom : 0), height - m - (barRoom && p === "bottom" ? barRoom : 0) - (dockRoom && e === "bottom" ? dockRoom : 0)]
    }
    onRoomChanged: tell.restart()
    Component.onCompleted: tell.restart()
    Timer { id: tell; interval: 60; onTriggered: if (dw.width > 100 && dw.height > 100) DeskMode.room(dw.out, dw.room[0], dw.room[1], dw.room[2], dw.room[3]) }
    Connections { target: DeskMode; function onBarsChanged() { tell.restart() } function onBarHChanged() { tell.restart() } }

    // ---------- the window in your hand ----------
    property var hand: null                                    // {id, x, y, w, h, how}
    function geo(w) { return hand && hand.id === w[0] ? [hand.x, hand.y, hand.w, hand.h] : [w[4], w[5], w[6], w[7]] }
    function skips(w) {
        const l = cfg.skip, t = w[2], a = String(w[1]).toLowerCase()
        if (/^picture.in.picture$/i.test(t) || /^rice /i.test(t)) return true
        return Array.isArray(l) && l.some(function(x) { return String(x).toLowerCase() === a })
    }
    // what of each title bar can be seen: windows over it hide it, as they hide the window it belongs to
    readonly property var seen: {
        const l = DeskMode.wins.filter(function(w) { return w[3] === dw.out }), o = {}
        for (let i = 0; i < l.length; i++) {
            const w = l[i], g = geo(w)
            if (g[2] < 40 || dw.skips(w) || (cfg.only === true && !w[8])) continue
            let free = [[g[0], g[0] + g[2]]]
            if (!hand || hand.id !== w[0]) for (let j = i + 1; j < l.length; j++) {
                const q = geo(l[j]), up = dw.skips(l[j]) ? 0 : barH + gap
                if (q[1] - up >= g[1] - gap || q[1] + q[3] <= g[1] - gap - barH) continue
                const n = []
                for (const f of free) { if (q[0] > f[0]) n.push([f[0], Math.min(f[1], q[0])]); if (q[0] + q[2] < f[1]) n.push([Math.max(f[0], q[0] + q[2]), f[1]]) }
                free = n.filter(function(f) { return f[1] - f[0] > 1 })
            }
            let best = null
            for (const f of free) if (!best || f[1] - f[0] > best[1] - best[0]) best = f
            if (best && best[1] - best[0] >= 44) o[w[0]] = [best[0] - g[0], best[1] - g[0], i]
        }
        return o
    }

    // ---------- where it fills the screen when you let go ----------
    property string zone: ""
    function zoneAt(mx, my) {
        if (cfg.snap === false) return ""
        const c = height * 0.16
        if (mx <= 3) return my < c ? "tl" : my > height - c ? "bl" : "left"
        if (mx >= width - 4) return my < c ? "tr" : my > height - c ? "br" : "right"
        if (my <= Math.max(4, room[1] - 20)) return "max"
        return ""
    }
    function part(how) {
        const b = barH + gap, l = room[0], t = room[1] + b, r = room[2], e = room[3], w = r - l, h = e - t, p = 8, hw = (w - p) / 2, hh = (h - p - b) / 2
        return ({ max: [l, t, w, h], left: [l, t, hw, h], right: [l + hw + p, t, hw, h], tl: [l, t, hw, hh], tr: [l + hw + p, t, hw, hh], bl: [l, t + hh + p + b, hw, hh], br: [l + hw + p, t + hh + p + b, hw, hh] })[how] || null
    }
    readonly property var aim: sizing ? sizing.r : zone !== "" && hand && !hand.done ? part(zone) : null
    property var was: null
    onAimChanged: if (aim) was = aim
    Rectangle {
        id: ghost
        property real k: dw.aim ? 1 : 0
        Behavior on k { NumberAnimation { duration: Look.ms(dw.aim ? 240 : 160); easing.type: Easing.OutCubic } }
        visible: k > 0.01
        readonly property var r: dw.was || [0, 0, 10, 10]
        readonly property bool live: dw.sizing !== null
        readonly property real up: dw.barH + dw.gap
        x: r[0]; y: r[1] - up; width: r[2]; height: r[3] + up
        Behavior on x { enabled: !ghost.live && ghost.k > 0.3; NumberAnimation { duration: Look.ms(260); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        Behavior on y { enabled: !ghost.live && ghost.k > 0.3; NumberAnimation { duration: Look.ms(260); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        Behavior on width { enabled: !ghost.live && ghost.k > 0.3; NumberAnimation { duration: Look.ms(260); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        Behavior on height { enabled: !ghost.live && ghost.k > 0.3; NumberAnimation { duration: Look.ms(260); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        radius: Look.sq ? 0 : 26; color: Qt.rgba(pal.primary.r, pal.primary.g, pal.primary.b, 0.2); border.width: 2; border.color: Qt.rgba(pal.primary.r, pal.primary.g, pal.primary.b, 0.75)
        opacity: k; scale: 0.94 + 0.06 * k
    }

    // ---------- the title bars ----------
    Repeater {
        id: bars
        model: DeskMode.ids
        delegate: Item {
            id: tb
            required property var modelData
            required property int index
            readonly property var w: modelData !== null && DeskMode.at[modelData] && DeskMode.at[modelData][3] === dw.out ? DeskMode.at[modelData] : null
            readonly property var clip0: w ? dw.seen[w[0]] || null : null
            readonly property bool held: dw.hand !== null && !dw.hand.done && w !== null && dw.hand.id === w[0]
            readonly property bool act: w !== null && (dw.hand ? dw.hand.id === w[0] : w[8] === 1)
            readonly property bool filled: w !== null && w[9] !== ""
            // where it stands: at once while you hold it, gliding when the window jumps (it was maximized)
            property real gx: 0
            property real gy: 0
            property real gw: 100
            property bool there: false
            readonly property var goal: w ? dw.geo(w) : null
            onGoalChanged: {
                if (!goal) { there = false; return }
                const far = Math.abs(goal[0] - gx) + Math.abs(goal[1] - gy) + Math.abs(goal[2] - gw) > 30
                if (!there || held || !far) { glide.stop(); gx = goal[0]; gy = goal[1]; gw = goal[2] }
                else { glide.stop(); ax.to = goal[0]; ay.to = goal[1]; aw.to = goal[2]; glide.start() }
                if (!there) { there = true; inA.restart() }
            }
            ParallelAnimation { id: glide
                NumberAnimation { id: ax; target: tb; property: "gx"; duration: Look.ms(300); easing.type: Easing.OutCubic }
                NumberAnimation { id: ay; target: tb; property: "gy"; duration: Look.ms(300); easing.type: Easing.OutCubic }
                NumberAnimation { id: aw; target: tb; property: "gw"; duration: Look.ms(300); easing.type: Easing.OutCubic } }
            property real come: 0
            NumberAnimation { id: inA; target: tb; property: "come"; from: 0; to: 1; duration: Look.ms(420); easing.type: Easing.OutCubic }
            visible: clip0 !== null && come > 0
            z: clip0 ? clip0[2] : 0
            readonly property real from: clip0 ? Math.max(0, clip0[0]) : 0
            readonly property real upto: clip0 ? Math.min(gw, clip0[1] + (glide.running ? 4000 : 0)) : 0
            x: gx + from; width: Math.max(0, upto - from); y: gy - dw.gap - dw.barH; height: dw.barH
            clip: from > 0 || upto < gw - 1
            Rectangle {
                id: body
                x: -tb.from; width: tb.gw; height: parent.height
                radius: Look.sq ? 0 : height / 2
                color: tb.act ? pal.surface : pal.minSurface
                border.width: 1; border.color: tb.act ? Qt.rgba(pal.primary.r, pal.primary.g, pal.primary.b, 0.35) : pal.line
                opacity: tb.come * (tb.act ? 1 : 0.9); scale: 0.9 + 0.1 * tb.come; transformOrigin: Item.Bottom
                Behavior on color { ColorAnimation { duration: 180 } }
                transform: Translate { y: (1 - tb.come) * 10 }
                AppIcon { id: ai; x: 10; anchors.verticalCenter: parent.verticalCenter; size: Math.round(dw.barH * 0.56)
                    readonly property var e: tb.w ? DesktopEntries.heuristicLookup(tb.w[1]) : null
                    name: e && e.icon ? e.icon : tb.w ? tb.w[1] : ""; keys: tb.w ? [tb.w[1]] : []; look: dw.dock ? dw.dock.look : "original"; shape: ""; colors: pal; active: tb.act }
                Text { x: ai.x + ai.size + 9; width: Math.max(0, btns.x - x - 10); anchors.verticalCenter: parent.verticalCenter; visible: dw.cfg.title !== false; elide: Text.ElideRight; textFormat: Text.PlainText
                    text: tb.w ? tb.w[2] || tb.w[1] : ""; color: tb.act ? pal.fg : pal.dim; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold }
                MouseArea {
                    id: grab
                    anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton; cursorShape: moved ? Qt.ClosedHandCursor : Qt.ArrowCursor; preventStealing: true
                    property bool moved: false
                    property real px: 0
                    property real py: 0
                    property real ox: 0
                    property real oy: 0
                    property string id: ""
                    onPressed: function(m) {
                        const p = mapToItem(dw.contentItem, m.x, m.y)
                        menu.close(); moved = false; px = p.x; py = p.y; id = tb.w ? tb.w[0] : ""
                        ox = p.x - tb.gx; oy = p.y - tb.gy
                        if (m.button === Qt.LeftButton && id !== "") DeskMode.say("grab " + id)
                    }
                    onPositionChanged: function(m) {
                        if (!(pressedButtons & Qt.LeftButton) || id === "" || !tb.w) return
                        const p = mapToItem(dw.contentItem, m.x, m.y)
                        if (!moved && Math.abs(p.x - px) + Math.abs(p.y - py) < 5) return
                        let g = dw.hand ? [dw.hand.x, dw.hand.y, dw.hand.w, dw.hand.h] : dw.geo(tb.w)
                        if (!moved) {
                            moved = true
                            // it filled a part of the screen: it is as big as before again, and your hand stays on its title bar
                            if (tb.filled && tb.w[10] > 0) { const k = ox / g[2]; ox = tb.w[10] * k; g = [p.x - ox, p.y - oy, tb.w[10], tb.w[11]]; DeskMode.say("loose " + id + " " + Math.round(g[0]) + " " + Math.round(g[1]) + " 0") }
                        }
                        const nx = Math.round(p.x - ox), ny = Math.round(Math.max(dw.barH + dw.gap, Math.min(dw.height - 12, p.y - oy)))
                        dw.hand = { id: id, x: nx, y: ny, w: g[2], h: g[3] }
                        DeskMode.say("to " + id + " " + nx + " " + ny)
                        dw.zone = dw.zoneAt(p.x, p.y)
                    }
                    function drop() {
                        if (id === "") return
                        DeskMode.say("drop " + id + (moved && dw.zone !== "" ? " " + dw.zone : ""))
                        if (moved && dw.hand) { const h = Object.assign({}, dw.hand), a = dw.zone !== "" ? dw.part(dw.zone) : null; h.done = true; if (a) { h.x = a[0]; h.y = a[1]; h.w = a[2]; h.h = a[3] } dw.hand = h; letGo.restart() } else dw.hand = null
                        dw.zone = ""; id = ""; moved = false
                    }
                    onReleased: function(m) { if (m.button === Qt.LeftButton) drop() }
                    onCanceled: drop()
                    onClicked: function(m) { if (!tb.w) return; if (m.button === Qt.RightButton) menu.at(tb.w, px, tb.gy); else if (m.button === Qt.MiddleButton) DeskMode.say("min " + tb.w[0]) }
                    onDoubleClicked: function(m) { if (m.button === Qt.LeftButton && tb.w) DeskMode.say("max " + tb.w[0]) }
                }
                Row {
                    id: btns
                    anchors.right: parent.right; anchors.rightMargin: 5; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    Repeater {
                        model: [["min", "remove"], ["max", ""], ["close", "close"]]
                        delegate: Rectangle {
                            id: bt
                            required property var modelData
                            readonly property string k: modelData[0]
                            readonly property real s: dw.barH - 10
                            readonly property bool hot: bm.containsMouse
                            width: s + (hot ? 10 : 4); height: s; radius: Look.sq ? 0 : (bm.pressed ? 6 : hot ? 9 : s / 2)
                            color: hot ? (k === "close" ? Look.bad : pal.primary) : tb.act ? pal.container : "transparent"
                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutBack } } Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 130 } }
                            readonly property color ink: hot ? (k === "close" ? "#1b1b1b" : pal.inkPrimary) : tb.act ? pal.inkContainer : pal.dim
                            MIcon { visible: bt.k !== "max"; anchors.centerIn: parent; size: Math.round(bt.s * 0.7); name: bt.modelData[1]; glyph: ""; color: bt.ink }
                            // a square, and two of them when it is maximized already
                            Item { visible: bt.k === "max"; anchors.centerIn: parent; width: 12; height: 12
                                Rectangle { visible: tb.filled; x: 3; width: 9; height: 9; radius: 2.5; color: "transparent"; border.width: 1.6; border.color: bt.ink; opacity: 0.6 }
                                Rectangle { x: tb.filled ? 0 : 1; y: tb.filled ? 3 : 1; width: tb.filled ? 9 : 10; height: width; radius: 2.5; color: "transparent"; border.width: 1.6; border.color: bt.ink } }
                            MouseArea { id: bm; anchors.fill: parent; anchors.topMargin: -5; anchors.bottomMargin: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { if (!tb.w) return; Sfx.play(bt.k === "close" ? "close" : "click"); stay.stop(); menu.close(); DeskMode.say(bt.k + " " + tb.w[0]) }
                                onContainsMouseChanged: if (bt.k === "max") { if (containsMouse) stay.restart(); else stay.stop() } }
                            Timer { id: stay; interval: 650; onTriggered: if (tb.w) { const p = bt.mapToItem(dw.contentItem, bt.width / 2, 0); menu.at(tb.w, p.x, tb.gy) } }
                        }
                    }
                }
            }
        }
    }
    // (the window says where it is a moment after you let it go: until then its title bar stays where your hand left it)
    Timer { id: letGo; interval: 900; onTriggered: if (dw.hand && dw.hand.done) dw.hand = null }
    Connections { target: DeskMode; enabled: dw.hand !== null
        function onWinsChanged() {
            const h = dw.hand, w = h && h.done ? DeskMode.at[h.id] : null
            if (h && h.done && (!w || Math.abs(w[4] - h.x) + Math.abs(w[5] - h.y) + Math.abs(w[6] - h.w) < 6)) { letGo.stop(); dw.hand = null }
        } }

    // ---------- pull an edge to resize (Hyprland has that of its own) ----------
    property var sizing: null                                  // {id, r}
    readonly property var top: { const l = DeskMode.wins; for (let i = l.length - 1; i >= 0; i--) if (l[i][8] === 1) return l[i][3] === dw.out ? l[i] : null; return null }
    readonly property var tg: top && !Wm.hypr && !hand ? geo(top) : null
    Item {
        id: edges
        visible: dw.tg !== null && dw.tg[2] > 60
        x: dw.tg ? dw.tg[0] : 0; y: dw.tg ? dw.tg[1] : 0; width: dw.tg ? dw.tg[2] : 0; height: dw.tg ? dw.tg[3] : 0
        Repeater {
            id: er
            // [which edges: left, right, bottom], and the pointer over it
            model: [["l", Qt.SizeHorCursor], ["r", Qt.SizeHorCursor], ["b", Qt.SizeVerCursor], ["bl", Qt.SizeBDiagCursor], ["br", Qt.SizeFDiagCursor]]
            delegate: MouseArea {
                required property var modelData
                required property int index
                readonly property string k: modelData[0]
                readonly property bool two: k.length === 2
                readonly property int t: 8
                x: two ? (k === "bl" ? -t : edges.width - 6) : k === "l" ? -t : k === "r" ? edges.width + 1 : 12
                y: two ? edges.height - 6 : k === "b" ? edges.height + 1 : 6
                width: two ? t + 6 : k === "b" ? Math.max(0, edges.width - 24) : t - 1; height: two ? t + 6 : k === "b" ? t - 1 : Math.max(0, edges.height - 14)
                cursorShape: modelData[1]; hoverEnabled: true; preventStealing: true
                property real px: 0
                property real py: 0
                property var g0: null
                onPressed: function(m) { const p = mapToItem(dw.contentItem, m.x, m.y); px = p.x; py = p.y; g0 = dw.tg.slice(); menu.close() }
                onPositionChanged: function(m) {
                    if (!pressed || !g0 || !dw.top) return
                    const p = mapToItem(dw.contentItem, m.x, m.y), dx = p.x - px, dy = p.y - py
                    if (!dw.sizing && Math.abs(dx) + Math.abs(dy) < 4) return
                    const r = g0.slice()
                    if (k.indexOf("l") >= 0) { const d = Math.min(dx, g0[2] - 180); r[0] += d; r[2] -= d }
                    if (k.indexOf("r") >= 0) r[2] = Math.max(180, g0[2] + dx)
                    if (k.indexOf("b") === 0) r[3] = Math.max(100, g0[3] + dy)
                    dw.sizing = { id: dw.top[0], r: r.map(Math.round) }
                }
                onReleased: { if (dw.sizing) DeskMode.say("size " + dw.sizing.id + " " + dw.sizing.r.join(" ")); dw.sizing = null; g0 = null }
                onCanceled: { dw.sizing = null; g0 = null }
            }
        }
    }

    // ---------- the layouts ----------
    Item {
        id: menu
        property var w: null
        property bool open: false
        property real k: open ? 1 : 0
        Behavior on k { NumberAnimation { duration: Look.ms(menu.open ? 320 : 160); easing.type: menu.open ? Easing.OutBack : Easing.InCubic; easing.overshoot: 1.1 } }
        function at(win, mx, wy) { w = win; x = Math.round(Math.max(8, Math.min(dw.width - width - 8, mx - width / 2))); y = Math.round(wy - dw.gap + 4); open = true; gone.stop() }
        function close() { open = false }
        function put(how) { if (w) DeskMode.say(how + " " + w[0]); close() }
        visible: k > 0.01
        z: 999
        width: 268; height: mc.height + 20
        opacity: Math.min(1, k); scale: 0.86 + 0.14 * k; transformOrigin: Item.Top
        HoverHandler { id: mh; onHoveredChanged: if (hovered) gone.stop(); else if (menu.open) gone.restart() }
        Timer { id: gone; interval: 420; onTriggered: menu.close() }
        Timer { running: menu.open && !mh.hovered && !gone.running; interval: 1800; onTriggered: menu.close() }
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : 24; color: pal.surface; border.width: 1; border.color: pal.line; Skin { r: parent.radius } }
        MouseArea { anchors.fill: parent }
        Column {
            id: mc
            x: 10; y: 10; width: parent.width - 20; spacing: 8
            Row {
                spacing: 8
                Repeater {
                    // each picture is a screen: its parts can be clicked
                    model: [[["left", 0, 0, 0.5, 1], ["right", 0.5, 0, 0.5, 1]], [["tl", 0, 0, 0.5, 0.5], ["tr", 0.5, 0, 0.5, 0.5], ["bl", 0, 0.5, 0.5, 0.5], ["br", 0.5, 0.5, 0.5, 0.5]], [["max", 0, 0, 1, 1]]]
                    delegate: Item {
                        id: pic
                        required property var modelData
                        width: 77; height: 52
                        Repeater {
                            model: pic.modelData
                            delegate: Rectangle {
                                required property var modelData
                                x: modelData[1] * pic.width + (modelData[1] > 0 ? 2 : 0); y: modelData[2] * pic.height + (modelData[2] > 0 ? 2 : 0)
                                width: modelData[3] * pic.width - (modelData[3] < 1 ? 2 : 0); height: modelData[4] * pic.height - (modelData[4] < 1 ? 2 : 0)
                                readonly property bool now: menu.w !== null && menu.w[9] === modelData[0]
                                radius: Look.sq ? 0 : (lm.containsMouse || now ? 12 : 7); color: lm.containsMouse || now ? pal.primary : pal.cardHi
                                Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 140 } }
                                MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); menu.put(parent.modelData[0]) } }
                            }
                        }
                    }
                }
            }
            Repeater {
                model: [["center", "center_focus_strong", "To the middle"], ["full", "fullscreen", "Full screen"], ["skip", "visibility_off", "No title bar for this app"]]
                delegate: Rectangle {
                    required property var modelData
                    width: mc.width; height: 38; radius: Look.sq ? 0 : 19; color: lm2.containsMouse ? pal.cardHi : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }
                    MIcon { x: 12; anchors.verticalCenter: parent.verticalCenter; size: 18; name: modelData[1]; glyph: ""; color: pal.fg }
                    Text { x: 42; width: parent.width - 52; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: Tr.t(modelData[2]); color: pal.fg; font.family: Fonts.main; font.pixelSize: 13 }
                    MouseArea { id: lm2; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: {
                        Sfx.play("click")
                        if (modelData[0] !== "skip") { menu.put(modelData[0]); return }
                        const l = (Array.isArray(dw.cfg.skip) ? dw.cfg.skip : []).concat([menu.w[1]])
                        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/desktop-set", "deskmode", "skip", JSON.stringify(l)]); menu.close() } }
                }
            }
        }
    }

    // ---------- the pointer: only on the title bars, the edges and the menu ----------
    // (while you hold something all of it, so that nothing else gets the pointer on the way)
    readonly property bool busy: (hand !== null && !hand.done) || sizing !== null
    readonly property var spots: {
        const o = []
        if (busy) return [[0, 0, width, height]]
        for (const w of DeskMode.wins) { const s = seen[w[0]]; if (w[3] === out && s) { const g = geo(w); o.push([g[0] + Math.max(0, s[0]), g[1] - gap - barH, Math.min(g[2], s[1]) - Math.max(0, s[0]), barH + 1]) } }
        if (tg && edges.visible) { const g = tg; o.push([g[0] - 8, g[1] + 6, 7, g[3] + 2], [g[0] + g[2] + 1, g[1] + 6, 7, g[3] + 2], [g[0] - 8, g[1] + g[3] + 1, g[2] + 16, 7]) }
        if (menu.visible) o.push([menu.x, menu.y - 8, menu.width, menu.height + 8])
        return o
    }
    onSpotsChanged: reach.put()
    mask: Region { id: reach
        property string sig: ""
        function put() {
            const l = dw.spots, s = l.map(function(a) { return a.map(Math.round).join(",") }).join(";") + "/" + pool.count
            if (s === sig) return
            sig = s
            for (let i = 0; i < pool.count; i++) { const r = pool.objectAt(i), a = l[i]; if (!r) continue; r.x = a ? Math.round(a[0]) : 0; r.y = a ? Math.round(a[1]) : 0; r.width = a ? Math.round(a[2]) : 0; r.height = a ? Math.round(a[3]) : 0 }
        }
    }
    Instantiator { id: pool; model: 32; delegate: Region { }
        onObjectAdded: function(i, o) { const l = []; for (let k = 0; k < count; k++) if (objectAt(k)) l.push(objectAt(k)); reach.regions = l; Qt.callLater(reach.put) } }
}
