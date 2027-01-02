import Quickshell
import Quickshell.Io
import QtQuick
import "Looks.js" as Looks

// V10, Edit mode: the widget gallery. The picture of the desktop makes room, and every widget there is lies below it as a card
// in a fan, alive. The card in the middle shows its looks on both sides of the picture. Drag a card or a look onto the picture
// and it stands there; a click puts it in the middle. The kinds stand above the fan; type and it finds. "Ready-made" has whole
// desktops: some of ours, and the ones you keep.
Item {
    id: sf
    required property var ed
    required property var pal
    property real t: 0                         // 0 away .. 1 there (the editor's)
    readonly property var book: ed.book
    visible: t > 0.01
    enabled: t > 0.9

    // ---------- what there is ----------
    property string kind: "all"
    property string query: ""
    readonly property var kinds: [["all", "apps", "All"], ["time", "schedule", "Time"], ["media", "music_note", "Music"], ["sys", "monitoring", "System"], ["info", "partly_cloudy_day", "Info"], ["fun", "interests", "For the eyes"], ["ready", "dashboard_customize", "Ready-made"]]
    readonly property var kindOf: ({ clock: "time", date: "time", week: "time", month: "time", world: "time", count: "time", focus: "time", media: "media", visualizer: "media", words: "media",
        resources: "sys", storage: "sys", battery: "sys", net: "sys", term: "sys", term2: "sys", term3: "sys", own: "fun", own2: "fun", own3: "fun", own4: "fun", weather: "info", photo: "fun", solar: "fun", cradle: "fun" })
    function kindIs(id) { const n = Looks.info(id); return n ? n.kind : kindOf[id] }
    readonly property bool ready: kind === "ready"
    readonly property var cards: {
        if (!book) return []
        if (ready) return layouts
        const q = query.toLowerCase()
        return sorted(book.catalog).filter(function(c) { return c && (sf.kind === "all" || sf.kindIs(c.id) === sf.kind) && (q === "" || c.name.toLowerCase().indexOf(q) >= 0 || Tr.t(c.name).toLowerCase().indexOf(q) >= 0) })
    }
    // the clock lies in the middle of the fan at the start, with something on both sides of it
    readonly property var order: ["pet", "photo", "art", "weather", "sun", "todo", "media", "clock", "note", "moon", "own", "own2", "own3", "own4", "date", "hello", "month", "week", "timer", "focus", "day", "year", "world", "count", "resources", "battery", "storage", "net", "dials", "switches", "apps", "meteo", "words", "visualizer"]
    function sorted(l) { const at = function(c) { const i = c ? sf.order.indexOf(c.id) : -1; return i < 0 ? 99 : i }; return l.slice().sort(function(a, b) { return at(a) - at(b) }) }
    onCardsChanged: go(Math.min(at, Math.max(0, cards.length - 1)), true)
    onKindChanged: { go(ready ? 0 : Math.min(7, Math.max(0, Math.floor((cards.length - 1) / 2))), true); deal.restart() }
    onQueryChanged: { if (query === "" && ed.sel !== "") return; if (query !== "" && ready) kind = "all"; go(0, true) }
    property real dealt: 1
    NumberAnimation { id: deal; target: sf; property: "dealt"; from: 0; to: 1; duration: Look.ms(520); easing.type: Easing.OutCubic }
    // where the fan is turned to
    property int at: 7                         // (the clock)
    property real pos: 7
    property bool snap: false
    Behavior on pos { enabled: !sf.snap; NumberAnimation { duration: Look.ms(420); easing.type: Easing.OutQuint } }
    function go(i, now) { const n = cards.length; at = n ? Math.max(0, Math.min(n - 1, i)) : 0; snap = now === true; pos = at; snap = false; page = 0 }
    readonly property var focused: !ready && cards.length ? cards[Math.min(at, cards.length - 1)] : null
    // its looks: [style, name]; one without styles has one look
    readonly property var looks: focused ? (focused.styles && focused.styles.length ? focused.styles : [["", focused.name]]) : []
    property int page: 0
    readonly property int perSide: 3
    readonly property int pages: Math.max(1, Math.ceil(looks.length / (perSide * 2)))
    readonly property var here: looks.slice(page * perSide * 2, (page + 1) * perSide * 2)
    readonly property int leftN: Math.ceil(here.length / 2)

    // which widget draws a look: a family's look is a widget of its own
    function real(id, sty) {
        const f = book.families[id]
        if (!f) return { wid: id, sty: sty }
        const m = f.find(function(x) { return x[0] === sty }) || f[0]
        return { wid: m[1], sty: f.filter(function(x) { return x[1] === m[1] }).length > 1 ? m[0] : "" }
    }

    // ---------- putting one on the desktop ----------
    // px, py: where its middle goes on the desktop (left out: in the middle)
    function put(id, sty, px, py) {
        if (!book) return
        const fam = book.families[id]
        let rid = id
        if (fam) { const cur = book.memberOn(id); const want = sty || (cur !== "" ? book.styleOf(id) : fam[0][0]); rid = book.setStyle(id, want) || real(id, want).wid }
        else { if (!book.enabledOf(id)) book.addWidget(id); if (sty && book.styleOf(id) !== sty) book.setStyle(id, sty) }
        Sfx.play("select")
        landT.id = rid; landT.px = px === undefined ? -1 : px; landT.py = py === undefined ? -1 : py; landT.tries = 0; landT.restart()
    }
    // its window is made a moment later: then it goes to its place
    Timer {
        id: landT
        property string id: ""
        property real px: -1
        property real py: -1
        property int tries: 0
        interval: 70; repeat: true
        onTriggered: {
            const w = sf.book ? sf.book.wins[id] : null
            if (!w || !(w.dispW > 1)) { if (++tries > 25) stop(); return }
            stop()
            if (id.indexOf("own") === 0 && !sf.book.wc(id).make) sf.ed.making = id
            if (px >= 0 && !(w.free && id === "visualizer")) {
                w.px = Math.round(Math.max(0, Math.min(sf.ed.pw - w.dispW, px - w.dispW / 2))); w.py = Math.round(Math.max(0, Math.min(sf.ed.ph - w.dispH, py - w.dispH / 2)))
                sf.book.saveGeom(id)
            }
            sf.ed.sel = id
        }
    }
    // a widget you pick in the picture: its card comes to the middle, on the page with its look
    function follow() {
        const id = ed.sel
        if (!book || id === "" || held !== null) return
        const f = book.famOf(id) || id, find = function() { return ready ? -1 : cards.findIndex(function(c) { return c.id === f }) }
        let i = find()
        if (i < 0) { fi.text = ""; kind = "all"; i = find() }
        if (i < 0) return
        if (i !== at) go(i)
        const n = looks.findIndex(function(l) { return l[0] === book.styleOf(f) })
        if (n >= 0) page = Math.floor(n / (perSide * 2))
    }
    Connections { target: sf.ed; function onSelChanged() { sf.follow() } }
    // the panel of what you picked stands where the looks on the right are
    property real aside: ed.home && ed.more !== "" ? 1 : 0
    Behavior on aside { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    function isOn(id) { return !!book && book.enabledOf(id) }

    // ---------- one that is carried ----------
    property var held: null                    // { id, sty }
    property real hx: 0
    property real hy: 0
    readonly property bool over: held !== null && hx > ed.ox && hy > ed.oy && hx < ed.ox + ed.desktopW * ed.k && hy < ed.oy + ed.desktopH * ed.k
    function drop() {
        const h = held
        held = null
        if (h && hx > ed.ox && hy > ed.oy && hx < ed.ox + ed.desktopW * ed.k && hy < ed.oy + ed.desktopH * ed.k) put(h.id, h.sty, (hx - ed.ox) / ed.k, (hy - ed.oy) / ed.k)
    }

    WPal { id: wp }
    // a widget, alive, as big as fits
    component Mini: Item {
        id: mn
        property string wid: ""
        property string sty: ""
        property bool run: false
        property string sign: ""
        readonly property bool isClock: wid === "clock"
        readonly property bool isTerm: wid.indexOf("term") === 0
        readonly property bool isOwn: wid.indexOf("own") === 0
        readonly property real nw: isClock ? (ckL.item ? ckL.item.natW : 400) : isTerm ? 300 : isOwn ? owL.natW : body.item ? body.item.natW : 300
        readonly property real nh: isClock ? (ckL.item ? ckL.item.natH : 200) : isTerm ? 180 : isOwn ? owL.natH : body.item ? body.item.natH : 200
        readonly property real k: Math.min(width / Math.max(1, nw), height / Math.max(1, nh), 1)
        readonly property real realW: nw
        readonly property real realH: nh
        clip: true
        readonly property bool isViz: wid === "visualizer"
        // the visualizer is silent here: a picture of it
        Row { visible: mn.isViz; anchors.centerIn: parent; spacing: mn.sty === "bars" ? 1 : ["steps", "liquid"].indexOf(mn.sty) >= 0 ? 0 : mn.sty === "hills" ? -0.4 * Math.max(3, (mn.width * 0.86 - 45) / 15) : 3
            Repeater { model: mn.isViz ? 15 : 0
                Rectangle { width: Math.max(3, (mn.width * 0.86 - 45) / 15); height: Math.max(width, mn.height * 0.75 * (0.25 + 0.75 * Math.abs(Math.sin(index * 1.3) * Math.cos(index * 0.55)))); anchors.bottom: mn.sty === "pills" ? undefined : parent.bottom
                    anchors.verticalCenter: mn.sty === "pills" ? parent.verticalCenter : undefined
                    radius: Look.sq || ["bars", "blocks", "steps"].indexOf(mn.sty) >= 0 ? 0 : Look.rk * width / 2; color: mn.sty === "peaks" || mn.sty === "hills" ? Qt.rgba(sf.pal.fg.r, sf.pal.fg.g, sf.pal.fg.b, mn.sty === "hills" ? 0.5 : 0.4) : mn.sty === "stems" ? "transparent" : sf.pal.fg
                    Rectangle { visible: mn.sty === "stems"; anchors.horizontalCenter: parent.horizontalCenter; width: 2; height: parent.height; color: sf.pal.fg }
                    Rectangle { visible: mn.sty === "stems"; width: parent.width; height: width; radius: Look.sq ? 0 : Look.rk * width / 2; color: sf.pal.fg }
                    Column { visible: mn.sty === "blocks"; anchors.fill: parent; spacing: 3; topPadding: 4; Repeater { model: 12; Rectangle { width: parent.width; height: 2; color: sf.pal.card } } }
                    Rectangle { visible: mn.sty === "peaks"; y: -7; width: parent.width; height: 3; color: sf.pal.fg } } } }
        Loader { id: body; opacity: status === Loader.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 200 } } asynchronous: true; active: !mn.isViz && !mn.isClock && !mn.isTerm && !mn.isOwn && mn.wid !== ""; anchors.centerIn: parent; width: mn.nw; height: mn.nh; scale: mn.k; transformOrigin: Item.Center
            sourceComponent: WidgetBody { wid: mn.wid; sty: mn.sty; pal: wp; bg: 1; conf: sf.book && mn.wid !== "" && sf.book.wc ? sf.book.wc(mn.wid) : ({}); running: mn.run && sf.enabled } }
        OwnWidget { id: owL; visible: mn.isOwn; anchors.centerIn: parent; width: natW; height: natH; scale: mn.k; pal: wp; running: mn.isOwn && mn.run && sf.enabled; make: mn.isOwn && sf.book ? sf.book.wc(mn.wid).make || null : null }
        Loader { id: ckL; opacity: status === Loader.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 200 } } asynchronous: true; active: mn.isClock; anchors.centerIn: parent; width: mn.nw; height: mn.nh; scale: mn.k
            sourceComponent: ClockWidget { clockStyle: mn.sty !== "" ? mn.sty : (sf.book ? sf.book.styleOf("clock") : "expressive"); pal: wp; behind: false; bw: 1920; bh: 1080 } }
        Rectangle { visible: mn.isTerm; anchors.centerIn: parent; width: parent.width * 0.9; height: width * 0.6; radius: Look.sq ? 0 : Look.rk * 12; color: "#111318"
            Text { x: 12; y: 10; text: "$ btop_"; color: "#9ece6a"; font.family: Fonts.mono; font.pixelSize: 13 } }
        // nothing to draw yet (no music plays ...): its sign
        MIcon { anchors.centerIn: parent; visible: !mn.isViz && !mn.isTerm && !mn.isOwn && (mn.isClock ? ckL : body).status !== Loader.Ready; size: 30; name: "widgets"; glyph: ""; color: sf.pal.dim }
    }

    // ---------- the looks, on both sides of the picture ----------
    readonly property real colW: Math.max(120, Math.min(230, ed.ox - 60))
    readonly property real colH: Math.max(90, (ed.desktopH * ed.k1 - 44 - 2 * 14) / 3)
    component LookCard: Item {
        id: lc
        property var it: null
        property int n: 0
        property bool east: false
        readonly property var r: it && sf.focused ? sf.real(sf.focused.id, it[0]) : { wid: "", sty: "" }
        readonly property bool on: it !== null && sf.focused !== null && sf.isOn(sf.focused.id) && (it[0] === "" || sf.book.styleOf(sf.focused.id) === it[0])
        width: sf.colW; height: sf.colH
        // pinned at a slight angle, straight when you touch it
        rotation: lm.containsMouse || Look.sq ? 0 : (n % 2 ? 1.6 : -1.6)
        Behavior on rotation { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
        scale: (0.86 + 0.14 * sf.dealt) * (lm.pressed ? 0.96 : lm.containsMouse ? 1.04 : 1)
        Behavior on scale { NumberAnimation { duration: 180 } }
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 22; color: lc.on ? sf.pal.container : lm.containsMouse ? sf.pal.cardHi : sf.pal.card; border.width: lc.on ? 2 : 0; border.color: sf.pal.primary; Behavior on color { ColorAnimation { duration: 180 } } }
        Rectangle { x: 7; y: 7; width: parent.width - 14; height: parent.height - 38; radius: Look.sq ? 0 : Look.rk * 16; color: Qt.rgba(sf.pal.surface.r, sf.pal.surface.g, sf.pal.surface.b, 1) }
        Mini { x: 14; y: 13; width: parent.width - 28; height: parent.height - 50; wid: lc.r.wid; sty: lc.r.sty; run: true }
        Text { anchors.bottom: parent.bottom; anchors.bottomMargin: 9; width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: lc.it ? Tr.t(lc.it[1]) : ""; color: lc.on ? sf.pal.inkContainer : sf.pal.fg; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium }
        MouseArea { id: lm; anchors.fill: parent; hoverEnabled: true; preventStealing: true; cursorShape: sf.held ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real x0: 0; property real y0: 0; property bool moved: false
            onPressed: function(m) { x0 = m.x; y0 = m.y; moved = false }
            onPositionChanged: function(m) { if (!pressed) return; if (!moved && Math.abs(m.x - x0) + Math.abs(m.y - y0) < 10) return; moved = true; const q = mapToItem(sf, m.x, m.y); sf.hx = q.x; sf.hy = q.y; if (!sf.held) sf.held = { id: sf.focused.id, sty: lc.it[0] } }
            onReleased: if (moved) sf.drop(); else if (sf.focused) sf.put(sf.focused.id, lc.it[0])
            onCanceled: sf.held = null }
    }
    Repeater {
        model: sf.t > 0.3 && sf.focused ? sf.here : []
        delegate: LookCard {
            required property var modelData
            required property int index
            it: modelData; n: index; east: index >= sf.leftN
            readonly property int row: east ? index - sf.leftN : index
            readonly property int inCol: east ? sf.here.length - sf.leftN : sf.leftN
            x: east ? sf.width - 28 - width + (1 - sf.t) * 120 + sf.aside * 80 : 28 - (1 - sf.t) * 120
            y: sf.ed.oy + (sf.ed.desktopH * sf.ed.k1 - (inCol * height + (inCol - 1) * 14)) / 2 + row * (height + 14)
            opacity: sf.t * (east ? 1 - sf.aside : 1); visible: opacity > 0.01
        }
    }
    // more looks than fit: the next ones
    WheelHandler { enabled: sf.pages > 1; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; property real acc: 0
        onWheel: function(e) { const side = point.position.x < 28 + sf.colW || (point.position.x > sf.width - 28 - sf.colW && sf.aside < 0.5); if (!side || point.position.y > tabs.y) return
            acc += e.angleDelta.y; while (Math.abs(acc) >= 120) { const s = acc > 0 ? -1 : 1; acc += 120 * s; const p = Math.max(0, Math.min(sf.pages - 1, sf.page + s)); if (p !== sf.page) { sf.page = p; deal.restart() } } } }
    Row {
        visible: sf.pages > 1; spacing: 6; opacity: sf.t
        x: 28 + (sf.colW - width) / 2; y: sf.ed.oy + sf.ed.desktopH * sf.ed.k1 + 38
        Repeater { model: sf.pages
            Rectangle { width: sf.page === index ? 26 : 10; height: 10; radius: 5; color: sf.page === index ? sf.pal.primary : sf.pal.dim; Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); sf.page = index; deal.restart() } } } }
    }

    // ---------- the kinds, and what you type ----------
    Row {
        id: tabs
        anchors.horizontalCenter: parent.horizontalCenter; spacing: 6; opacity: sf.t
        y: sf.ed.oy + sf.ed.desktopH * sf.ed.k1 + 22 + (1 - sf.t) * 60
        Rectangle {
            width: 210; height: 42; radius: Look.sq ? 0 : Look.rk * 21; color: sf.pal.card; border.width: fi.activeFocus ? 2 : 0; border.color: sf.pal.primary
            MIcon { x: 13; anchors.verticalCenter: parent.verticalCenter; size: 18; name: "search"; glyph: ""; color: sf.pal.dim }
            TextInput { id: fi; x: 40; width: parent.width - 52; anchors.verticalCenter: parent.verticalCenter; clip: true; color: sf.pal.fg; font.family: Fonts.main; font.pixelSize: 14; selectionColor: sf.pal.primary; selectedTextColor: sf.pal.inkPrimary
                onTextChanged: sf.query = text
                Text { visible: fi.text === ""; text: Tr.t("Type to find one"); color: sf.pal.dim; font: fi.font }
                Keys.onPressed: function(e) { e.accepted = sf.key(e) } }
        }
        Repeater { model: sf.kinds.filter(function(k) { return k[0] !== "ready" || sf.ed.mode === "desktop" })
            delegate: Rectangle { id: kd; required property var modelData; readonly property bool on: sf.kind === modelData[0]
                width: kr.implicitWidth + 28; height: 42; radius: Look.sq ? 0 : Look.rk * (on ? 21 : 12); color: on ? sf.pal.primary : km.containsMouse ? sf.pal.cardHi : sf.pal.card
                Behavior on radius { NumberAnimation { duration: 300; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                Row { id: kr; anchors.centerIn: parent; spacing: 7
                    MIcon { anchors.verticalCenter: parent.verticalCenter; size: 17; name: kd.modelData[1]; glyph: ""; color: kd.on ? sf.pal.inkPrimary : sf.pal.fg }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: Tr.t(kd.modelData[2]); color: kd.on ? sf.pal.inkPrimary : sf.pal.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold } }
                MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); fi.text = ""; sf.kind = kd.modelData[0]; sf.focusIn() } } } }
    }
    function focusIn() { fi.forceActiveFocus() }
    function key(e) {
        if (e.key === Qt.Key_Escape) { if (fi.text !== "") fi.text = ""; else if (ed.sel !== "") ed.sel = ""; else if (ed.home) ed.leave(); else ed.shelf = false }
        else if ((e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) && fi.text === "" && ed.sel !== "") { book.removeWidget(ed.sel); ed.sel = "" }
        else if (e.key === Qt.Key_Left) go(at - 1)
        else if (e.key === Qt.Key_Right) go(at + 1)
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) act(at)
        else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) { const l = kinds.map(function(k) { return k[0] }), n = l.length - (ed.mode === "desktop" ? 0 : 1); kind = l[(l.indexOf(kind) + (e.key === Qt.Key_Tab ? 1 : n - 1)) % n] }
        else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Z) ed.undo()
        else return false
        return true
    }
    // the card in the middle was clicked: it comes, or it goes when it is there
    function act(i) {
        const c = cards[i]
        if (!c) return
        if (ready) { useLayout(c); return }
        if (isOn(c.id)) { Sfx.play("click"); if (ed.sel === c.id || book.famOf(ed.sel) === c.id) ed.sel = ""; book.removeWidget(c.id) } else put(c.id, "")
    }

    // ---------- the fan ----------
    Item {
        id: fan
        readonly property real fy: tabs.y + tabs.height + 20
        readonly property real ch: Math.max(120, Math.min(230, sf.height - fy - 30))
        readonly property real cw: sf.ready ? ch * 1.25 : ch * 0.8
        width: parent.width; y: fy + (1 - sf.t) * 220; height: ch + 60; opacity: sf.t
        WheelHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; property real acc: 0
            onWheel: function(e) { acc += e.angleDelta.y !== 0 ? e.angleDelta.y : e.angleDelta.x; while (Math.abs(acc) >= 120) { const s = acc > 0 ? 1 : -1; acc -= 120 * s; sf.go(sf.at - s) } } }
        Repeater {
            model: sf.t > 0.05 ? sf.cards : []
            delegate: Item {
                id: cd
                required property var modelData
                required property int index
                readonly property real d: index - sf.pos
                readonly property real a: Math.abs(d)
                readonly property bool mid: sf.at === index
                readonly property bool on: !sf.ready && sf.isOn(modelData.id)
                readonly property var r: sf.ready ? null : sf.real(modelData.id, on ? sf.book.styleOf(modelData.id) : (modelData.styles && modelData.styles.length ? modelData.styles[0][0] : ""))
                visible: a < 8.5
                width: fan.cw; height: fan.ch
                // they lie on a wide arc: closer together and lower the farther out they are
                x: fan.width / 2 - width / 2 + (d < 0 ? -1 : 1) * (Math.min(1, a) * width * 0.82 + Math.max(0, a - 1) * width * 0.72) * sf.dealt
                y: 14 + Math.min(40, a * a * 1.7) + (mid ? -8 : 0) - (cm.containsMouse && !mid ? 14 : 0) + (1 - sf.dealt) * 40 * a
                rotation: Look.sq ? 0 : Math.max(-24, Math.min(24, d * 3.2)) * sf.dealt
                transformOrigin: Item.Bottom
                z: 50 - a
                opacity: Math.max(0, Math.min(1, 9 - a)) * (sf.held && sf.held.id === modelData.id ? 0.4 : 1)
                Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 24; color: cd.mid ? sf.pal.primary : cm.containsMouse ? sf.pal.cardHi : sf.pal.card; border.width: 1; border.color: sf.pal.line; Behavior on color { ColorAnimation { duration: 200 } } }
                Text { x: 14; y: 11; width: parent.width - (cd.on ? 46 : 28); elide: Text.ElideRight; text: sf.ready && cd.modelData.own ? cd.modelData.name : Tr.t(cd.modelData.name); color: cd.mid ? sf.pal.inkPrimary : sf.pal.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold }
                Rectangle { visible: cd.on; anchors.right: parent.right; anchors.rightMargin: 10; y: 9; width: 22; height: 22; radius: 11; color: cd.mid ? sf.pal.inkPrimary : sf.pal.primary; MIcon { anchors.centerIn: parent; size: 14; name: "check"; glyph: ""; color: cd.mid ? sf.pal.primary : sf.pal.inkPrimary } }
                Rectangle {
                    x: 9; y: 36; width: parent.width - 18; height: parent.height - 45; radius: Look.sq ? 0 : Look.rk * 17; clip: true
                    color: Qt.rgba(sf.pal.surface.r, sf.pal.surface.g, sf.pal.surface.b, 1)
                    Loader { anchors.fill: parent; anchors.margins: 8; active: !sf.ready && cd.a < 7; sourceComponent: Mini { wid: cd.r ? cd.r.wid : ""; sty: cd.r ? cd.r.sty : ""; run: cd.mid } }
                    // a ready-made one: its places in small
                    Loader { anchors.fill: parent; active: sf.ready; sourceComponent: Item { id: pl
                        Image { anchors.fill: parent; source: sf.ed.desktopWallpaper !== "" && !/\.(mp4|webm|mkv|mov|avi|m4v)$/i.test(sf.ed.desktopWallpaper) ? "file://" + sf.ed.desktopWallpaper : ""; sourceSize.width: 480; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: 0.55 }
                        Repeater { model: cd.modelData.boxes
                            Rectangle { required property var modelData; x: modelData[0] * pl.width; y: modelData[1] * pl.height; width: modelData[2] * pl.width; height: modelData[3] * pl.height; radius: Look.sq ? 0 : Look.rk * 5; color: Qt.rgba(sf.pal.primary.r, sf.pal.primary.g, sf.pal.primary.b, 0.85) } }
                        MIcon { visible: cd.modelData.add === true; anchors.centerIn: parent; size: 36; name: "add"; glyph: ""; color: sf.pal.fg } } }
                }
                Rectangle { visible: sf.ready && cd.modelData.own === true && cd.mid; z: 2; anchors.right: parent.right; anchors.rightMargin: 10; y: 8; width: 24; height: 24; radius: 12; color: Qt.rgba(0, 0, 0, 0.2)
                    MIcon { anchors.centerIn: parent; size: 15; name: "close"; glyph: ""; color: sf.pal.inkPrimary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); sf.keep(sf.mine.filter(function(m) { return m.name !== cd.modelData.name })) } } }
                MouseArea { id: cm; anchors.fill: parent; z: 1; hoverEnabled: true; preventStealing: true; cursorShape: sf.held ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                    property real x0: 0; property real y0: 0; property bool moved: false
                    onPressed: function(m) { x0 = m.x; y0 = m.y; moved = false }
                    onPositionChanged: function(m) { if (!pressed || sf.ready) return; if (!moved && Math.abs(m.x - x0) + Math.abs(m.y - y0) < 12) return
                        moved = true; const q = mapToItem(sf, m.x, m.y); sf.hx = q.x; sf.hy = q.y; if (!sf.held) sf.held = { id: cd.modelData.id, sty: cd.on ? sf.book.styleOf(cd.modelData.id) : cd.modelData.styles && cd.modelData.styles.length ? cd.modelData.styles[0][0] : "" } }
                    onReleased: if (moved) sf.drop(); else if (cd.mid) sf.act(cd.index); else { Sfx.play("click"); sf.go(cd.index) }
                    onCanceled: sf.held = null }
            }
        }
        Text { visible: sf.cards.length === 0; anchors.horizontalCenter: parent.horizontalCenter; y: 50; text: Tr.t("Nothing matches"); color: sf.pal.dim; font.family: Fonts.main; font.pixelSize: 15 }
    }

    // the one you carry, as big as it will be on the picture
    Item {
        visible: sf.held !== null; z: 99
        readonly property var r: sf.held ? sf.real(sf.held.id, sf.held.sty) : { wid: "", sty: "" }
        width: gm.realW * sf.ed.k; height: gm.realH * sf.ed.k; x: sf.hx - width / 2; y: sf.hy - height / 2
        opacity: sf.over ? 1 : 0.7
        Mini { id: gm; anchors.fill: parent; wid: parent.r.wid; sty: parent.r.sty; run: false }
        Rectangle { anchors.fill: parent; anchors.margins: -5; radius: Look.sq ? 0 : Look.rk * 14; color: "transparent"; border.width: 2; border.color: sf.over ? sf.pal.primary : sf.pal.dim }
    }

    // ---------- whole desktops ----------
    property var mine: []
    readonly property string mineFile: Quickshell.env("HOME") + "/.config/rice/widget-layouts.json"
    FileView { id: mf; path: sf.mineFile; printErrors: false; atomicWrites: true; onLoaded: { try { const j = JSON.parse(text()); if (Array.isArray(j)) sf.mine = j.filter(function(m) { return m && m.name && m.look && Array.isArray(m.boxes) }) } catch (e) { } } }
    function keep(l) { mine = l; mf.setText(JSON.stringify(l) + "\n") }
    // [widget, style, x, y, scale]: x and y are the middle, in parts of the screen
    readonly property var stock: [
        { name: "Only the time", list: [["clock", "expressive", 0.5, 0.4, 1.35]] },
        { name: "Dashboard", list: [["clock", "stacked", 0.12, 0.2, 1], ["sky", "", 0.12, 0.6, 1], ["trio", "", 0.86, 0.14, 1], ["month", "", 0.86, 0.42, 1], ["media", "", 0.84, 0.88, 1], ["week", "", 0.5, 0.9, 1]] },
        { name: "Music room", list: [["player", "", 0.5, 0.44, 1.15], ["visualizer", "rounded", 0, 0, 1], ["datepill", "", 0.5, 0.1, 1.2]] },
        { name: "Workday", list: [["clock", "expressive", 0.2, 0.2, 0.8], ["month", "", 0.88, 0.22, 1], ["focus", "", 0.9, 0.7, 1], ["world", "", 0.16, 0.86, 1], ["net", "", 0.5, 0.92, 1]] },
        { name: "Machine room", list: [["resources", "", 0.06, 0.5, 1.15], ["storage", "", 0.25, 0.9, 1], ["net", "", 0.5, 0.9, 1], ["battery", "", 0.75, 0.9, 1], ["clock", "stacked", 0.88, 0.2, 1]] },
        { name: "Calm", list: [["solar", "", 0.82, 0.45, 1.3], ["clock", "expressive", 0.28, 0.42, 1], ["date", "flower", 0.28, 0.74, 0.8]] }]
    readonly property var natural: ({ media: [400, 120], resources: [160, 380], battery: [280, 110], focus: [260, 300], week: [440, 122], month: [330, 310], world: [360, 182], net: [330, 150], date: [190, 190], sky: [260, 340], player: [320, 420], storage: [330, 76], trio: [330, 104], solar: [320, 372], datepill: [240, 52], clock: [470, 220], clockS: [250, 300] })
    function sizeOf(e) { const n = natural[e[0] === "clock" && e[1] === "stacked" ? "clockS" : e[0]] || [300, 200]; return [n[0] * e[4], n[1] * e[4]] }
    readonly property var layouts: [{ name: "Keep how it is now", add: true, boxes: [] }]
        .concat(mine.map(function(m) { return Object.assign({ own: true }, m) }))
        .concat(stock.map(function(l) { return { name: l.name, list: l.list, boxes: l.list.map(function(e) { if (e[0] === "visualizer") return [0, 0.84, 1, 0.16]; const s = sf.sizeOf(e); return [e[2] - s[0] / sf.ed.pw / 2, e[3] - s[1] / sf.ed.ph / 2, s[0] / sf.ed.pw, s[1] / sf.ed.ph] }) } }))
    function useLayout(l) {
        const out = ed.screen ? ed.screen.name : ""
        if (l.add) {
            const bx = []
            for (const k in book.wins) { const w = book.wins[k]; if (w && book.enabledOf(k)) bx.push([w.px / ed.pw, w.py / ed.ph, w.dispW / ed.pw, w.dispH / ed.ph]) }
            let n = mine.length + 1; while (mine.some(function(m) { return m.name === Tr.t("Mine") + " " + n })) n++
            keep([{ name: Tr.t("Mine") + " " + n, look: ed.look(ed.root), boxes: bx }].concat(mine).slice(0, 12)); Sfx.play("select"); return
        }
        ed.settle()
        if (l.look) { ed.stepTo(l.look); return }
        const o = { clock: {}, widgets: {} }
        for (const e of l.list) {
            const s = sizeOf(e), g = { enabled: true, output: out }
            if (e[0] !== "visualizer") { g.x = Math.round(Math.max(0, e[2] * ed.pw - s[0] / 2)); g.y = Math.round(Math.max(0, e[3] * ed.ph - s[1] / 2)); g.scale = e[4] }
            if (e[1] !== "") g.style = e[1]
            if (e[0] === "clock") o.clock = g; else o.widgets[e[0]] = g
        }
        ed.stepTo(JSON.stringify(o))
    }
}
