import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// The emoji menu (SUPER + .): every emoji in one grid, kind after kind, with the ones you use first. Type to search
// (English and Polish), arrows to move, Tab for the next kind, Enter puts it where you were typing, Shift + Enter keeps
// the menu open for one more. The colour of the hands and faces is picked at the bottom.
PanelWindow {
    id: ep
    screen: Mon.screen
    property bool open: false
    property real t: 0
    Behavior on t { NumberAnimation { duration: Look.ms(ep.open ? 420 : 170); easing.type: Easing.OutCubic } }
    onOpenChanged: { t = open ? 1 : 0; if (open) { find.text = ""; q = ""; build(); list.positionViewAtBeginning(); sel = 0; focusT.restart() } }
    NPal { id: pal; theme: "shell"; alpha: Look.panel; cardAlpha: Look.tiles }
    Trigger { name: "emoji-open"; fresh: true; onFired: function(o) { const w = o.split(" ")[1] || "toggle"; ep.open = w === "open" ? true : w === "close" ? false : !ep.open; if (ep.open) Sfx.play("click") } }
    Timer { id: focusT; interval: 40; onTriggered: find.forceActiveFocus() }

    // ---------- the emoji ----------
    property var all: []                   // [emoji, name, kind, more words, Polish name, takes a skin colour]
    property var recent: []
    property int tone: 0
    readonly property string conf: Quickshell.env("HOME") + "/.config/rice/emoji.json"
    FileView { path: Quickshell.shellPath("emoji.json"); printErrors: false; onLoaded: { try { ep.all = JSON.parse(text()) } catch (e) { ep.all = [] } ep.build() } }
    FileView { id: mem; path: ep.conf; printErrors: false; atomicWrites: true
        onLoaded: { try { const j = JSON.parse(text()); ep.recent = (j.recent || []).slice(0, 20); ep.tone = Math.max(0, Math.min(5, Number(j.tone) || 0)) } catch (e) { } ep.build() } }
    function keep() { mem.setText(JSON.stringify({ recent: recent, tone: tone }) + "\n") }
    readonly property var kinds: [
        { k: "Recent", s: "schedule" }, { k: "Smileys", s: "sentiment_satisfied" }, { k: "People", s: "waving_hand" }, { k: "Animals and nature", s: "pets" },
        { k: "Food", s: "restaurant" }, { k: "Travel", s: "directions_car" }, { k: "Activities", s: "sports_soccer" },
        { k: "Objects", s: "lightbulb" }, { k: "Symbols", s: "favorite" }, { k: "Flags", s: "flag" }]
    readonly property int cols: 10
    property var rows: []                  // { h: a title } or { e: [up to ten], at: the number of the first one }
    property var flat: []                  // every one that is shown, in order
    property var starts: ({})              // kind -> its row
    property string q: ""
    property int sel: 0
    readonly property var cur: flat[sel] || null
    function nameOf(e) { const n = Tr.lang === "pl" && e[4] ? e[4] : e[1]; return n.charAt(0).toUpperCase() + n.slice(1) }
    readonly property var people: ({ 0x1F468: 1, 0x1F469: 1, 0x1F9D1: 1 })
    // the skin colour goes after the person (after both, when there are two)
    function toned(e) {
        if (tone === 0 || !e[5]) return e[0]
        const c = Array.from(e[0]); let o = ""
        for (let i = 0; i < c.length; i++) {
            const n = c[i].codePointAt(0), here = i === 0 || people[n]
            if (n === 0xFE0F && i === 1) continue
            o += c[i]; if (here) o += String.fromCodePoint(0x1F3FA + tone)
        }
        return o
    }
    function put(o, f, title, l, st) {
        if (l.length === 0) return
        st[title] = o.length
        o.push({ h: title })
        for (let i = 0; i < l.length; i += cols) o.push({ e: l.slice(i, i + cols), at: f.length + i })
        for (const x of l) f.push(x)
    }
    function build() {
        const o = [], f = [], st = {}
        const s = q.toLowerCase()
        if (s === "") {
            const by = {}, map = {}
            for (const e of all) { (by[e[2]] = by[e[2]] || []).push(e); map[e[0]] = e }
            put(o, f, "Recent", recent.map(function(r) { return map[r] }).filter(function(x) { return x !== undefined }), st)
            for (const k of kinds) if (by[k.k]) put(o, f, k.k, by[k.k], st)
        } else {
            const w = s.split(/\s+/).filter(function(x) { return x !== "" }), hit = []
            for (let i = 0; i < all.length; i++) {
                const e = all[i], n = (e[1] + " " + e[4]).toLowerCase(), h = " " + n + " " + e[3]
                let sc = 0
                for (const x of w) { const a = h.indexOf(" " + x), b = a < 0 ? h.indexOf(x) : a; if (b < 0) { sc = -1; break } sc += (a >= 0 ? 10 : 2) + (n.indexOf(x) === 0 ? 20 : 0) + (n === x || e[4] === x ? 40 : 0) + (recent.indexOf(e[0]) >= 0 ? 8 : 0) }
                if (sc > 0) hit.push([sc - i * 0.0001, e])
            }
            hit.sort(function(a, b) { return b[0] - a[0] })
            put(o, f, "Found", hit.slice(0, 200).map(function(x) { return x[1] }), st)
        }
        flat = f; rows = o; starts = st
        if (sel >= f.length) sel = Math.max(0, f.length - 1)
    }
    function rowOf(i) { for (let r = 0; r < rows.length; r++) if (rows[r].e && i >= rows[r].at && i < rows[r].at + rows[r].e.length) return r; return 0 }
    function move(d) {
        if (flat.length === 0) return
        let n = sel + d
        if (Math.abs(d) === cols) {
            // up and down go to the row above or below, whatever its length
            let r = rowOf(sel); const c = sel - rows[r].at
            r += d > 0 ? 1 : -1
            while (r >= 0 && r < rows.length && !rows[r].e) r += d > 0 ? 1 : -1
            if (r < 0 || r >= rows.length) return
            n = rows[r].at + Math.min(c, rows[r].e.length - 1)
        }
        sel = Math.max(0, Math.min(flat.length - 1, n)); show()
    }
    function show() { const r = rowOf(sel); list.positionViewAtIndex(r > 0 && !rows[r - 1].e ? r - 1 : r, ListView.Contain) }
    readonly property string kind: {
        if (q !== "") return ""
        let k = ""
        const top = list.indexAt(10, list.contentY + 60)
        for (const x of kinds) if (starts[x.k] !== undefined && starts[x.k] <= Math.max(0, top)) k = x.k
        return k
    }
    function jump(k) { if (starts[k] === undefined) return; q = ""; find.text = ""; glide.stop(); const from = list.contentY; list.positionViewAtIndex(starts[k], ListView.Beginning); const to = list.contentY; list.contentY = from; glide.from = from; glide.to = to; glide.restart(); sel = rows[starts[k] + 1].at }
    NumberAnimation { id: glide; target: list; property: "contentY"; duration: 420; easing.type: Easing.OutCubic }
    function use(e, stay) {
        if (!e) return
        const s = toned(e)
        recent = [e[0]].concat(recent.filter(function(x) { return x !== e[0] })).slice(0, 20); keep()
        if (stay) { said = s; saidT.restart(); batch += s; Quickshell.execDetached(["wl-copy", "--", batch]); return }
        const all = batch + s; batch = ""; open = false
        Quickshell.execDetached(["bash", "-c", "printf %s \"$1\" | wl-copy; command -v wtype >/dev/null 2>&1 && { sleep 0.4; wtype -s 120 -- \"$1\"; }", "_", all])
    }
    property string batch: ""              // Shift + Enter: a few, one after another
    property string said: ""
    Timer { id: saidT; interval: 900; onTriggered: ep.said = "" }

    visible: open || t > 0.01
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-emoji"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    NiriBlur { win: ep; items: [card] }
    MouseArea { anchors.fill: parent; onClicked: ep.open = false }

    Shadow { anchors.fill: card; radius: Look.sq ? 0 : (card.radius); opacity: card.opacity; on: Look.shadows }
    Rectangle {
        id: card
        Frame { }
        readonly property real cell: 50
        width: ep.cols * cell + 40; height: Math.min(ep.height - 80, 600)
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (1 - ep.t) * 34
        radius: Look.sq ? 0 : Look.rk * (30)
        color: pal.surface; border.width: 1; border.color: pal.line
        Fog { under: parent }
        Skin { r: parent.radius }
        opacity: Math.min(1, ep.t * 1.4)
        scale: 0.94 + 0.06 * ep.t
        MouseArea { anchors.fill: parent }

        // ---------- search ----------
        Rectangle {
            id: box
            x: 20; y: 20; width: parent.width - 40; height: 48; radius: Look.sq ? 0 : Look.rk * (find.text !== "" ? 16 : 24)
            Behavior on radius { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            color: pal.card; border.width: 2; border.color: find.text !== "" ? pal.primary : "transparent"
            Behavior on border.color { ColorAnimation { duration: 180 } }
            MIcon { x: 16; anchors.verticalCenter: parent.verticalCenter; size: 20; name: "search"; glyph: String.fromCodePoint(0xF0349); color: find.text !== "" ? pal.primary : pal.dim }
            TextInput {
                id: find
                x: 48; width: parent.width - 130; anchors.verticalCenter: parent.verticalCenter; clip: true
                color: pal.fg; selectionColor: pal.primary; selectedTextColor: pal.inkPrimary; font.family: Fonts.main; font.pixelSize: 15
                onTextChanged: { ep.q = text.trim(); ep.sel = 0; ep.build(); list.positionViewAtBeginning() }
                Keys.onPressed: function(e) {
                    if (e.key === Qt.Key_Escape) { if (text !== "") text = ""; else ep.open = false }
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) ep.use(ep.cur, (e.modifiers & Qt.ShiftModifier) !== 0)
                    else if (e.key === Qt.Key_Down) ep.move(ep.cols)
                    else if (e.key === Qt.Key_Up) ep.move(-ep.cols)
                    else if (e.key === Qt.Key_Left && (text === "" || cursorPosition === text.length)) ep.move(-1)
                    else if (e.key === Qt.Key_Right && cursorPosition === text.length) ep.move(1)
                    else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) {
                        const l = ep.kinds.filter(function(k) { return ep.starts[k.k] !== undefined })
                        let i = 0; for (let k = 0; k < l.length; k++) if (l[k].k === ep.kind) i = k
                        if (l.length) ep.jump(l[(i + (e.key === Qt.Key_Tab ? 1 : l.length - 1)) % l.length].k)
                    } else return
                    e.accepted = true
                }
                Text { visible: find.text === ""; text: Tr.t("Search emoji: heart, kot, fire ..."); color: pal.dim; font: find.font }
            }
            Text { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; text: ep.flat.length; color: pal.dim; font.family: Fonts.numbers; font.pixelSize: 12 }
        }

        // ---------- the kinds: one pill slides to where you are ----------
        Item {
            id: tabs
            x: 20; y: 80; width: parent.width - 40; height: 40
            readonly property real tw: width / ep.kinds.length
            readonly property int at: { for (let i = 0; i < ep.kinds.length; i++) if (ep.kinds[i].k === ep.kind) return i; return -1 }
            Rectangle {
                visible: opacity > 0.01; opacity: tabs.at >= 0 ? 1 : 0
                x: Math.max(0, tabs.at) * tabs.tw + (tabs.tw - width) / 2; width: 42; height: 34; y: 3; radius: Look.sq ? 0 : Look.rk * 17; color: pal.container
                Behavior on x { NumberAnimation { duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
                Behavior on opacity { NumberAnimation { duration: 160 } }
            }
            Repeater {
                model: ep.kinds
                Item {
                    id: tb
                    required property var modelData
                    required property int index
                    readonly property bool have: ep.starts[modelData.k] !== undefined || ep.q !== ""
                    x: index * tabs.tw; width: tabs.tw; height: 40; opacity: have ? 1 : 0.3
                    MIcon { anchors.centerIn: parent; size: 20; name: tb.modelData.s; glyph: "•"; filled: tabs.at === tb.index; color: tabs.at === tb.index ? pal.inkContainer : (tm.containsMouse ? pal.fg : pal.dim)
                        scale: tm.pressed ? 0.85 : 1; Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } } }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { find.text = ""; ep.jump(tb.modelData.k) } }
                }
            }
        }

        // ---------- the grid ----------
        ListView {
            id: list
            SmoothWheel { flick: list }
            x: 20; y: 128; width: parent.width - 40; height: parent.height - y - 72
            clip: true; boundsBehavior: Flickable.StopAtBounds
            model: ep.rows
            cacheBuffer: 300
            reuseItems: false
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                width: list.width; height: modelData.h !== undefined ? 34 : card.cell
                Text { visible: row.modelData.h !== undefined; x: 6; anchors.bottom: parent.bottom; anchors.bottomMargin: 7; text: row.modelData.h !== undefined ? Tr.t(row.modelData.h) : ""
                    color: pal.primary; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold }
                Repeater {
                    model: row.modelData.e || []
                    Item {
                        id: cell
                        required property var modelData
                        required property int index
                        readonly property bool on: row.modelData.at + index === ep.sel
                        x: index * card.cell; width: card.cell; height: card.cell
                        Rectangle { anchors.fill: parent; anchors.margins: 2; radius: Look.sq ? 0 : Look.rk * (cell.on ? 15 : 23); color: pal.container; border.width: cell.on ? 2 : 0; border.color: pal.primary
                            visible: opacity > 0.01; opacity: cell.on ? 1 : 0; scale: cell.on ? 1 : 0.7
                            Behavior on opacity { NumberAnimation { duration: 130 } }
                            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
                            Behavior on radius { NumberAnimation { duration: 240 } } }
                        Text { anchors.centerIn: parent; text: ep.toned(cell.modelData); font.pixelSize: 27; font.family: "Noto Color Emoji"
                            scale: cm.pressed ? 0.8 : (cell.on ? 1.12 : 1); Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } } }
                        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onPositionChanged: ep.sel = row.modelData.at + cell.index
                            onClicked: function(m) { ep.sel = row.modelData.at + cell.index; ep.use(cell.modelData, (m.modifiers & Qt.ShiftModifier) !== 0) } }
                    }
                }
            }
        }
        Column {
            anchors.centerIn: list; spacing: 6; visible: ep.flat.length === 0 && ep.q !== ""
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "🫥"; font.pixelSize: 40; font.family: "Noto Color Emoji" }
            Text { text: Tr.t("Nothing found"); color: pal.dim; font.family: Fonts.main; font.pixelSize: 13 }
        }

        // ---------- which one, and the skin colour ----------
        Rectangle { x: 20; anchors.bottom: foot.top; width: parent.width - 40; height: 1; color: pal.line }
        Item {
            id: foot
            x: 20; width: parent.width - 40; height: 64; anchors.bottom: parent.bottom
            Text { id: big; anchors.verticalCenter: parent.verticalCenter; width: 46; text: ep.said !== "" ? "✅" : ep.cur ? ep.toned(ep.cur) : ""; font.pixelSize: 34; font.family: "Noto Color Emoji"
                onTextChanged: bigPop.restart()
                NumberAnimation { id: bigPop; target: big; property: "scale"; from: 0.8; to: 1; duration: 260; easing.type: Easing.OutBack } }
            Column {
                x: 58; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 58 - tones.width - 14
                Text { width: parent.width; elide: Text.ElideRight; text: ep.cur ? ep.nameOf(ep.cur) : ""; color: pal.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.Medium }
                Text { width: parent.width; elide: Text.ElideRight; text: ep.batch !== "" ? ep.batch : Tr.t("Enter types it, Shift + Enter for more"); color: pal.dim; font.family: Fonts.main; font.pixelSize: 11 }
            }
            Row {
                id: tones
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                Repeater {
                    model: ["#FFCC22", "#F7DECE", "#F3D2A2", "#D5AB88", "#AF7E57", "#7C533E"]
                    Item { id: tn; required property string modelData; required property int index; width: 24; height: 30
                        Rectangle { anchors.centerIn: parent; width: ep.tone === tn.index ? 20 : 14; height: width; radius: Look.sq ? 0 : Look.rk * (ep.tone === tn.index ? 7 : 7); color: tn.modelData
                            border.width: ep.tone === tn.index ? 2 : 0; border.color: pal.fg
                            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutBack } } }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { ep.tone = tn.index; ep.keep() } } }
                }
            }
        }
    }
}
