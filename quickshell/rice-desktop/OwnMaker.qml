import Quickshell
import Quickshell.Io
import QtQuick
import "Own.js" as Own

// V10, Edit mode > Your own widget: a sheet on which you lay letters, the time, emojis, signs, shapes, pictures and numbers of your
// computer. Drag a piece; its corner makes it bigger, the knob above turns it (it holds at 0, 90, 180); Mirror and Upside down flip it.
// What it is made of is kept in desktop.json ("make"); OwnWidget.qml draws it.
FocusScope {
    id: mk
    required property var book                 // shell.qml: wc, setOpt
    required property var pal                  // the editor's colors
    property string wid: ""
    signal done(bool kept)
    property real t: 0
    opacity: t
    Component.onCompleted: { load(); t = 1; forceActiveFocus() }
    Behavior on t { NumberAnimation { duration: Look.ms(260); easing.type: Easing.OutCubic } }

    // ---------- the design ----------
    property var d: Own.START
    property int at: -1                          // the piece you hold
    property bool blank: false                   // a new one: whatever had this name before does not count
    property bool paper: true                    // on the right: the widget itself, or the piece you hold
    onAtChanged: paper = at < 0
    readonly property var e: at >= 0 && at < d.el.length ? d.el[at] : null
    property var past: []
    property var ahead: []
    function copy(o) { return JSON.parse(JSON.stringify(o)) }
    function load() { d = copy(blank ? Own.START : Own.read(book.wc(wid).make)); past = []; ahead = []; at = -1 }
    function keep() { const l = past.slice(-60); l.push(JSON.stringify(d)); past = l; ahead = [] }
    function undo() { if (!past.length) return; const l = past.slice(), n = ahead.slice(); n.push(JSON.stringify(d)); d = JSON.parse(l.pop()); past = l; ahead = n; if (at >= d.el.length) at = -1 }
    function redo() { if (!ahead.length) return; const l = ahead.slice(), n = past.slice(); n.push(JSON.stringify(d)); d = JSON.parse(l.pop()); ahead = l; past = n; if (at >= d.el.length) at = -1 }
    // change the piece you hold. live: in the middle of a drag (the step before it is kept already)
    function put(o, live) { if (!e) return; if (!live) keep(); const n = Object.assign({}, d); n.el = d.el.slice(); n.el[at] = Object.assign({}, n.el[at], o); d = n }
    function sheet(o, live) { if (!live) keep(); d = Object.assign({}, d, o) }
    function add(o) {
        if (d.el.length >= Own.MAX) return
        keep(); Sfx.play("select")
        const k = Math.min(d.w, d.h), n = Object.assign({}, d), base = { x: Math.round(d.w / 2), y: Math.round(d.h / 2), s: Math.round(k * 0.3), c: "fg" }
        n.el = d.el.concat([Object.assign(base, o)]); d = n; at = n.el.length - 1
    }
    function kill() { if (!e) return; keep(); Sfx.play("remove"); const n = Object.assign({}, d); n.el = d.el.filter(function(x, i) { return i !== mk.at }); at = -1; d = n }
    function twin() { if (!e || d.el.length >= Own.MAX) return; keep(); const n = Object.assign({}, d), c = copy(e); c.x = Math.min(d.w, c.x + 16); c.y = Math.min(d.h, c.y + 16); n.el = d.el.concat([c]); d = n; at = n.el.length - 1 }
    function lift(by) { if (!e) return; const j = at + by; if (j < 0 || j >= d.el.length) return; keep(); const n = Object.assign({}, d), l = d.el.slice(), x = l[at]; l[at] = l[j]; l[j] = x; n.el = l; d = n; at = j }
    function save() { Sfx.play("done"); book.setOpt(wid, "make", JSON.stringify(d)); mk.done(true) }
    readonly property var news: [["text", "title", "Text", { v: "Hello" }], ["time", "schedule", "Time", { v: "HH:mm", b: true }], ["date", "calendar_month", "Date", { v: "dddd", s: 26 }], ["emoji", "mood", "Emoji", { v: "😎" }],
        ["icon", "star", "Sign", { v: "favorite", c: "acc" }], ["shape", "interests", "Shape", { v: "cookie", c: "acc" }], ["photo", "image", "Picture", { v: "", f: "cookie" }], ["data", "123", "Number", { v: "cpu", b: true }],
        ["ring", "donut_large", "Ring", { v: "cpu", c: "acc" }], ["bar", "horizontal_rule", "Line", { v: "day", c: "acc", s: 40 }]]
    readonly property var names: ({ battery: "Battery", cpu: "CPU", ram: "RAM", gpu: "GPU", heat: "Heat", temp: "Temperature", sky: "Weather", volume: "Volume", song: "Song", artist: "Artist", up: "Uptime", day: "The day" })

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: { mk.at = -1; mk.paper = true; mk.forceActiveFocus() } onWheel: {} }
    Rectangle { anchors.fill: parent; color: Qt.darker(mk.pal.surface, Look.light ? 1.06 : 1.25) }
    WPal { id: wp; k: 1; wall: Look.light ? 0.9 : 0.1 }

    Keys.onPressed: function(k) {
        const c = (k.modifiers & Qt.ControlModifier) !== 0, n = (k.modifiers & Qt.ShiftModifier) ? 10 : 1
        k.accepted = true
        if (c && k.key === Qt.Key_Z) { if (k.modifiers & Qt.ShiftModifier) mk.redo(); else mk.undo() }
        else if (c && k.key === Qt.Key_Y) mk.redo()
        else if (c && k.key === Qt.Key_D) mk.twin()
        else if (c && k.key === Qt.Key_S) mk.save()
        else if (k.key === Qt.Key_Escape) { if (mk.at >= 0) mk.at = -1; else if (!mk.paper) mk.paper = true; else mk.done(false) }
        else if (mk.e && (k.key === Qt.Key_Delete || k.key === Qt.Key_Backspace)) mk.kill()
        else if (mk.e && k.key === Qt.Key_Left) mk.put({ x: mk.e.x - n })
        else if (mk.e && k.key === Qt.Key_Right) mk.put({ x: mk.e.x + n })
        else if (mk.e && k.key === Qt.Key_Up) mk.put({ y: mk.e.y - n })
        else if (mk.e && k.key === Qt.Key_Down) mk.put({ y: mk.e.y + n })
        else if (k.key === Qt.Key_Tab && mk.d.el.length) mk.at = (mk.at + 1) % mk.d.el.length
    }

    // ---------- small parts ----------
    component Say: Text { color: mk.pal.fg; font.family: Fonts.main; font.pixelSize: 14; textFormat: Text.PlainText }
    component Head: Say { color: mk.pal.dim; font.pixelSize: 12; font.weight: Font.DemiBold }
    component Btn_: Rectangle { id: bb; property string sym: ""; property string text: ""; property bool on: false; property bool main: false; property bool can: true; property string tip: ""; signal hit()
        height: 44; width: text === "" ? 44 : br.implicitWidth + 34; radius: Look.sq ? 0 : Look.rk * (bm.pressed || on ? 14 : 22); opacity: can ? 1 : 0.4
        color: main || on ? mk.pal.primary : bm.containsMouse && can ? mk.pal.cardHi : mk.pal.card
        Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 150 } }
        Row { id: br; anchors.centerIn: parent; spacing: 8; MIcon { visible: bb.sym !== ""; anchors.verticalCenter: parent.verticalCenter; name: bb.sym; glyph: ""; size: 19; color: bb.main || bb.on ? mk.pal.inkPrimary : mk.pal.fg } Say { visible: bb.text !== ""; anchors.verticalCenter: parent.verticalCenter; text: bb.text; font.weight: Font.DemiBold; color: bb.main || bb.on ? mk.pal.inkPrimary : mk.pal.fg } }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (bb.can) { Sfx.play("click"); bb.hit() } }
        Rectangle { visible: bb.tip !== "" && bm.containsMouse; z: 9; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height + 6; width: bt.implicitWidth + 16; height: 26; radius: Look.sq ? 0 : Look.rk * 9; color: mk.pal.fg; Say { id: bt; anchors.centerIn: parent; text: bb.tip; font.pixelSize: 12; font.weight: Font.DemiBold; color: mk.pal.surface } } }
    component Chips: Flow { id: ch; property var of: []; property string cur: ""; property var say: function(x) { return x }; property var sym: null; signal chosen(string v); width: parent ? parent.width : 300; spacing: 6
        Repeater { model: ch.of; Rectangle { id: cp; required property string modelData; readonly property bool on: ch.cur === modelData; width: ch.sym ? 38 : ct.implicitWidth + 22; height: ch.sym ? 38 : 32; radius: Look.sq ? 0 : Look.rk * (on ? height / 2 : 10); color: on ? mk.pal.primary : cm.containsMouse ? mk.pal.cardHi : mk.pal.card
            Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
            Say { id: ct; visible: !ch.sym; anchors.centerIn: parent; text: ch.say(cp.modelData); font.pixelSize: 13; font.weight: Font.DemiBold; color: cp.on ? mk.pal.inkPrimary : mk.pal.fg }
            Loader { anchors.centerIn: parent; active: !!ch.sym; property string of: cp.modelData; property color ink: cp.on ? mk.pal.inkPrimary : mk.pal.fg; sourceComponent: ch.sym }
            MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); ch.chosen(cp.modelData) } } } } }
    component Slide: Item { id: sl; property string label: ""; property string unit: ""; property real lo: 0; property real hi: 100; property real value: 0; property var holds: []; property real shown: value; signal moved(real v); signal begun(); width: parent ? parent.width : 300; height: 54
        onValueChanged: if (!sm.pressed) shown = value
        Head { text: sl.label } Say { anchors.right: parent.right; text: Math.round(sl.shown) + sl.unit; font.pixelSize: 13; font.weight: Font.Bold }
        Item { id: tr; y: 24; width: parent.width; height: 26; readonly property real f: Math.max(0, Math.min(1, (sl.shown - sl.lo) / (sl.hi - sl.lo)))
            Rectangle { y: 7; width: Math.max(6, tr.f * tr.width - 6); height: 12; radius: Look.sq ? 0 : Look.rk * 6; color: mk.pal.primary } Rectangle { y: 7; x: tr.f * tr.width + 6; width: Math.max(0, tr.width - x); height: 12; radius: Look.sq ? 0 : Look.rk * 6; color: mk.pal.cardHi }
            Rectangle { x: tr.f * (tr.width - 5); width: 5; height: 26; radius: Look.sq ? 0 : Look.rk * 2.5; color: mk.pal.primary }
            MouseArea { id: sm; anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; preventStealing: true
                function to(x) { let v = sl.lo + (sl.hi - sl.lo) * Math.max(0, Math.min(1, (x - 4) / tr.width)); for (const h of sl.holds) if (Math.abs(v - h) < (sl.hi - sl.lo) * 0.018) v = h; sl.shown = Math.round(v); sl.moved(sl.shown) }
                onPressed: function(m) { sl.begun(); to(m.x) } onPositionChanged: function(m) { if (pressed) to(m.x) } } } }
    component Field: Rectangle { id: fd; property string value: ""; property string hint: ""; signal typed(string v); width: parent ? parent.width : 300; height: 44; radius: Look.sq ? 0 : Look.rk * (fi.activeFocus ? 22 : 14); color: fi.activeFocus ? mk.pal.cardHi : mk.pal.card; border.width: fi.activeFocus ? 2 : 0; border.color: mk.pal.primary
        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
        onValueChanged: if (fi.text !== value) fi.text = value
        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: fi.forceActiveFocus() }
        TextInput { id: fi; x: 16; width: parent.width - 32; anchors.verticalCenter: parent.verticalCenter; clip: true; maximumLength: 200; selectByMouse: true; color: mk.pal.fg; font.family: Fonts.main; font.pixelSize: 14; selectionColor: mk.pal.primary; selectedTextColor: mk.pal.inkPrimary
            Component.onCompleted: text = fd.value; onTextEdited: fd.typed(text); Keys.onEscapePressed: mk.forceActiveFocus(); Keys.onReturnPressed: mk.forceActiveFocus()
            Say { visible: fi.text === ""; text: fd.hint; color: mk.pal.dim } } }

    // ---------- the top ----------
    Say { x: 32; y: 20; text: Tr.t("Your own widget"); font.pixelSize: 26; font.weight: Font.Bold }
    Head { x: 34; y: 58; width: parent.width - 560; elide: Text.ElideRight; font.pixelSize: 13; font.weight: Font.Medium; text: Tr.t("Drag a piece  ·  the corner makes it bigger  ·  the knob turns it  ·  arrows nudge  ·  Delete takes it away  ·  Ctrl+Z undoes") }
    Row { anchors.right: parent.right; anchors.rightMargin: 28; y: 22; spacing: 8
        Btn_ { sym: "undo"; can: mk.past.length > 0; onHit: mk.undo() } Btn_ { sym: "redo"; can: mk.ahead.length > 0; onHit: mk.redo() }
        Btn_ { sym: "close"; text: Tr.t("Cancel"); onHit: mk.done(false) } Btn_ { sym: "check"; text: Tr.t("Done"); main: true; onHit: mk.save() } }

    // ---------- left: what you can lay on it ----------
    readonly property real sideW: Math.min(310, width * 0.2)
    Rectangle { id: lp; x: 24; y: 96; width: mk.sideW; height: parent.height - 120; radius: Look.sq ? 0 : Look.rk * 30; color: mk.pal.surface; border.width: 1; border.color: mk.pal.line
        Flickable { id: lf; anchors.fill: parent; anchors.margins: 16; contentHeight: lc.height; clip: true; boundsBehavior: Flickable.StopAtBounds; SmoothWheel { flick: lf }
            Column { id: lc; width: parent.width; spacing: 10
                Head { text: Tr.t("Add") }
                Grid { id: ng; columns: 2; spacing: 8; width: parent.width
                    Repeater { model: mk.news; Rectangle { id: nw; required property var modelData; width: (ng.width - 8) / 2; height: 62; radius: Look.sq ? 0 : Look.rk * (nm.containsMouse ? 26 : 18); color: nm.containsMouse ? mk.pal.cardHi : mk.pal.card; Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                        MIcon { x: 13; anchors.verticalCenter: parent.verticalCenter; name: nw.modelData[1]; glyph: ""; size: 23; color: mk.pal.primary } Say { x: 44; width: parent.width - 50; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: Tr.t(nw.modelData[2]); font.pixelSize: 13; font.weight: Font.DemiBold }
                        MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { mk.add(Object.assign({ t: nw.modelData[0] }, nw.modelData[3])); mk.forceActiveFocus() } } } } }
                Head { text: Tr.t("Start from"); topPadding: 8 }
                Repeater { model: Own.TEMPLATES; Rectangle { id: tp; required property var modelData; width: lc.width; height: 104; radius: Look.sq ? 0 : Look.rk * 20; color: tm.containsMouse ? mk.pal.cardHi : mk.pal.card; clip: true
                    Item { x: 8; y: 8; width: 130; height: 88; OwnWidget { id: ot; make: tp.modelData[1]; pal: wp; running: mk.t > 0.5; width: natW; height: natH; anchors.centerIn: parent; scale: Math.min(130 / natW, 88 / natH) } }
                    Say { x: 150; width: parent.width - 156; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: Tr.t(tp.modelData[0]); font.weight: Font.DemiBold }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); mk.keep(); mk.at = -1; mk.d = mk.copy(tp.modelData[1]) } } } } } } }

    // ---------- the sheet ----------
    Item { id: mid; x: lp.x + lp.width + 24; y: 96; width: rp.x - 24 - x; height: parent.height - 120
        readonly property real k: Math.min((width - 120) / Math.max(80, mk.d.w), (height - 120) / Math.max(60, mk.d.h), 2.6)
        // dots, to see where you are
        Canvas { anchors.fill: parent; property color c: Qt.alpha(mk.pal.fg, 0.1); onCChanged: requestPaint(); onWidthChanged: requestPaint(); onHeightChanged: requestPaint(); onPaint: { const x = getContext("2d"); x.reset(); x.fillStyle = Qt.rgba(c.r, c.g, c.b, c.a); for (let i = 14; i < width; i += 28) for (let j = 14; j < height; j += 28) { x.beginPath(); x.arc(i, j, 1.4, 0, 7); x.fill() } } }
        Item { id: sh; width: mk.d.w; height: mk.d.h; anchors.centerIn: parent; scale: mid.k
            Rectangle { anchors.fill: parent; anchors.margins: -1 / mid.k; color: "transparent"; border.width: 1 / mid.k; border.color: Qt.alpha(mk.pal.fg, 0.25); radius: face.round }
            OwnWidget { id: face; anchors.fill: parent; make: mk.d; pal: wp; bare: true; running: mk.t > 0.5 }
            // the lines a piece caught on
            Rectangle { visible: sh.gx >= 0; x: sh.gx; y: -20; width: 1.5 / mid.k; height: sh.height + 40; color: mk.pal.primary } Rectangle { visible: sh.gy >= 0; y: sh.gy; x: -20; height: 1.5 / mid.k; width: sh.width + 40; color: mk.pal.primary }
            property real gx: -1
            property real gy: -1
            Repeater { model: mk.d.el.length
                OwnPiece { id: pc; required property int index; e: mk.d.el[index] || ({}); pal: wp; live: false; now: face.now
                    Rectangle { visible: pm.containsMouse && mk.at !== pc.index; anchors.fill: parent; anchors.margins: -3 / mid.k; color: "transparent"; border.width: 1.5 / mid.k; border.color: Qt.alpha(mk.pal.primary, 0.5); radius: 6 / mid.k }
                    MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property real ox: 0; property real oy: 0; property bool moved: false
                        onPressed: function(m) { mk.forceActiveFocus(); mk.at = pc.index; mk.paper = false; const q = mapToItem(sh, m.x, m.y); ox = q.x - pc.e.x; oy = q.y - pc.e.y; moved = false }
                        onPositionChanged: function(m) { if (!pressed) return; const q = mapToItem(sh, m.x, m.y); let x = q.x - ox, y = q.y - oy; if (!moved) { if (Math.abs(x - pc.e.x) + Math.abs(y - pc.e.y) < 2) return; moved = true; mk.keep() }
                            sh.gx = sh.gy = -1
                            if (!(m.modifiers & Qt.AltModifier)) { const hold = 5 / mid.k * 1.4, xs = [mk.d.w / 2], ys = [mk.d.h / 2]; mk.d.el.forEach(function(o, i) { if (i !== mk.at) { xs.push(o.x); ys.push(o.y) } }); for (const v of xs) if (Math.abs(x - v) < hold) { x = v; sh.gx = v; break } for (const v of ys) if (Math.abs(y - v) < hold) { y = v; sh.gy = v; break } }
                            mk.put({ x: Math.round(Math.max(-40, Math.min(mk.d.w + 40, x))), y: Math.round(Math.max(-40, Math.min(mk.d.h + 40, y))) }, true) }
                        onReleased: { sh.gx = sh.gy = -1 }
                        onWheel: function(w) { if (mk.at !== pc.index) return; mk.put({ s: Math.round(Math.max(6, Math.min(600, pc.e.s * (w.angleDelta.y > 0 ? 1.06 : 0.944)))) }) } } } }
            // the frame of the one you hold
            Item { id: fm; readonly property var it: mk.e; visible: it !== null; x: it ? it.x : 0; y: it ? it.y : 0; rotation: it ? it.r || 0 : 0
                property real hw: 40; property real hh: 20
                readonly property var of: { mk.d; const r = sh.children; for (let i = 0; i < r.length; i++) if (r[i].index === mk.at && r[i].e !== undefined) return r[i]; return null }
                Binding { target: fm; property: "hw"; value: fm.of ? fm.of.width / 2 + 5 / mid.k : 40 } Binding { target: fm; property: "hh"; value: fm.of ? fm.of.height / 2 + 5 / mid.k : 20 }
                Rectangle { x: -fm.hw; y: -fm.hh; width: 2 * fm.hw; height: 2 * fm.hh; color: "transparent"; border.width: 2 / mid.k; border.color: mk.pal.primary; radius: 8 / mid.k }
                Rectangle { y: -fm.hh - 22 / mid.k; x: -1 / mid.k; width: 2 / mid.k; height: 22 / mid.k; color: mk.pal.primary }
                component Knob: Rectangle { width: 18 / mid.k; height: width; radius: Look.sq ? 0 : Look.rk * width / 2; color: mk.pal.fg; border.width: 2.5 / mid.k; border.color: mk.pal.primary }
                Knob { id: kr; x: -width / 2; y: -fm.hh - 22 / mid.k - height; MouseArea { anchors.fill: parent; anchors.margins: -8 / mid.k; cursorShape: Qt.PointingHandCursor; preventStealing: true; onPressed: mk.keep()
                    onPositionChanged: function(m) { if (!pressed) return; const q = mapToItem(sh, m.x, m.y); let a = Math.atan2(q.x - mk.e.x, -(q.y - mk.e.y)) * 180 / Math.PI; for (const h of [-180, -90, 0, 90, 180]) if (Math.abs(a - h) < 5) a = h; mk.put({ r: Math.round(a) }, true) } } }
                Knob { x: fm.hw - width / 2; y: fm.hh - height / 2; MouseArea { anchors.fill: parent; anchors.margins: -8 / mid.k; cursorShape: Qt.SizeFDiagCursor; preventStealing: true; property real d0: 1; property real s0: 1
                    function far(m) { const q = mapToItem(sh, m.x, m.y); return Math.max(4, Math.hypot(q.x - mk.e.x, q.y - mk.e.y)) } onPressed: function(m) { mk.keep(); d0 = far(m); s0 = mk.e.s }
                    onPositionChanged: function(m) { if (pressed) mk.put({ s: Math.round(Math.max(6, Math.min(600, s0 * far(m) / d0))) }, true) } } } }
            // the sheet's own corner
            Rectangle { visible: mk.paper; x: sh.width - width / 2; y: sh.height - height / 2; width: 20 / mid.k; height: width; radius: Look.sq ? 0 : Look.rk * width / 2; color: mk.pal.primary; border.width: 3 / mid.k; border.color: mk.pal.fg
                MouseArea { anchors.fill: parent; anchors.margins: -8 / mid.k; cursorShape: Qt.SizeFDiagCursor; preventStealing: true; property real gx0; property real gy0; property real w0; property real h0; property real k0
                    onPressed: function(m) { mk.keep(); const q = mapToItem(mid, m.x, m.y); gx0 = q.x; gy0 = q.y; w0 = mk.d.w; h0 = mk.d.h; k0 = mid.k }
                    onPositionChanged: function(m) { if (!pressed) return; const q = mapToItem(mid, m.x, m.y); mk.sheet({ w: Math.round(Math.max(60, Math.min(900, w0 + 2 * (q.x - gx0) / k0))), h: Math.round(Math.max(40, Math.min(700, h0 + 2 * (q.y - gy0) / k0))) }, true) } } } }
        Head { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; text: mk.d.w + " × " + mk.d.h } }

    // ---------- right: the piece you hold, or the sheet ----------
    Component { id: cSym; MIcon { name: parent ? parent.of : ""; glyph: ""; size: 20; color: parent ? parent.ink : "#fff" } }
    Component { id: cEmo; Text { text: parent ? parent.of : ""; font.family: "Noto Color Emoji"; font.pixelSize: 21 } }
    Component { id: cBlob; Blob { width: 24; height: 24; keepShape: true; kind: parent ? parent.of : "circle"; color: parent ? parent.ink : "#fff" } }
    Component { id: cCol; Rectangle { width: 24; height: 24; radius: Look.sq ? 0 : Look.rk * 12; border.width: 1; border.color: Qt.alpha(mk.pal.fg, 0.3); color: parent && parent.of === "" ? "transparent" : Own.shade(parent ? parent.of : "fg", wp); MIcon { visible: parent.parent !== null && parent.parent.of === ""; anchors.centerIn: parent; name: "block"; glyph: ""; size: 18; color: mk.pal.fg } } }
    // your newest pictures (a window to choose a file would open behind Edit mode)
    property var pics: []
    Process { id: pick; running: (mk.d.bg === "photo" || mk.e !== null && mk.e.t === "photo") && mk.pics.length === 0
        command: ["bash", "-c", "p=$(xdg-user-dir PICTURES 2>/dev/null); [ -d \"$p\" ] && [ \"$p\" != \"$HOME\" ] || p=$HOME/Pictures; find -L \"$p\" \"$HOME/Downloads\" -maxdepth 3 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) -size -30M -printf '%T@\\t%p\\n' 2>/dev/null | sort -rn | head -36 | cut -f2-"]
        stdout: StdioCollector { onStreamFinished: mk.pics = text.trim().split("\n").filter(function(l) { return l !== "" }) } }
    component Pics: Grid { id: pg; property string cur: ""; property int most: 36; signal chosen(string v); columns: 4; spacing: 6; width: parent ? parent.width : 300; Repeater { model: pg.visible ? mk.pics.slice(0, pg.most) : []; RoundImage { required property string modelData; width: (pg.width - 18) / 4; height: width; cornerRadius: Look.sq ? 0 : 12; source: Own.file(modelData)
        Rectangle { visible: pg.cur === parent.modelData; anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 12; color: "transparent"; border.width: 3; border.color: mk.pal.primary }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); pg.chosen(parent.modelData) } } } } }
    component Inks: Column { id: ik; property string cur: ""; property bool none: false; signal chosen(string v); width: parent ? parent.width : 300; spacing: 8
        Chips { of: (ik.none ? [""] : []).concat(["acc", "acc2", "soft", "fg"], Own.FREE); cur: ik.cur; sym: cCol; onChosen: function(v) { ik.chosen(v) } }
        Field { value: ik.cur.charAt(0) === "#" ? ik.cur : ""; hint: "#ff8800"; onTyped: function(v) { if (/^#[0-9a-fA-F]{6}$/.test(v)) ik.chosen(v) } } }
    Rectangle { id: rp; anchors.right: parent.right; anchors.rightMargin: 24; y: 96; width: Math.min(360, parent.width * 0.235); height: parent.height - 120; radius: Look.sq ? 0 : Look.rk * 30; color: mk.pal.surface; border.width: 1; border.color: mk.pal.line
        MouseArea { anchors.fill: parent }
        // the widget itself (its background, its size) | the piece you hold: always both there
        Rectangle { id: sd; x: 14; y: 14; width: parent.width - 28; height: 48; radius: Look.sq ? 0 : Look.rk * 24; color: mk.pal.card
            Rectangle { x: mk.paper ? 4 : sd.width / 2; y: 4; width: sd.width / 2 - 4; height: 40; radius: Look.sq ? 0 : Look.rk * 20; color: mk.pal.primary; Behavior on x { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } }
            Repeater { model: [["widgets", "Widget"], ["interests", "Piece"]]; Item { id: sg; required property var modelData; required property int index; readonly property bool on: mk.paper === (index === 0); x: index * sd.width / 2; width: sd.width / 2; height: 48; opacity: index === 0 || mk.d.el.length ? 1 : 0.4
                Row { anchors.centerIn: parent; spacing: 8; MIcon { anchors.verticalCenter: parent.verticalCenter; name: sg.modelData[0]; glyph: ""; size: 18; color: sg.on ? mk.pal.inkPrimary : mk.pal.fg } Say { anchors.verticalCenter: parent.verticalCenter; text: Tr.t(sg.modelData[1]); font.weight: Font.DemiBold; color: sg.on ? mk.pal.inkPrimary : mk.pal.fg } }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { if (sg.index === 1 && !mk.d.el.length) return; Sfx.play("click"); if (sg.index === 1 && mk.at < 0) mk.at = mk.d.el.length - 1; mk.paper = sg.index === 0 } } } } }
        Flickable { id: rf; anchors.fill: parent; anchors.margins: 18; anchors.topMargin: 78; contentHeight: rc.height; clip: true; boundsBehavior: Flickable.StopAtBounds; SmoothWheel { flick: rf }
            Column { id: rc; width: parent.width; spacing: 12
                // -- the widget itself
                Column { id: pw_; visible: mk.paper; width: parent.width; spacing: 12
                    readonly property string bg: mk.d.bg || "soft"
                    Head { text: Tr.t("Background") }
                    Chips { of: Own.BACKS; cur: pw_.bg; say: function(v) { return Tr.t({ none: "None", card: "Card", soft: "Soft", accent: "Key color", fade: "Fade", color: "Any color", photo: "Picture" }[v]) } onChosen: function(v) { const n = { bg: v }; if (v === "color" && !mk.d.bc) n.bc = "#6ea8ff"; mk.sheet(n) } }
                    Head { visible: pw_.bg === "color"; text: Tr.t("Color") }
                    Inks { visible: pw_.bg === "color"; cur: mk.d.bc || "acc"; onChosen: function(v) { mk.sheet({ bc: v }) } }
                    Head { visible: pw_.bg === "color"; text: Tr.t("Runs over into") }
                    Inks { visible: pw_.bg === "color"; none: true; cur: mk.d.bc2 || ""; onChosen: function(v) { mk.sheet({ bc2: v }) } }
                    Pics { visible: pw_.bg === "photo"; most: 16; cur: mk.d.bp || ""; onChosen: function(v) { mk.sheet({ bp: v }) } }
                    Field { visible: pw_.bg === "photo"; value: mk.d.bp || ""; hint: Tr.t("The path of a picture"); onTyped: function(v) { mk.sheet({ bp: v.replace(/^~/, Quickshell.env("HOME")) }) } }
                    Slide { visible: pw_.bg === "photo"; label: Tr.t("Darker"); unit: " %"; lo: 0; hi: 90; value: mk.d.bd || 0; onBegun: mk.keep(); onMoved: function(v) { mk.sheet({ bd: v }, true) } }
                    Slide { visible: pw_.bg !== "none"; label: Tr.t("Opacity"); unit: " %"; lo: 5; hi: 100; value: Math.round((mk.d.ba === undefined ? 1 : mk.d.ba) * 100); onBegun: mk.keep(); onMoved: function(v) { mk.sheet({ ba: v / 100 }, true) } }
                    Slide { visible: pw_.bg !== "none"; label: Tr.t("Corners"); lo: 0; hi: 200; value: mk.d.r || 0; onBegun: mk.keep(); onMoved: function(v) { mk.sheet({ r: v }, true) } }
                    Slide { visible: pw_.bg !== "none"; label: Tr.t("Edge"); unit: " px"; lo: 0; hi: 20; value: mk.d.bl || 0; onBegun: mk.keep(); onMoved: function(v) { mk.sheet({ bl: v }, true) } }
                    Inks { visible: pw_.bg !== "none" && (mk.d.bl || 0) > 0; cur: mk.d.bo || "acc"; onChosen: function(v) { mk.sheet({ bo: v }) } }
                    Slide { label: Tr.t("Width"); unit: " px"; lo: 60; hi: 900; value: mk.d.w; onBegun: mk.keep(); onMoved: function(v) { mk.sheet({ w: v }, true) } }
                    Slide { label: Tr.t("Height"); unit: " px"; lo: 40; hi: 700; value: mk.d.h; onBegun: mk.keep(); onMoved: function(v) { mk.sheet({ h: v }, true) } } }
                // -- a piece
                Column { visible: !mk.paper && mk.e !== null; width: parent.width; spacing: 12
                    readonly property string kind: mk.e ? mk.e.t : ""
                    id: pz
                    Row { spacing: 8; Btn_ { sym: "content_copy"; tip: Tr.t("One more"); onHit: mk.twin() } Btn_ { sym: "flip_to_front"; tip: Tr.t("To the front"); can: mk.at < mk.d.el.length - 1; onHit: mk.lift(1) } Btn_ { sym: "flip_to_back"; tip: Tr.t("To the back"); can: mk.at > 0; onHit: mk.lift(-1) } Btn_ { sym: "delete"; tip: Tr.t("Delete"); onHit: mk.kill() } }
                    Field { visible: pz.kind === "text" || pz.kind === "emoji"; value: visible && mk.e ? mk.e.v || "" : ""; hint: pz.kind === "emoji" ? Tr.t("Any emoji") : Tr.t("Your text"); onTyped: function(v) { mk.put({ v: v }) } }
                    Chips { visible: pz.kind === "time"; of: Own.TIMES; cur: mk.e ? mk.e.v || "" : ""; say: function(v) { return face.now.toLocaleTimeString(Tr.loc, v) } onChosen: function(v) { mk.put({ v: v }) } }
                    Chips { visible: pz.kind === "date"; of: Own.DATES; cur: mk.e ? mk.e.v || "" : ""; say: function(v) { return face.now.toLocaleDateString(Tr.loc, v) } onChosen: function(v) { mk.put({ v: v }) } }
                    Chips { visible: pz.kind === "data"; of: Own.DATA; cur: mk.e ? mk.e.v || "" : ""; say: function(v) { return Tr.t(mk.names[v]) } onChosen: function(v) { mk.put({ v: v }) } }
                    Chips { visible: pz.kind === "ring" || pz.kind === "bar"; of: Own.LEVELS; cur: mk.e ? mk.e.v || "" : ""; say: function(v) { return Tr.t(mk.names[v]) } onChosen: function(v) { mk.put({ v: v }) } }
                    Loader { width: parent.width; active: pz.kind === "emoji"; visible: active; sourceComponent: Chips { of: Own.EMOJI; cur: mk.e ? mk.e.v || "" : ""; sym: cEmo; onChosen: function(v) { mk.put({ v: v }) } } }
                    Loader { width: parent.width; active: pz.kind === "icon"; visible: active; sourceComponent: Chips { of: Own.ICONS; cur: mk.e ? mk.e.v || "" : ""; sym: cSym; onChosen: function(v) { mk.put({ v: v }) } } }
                    Loader { width: parent.width; active: pz.kind === "shape" || pz.kind === "photo"; visible: active; sourceComponent: Chips { of: Own.SHAPES; cur: mk.e ? (pz.kind === "photo" ? mk.e.f : mk.e.v) || "" : ""; sym: cBlob; onChosen: function(v) { mk.put(pz.kind === "photo" ? { f: v } : { v: v }) } } }
                    Field { visible: pz.kind === "photo"; value: visible && mk.e ? mk.e.v || "" : ""; hint: Tr.t("The path of a picture"); onTyped: function(v) { mk.put({ v: v.replace(/^~/, Quickshell.env("HOME")) }) } }
                    Pics { visible: pz.kind === "photo"; cur: mk.e ? mk.e.v || "" : ""; onChosen: function(v) { mk.put({ v: v }) } }
                    Slide { label: Tr.t("Size"); unit: " px"; lo: 6; hi: pz.kind === "shape" || pz.kind === "photo" || pz.kind === "ring" ? 600 : 300; value: mk.e ? mk.e.s : 40; onBegun: mk.keep(); onMoved: function(v) { mk.put({ s: v }, true) } }
                    Slide { visible: pz.kind === "shape" && ["circle", "square", "pill"].indexOf(mk.e ? mk.e.v : "") >= 0 || pz.kind === "bar"; label: Tr.t("How wide"); unit: " %"; lo: 25; hi: 600; holds: [100]; value: mk.e ? Math.round((mk.e.k || 1) * 100) : 100; onBegun: mk.keep(); onMoved: function(v) { mk.put({ k: v / 100 }, true) } }
                    Slide { label: Tr.t("Turned by"); unit: "°"; lo: -180; hi: 180; holds: [-180, -90, -45, 0, 45, 90, 180]; value: mk.e ? mk.e.r || 0 : 0; onBegun: mk.keep(); onMoved: function(v) { mk.put({ r: v }, true) } }
                    Flow { width: parent.width; spacing: 8; Btn_ { sym: "swap_horiz"; text: Tr.t("Mirror"); on: !!(mk.e && mk.e.m); onHit: mk.put({ m: !mk.e.m }) } Btn_ { sym: "swap_vert"; text: Tr.t("Upside down"); on: !!(mk.e && Math.abs(mk.e.r || 0) === 180); onHit: mk.put({ r: Math.abs(mk.e.r || 0) === 180 ? 0 : 180 }) }
                        Btn_ { visible: pz.kind === "shape"; sym: "sync"; text: Tr.t("Turns slowly"); on: !!(mk.e && mk.e.n); onHit: mk.put({ n: !mk.e.n }) } Btn_ { visible: ["text", "time", "date", "data"].indexOf(pz.kind) >= 0; sym: "format_bold"; text: Tr.t("Bold"); on: !!(mk.e && mk.e.b); onHit: mk.put({ b: !mk.e.b }) } }
                    Head { visible: pz.kind !== "emoji" && pz.kind !== "photo"; text: Tr.t("Color") }
                    Chips { visible: pz.kind !== "emoji" && pz.kind !== "photo"; of: Own.COLORS.concat(Own.FREE.slice(2)); cur: mk.e ? mk.e.c || "fg" : ""; sym: cCol; onChosen: function(v) { mk.put({ c: v }) } }
                    Field { visible: pz.kind !== "emoji" && pz.kind !== "photo"; value: mk.e && mk.e.c && mk.e.c.charAt(0) === "#" ? mk.e.c : ""; hint: "#ff8800"; onTyped: function(v) { if (/^#[0-9a-fA-F]{6}$/.test(v)) mk.put({ c: v }) } }
                    Head { visible: fcs.visible; text: Tr.t("Font") }
                    Chips { id: fcs; visible: ["text", "time", "date", "data"].indexOf(pz.kind) >= 0; readonly property var list: ["", Fonts.numbers, Fonts.mono, "Noto Serif", "Outfit", "Bebas Neue", "Orbitron", "Space Grotesk", "Unbounded", "Big Shoulders Display"]; of: list.filter(function(f, i) { return list.indexOf(f) === i && (f === "" || Qt.fontFamilies().indexOf(f) >= 0) }); cur: mk.e ? mk.e.f || "" : ""; say: function(v) { return v === "" ? Tr.t("Yours") : v } onChosen: function(v) { mk.put({ f: v }) } }
                    Slide { label: Tr.t("Opacity"); unit: " %"; lo: 5; hi: 100; value: mk.e ? Math.round((mk.e.a === undefined ? 1 : mk.e.a) * 100) : 100; onBegun: mk.keep(); onMoved: function(v) { mk.put({ a: v / 100 }, true) } } } } } }
}
