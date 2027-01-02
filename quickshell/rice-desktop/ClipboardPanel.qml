import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// The clipboard (SUPER + V, rice-clip open): everything you copied, newest first (cliphist keeps it), texts and
// pictures. It rises from the bottom of the screen; the entries come in one after another.
// V9.2.5: wide, with the chosen entry big next to the list: all of a text, a picture (and the words in it, which the search
// finds too), a color, a link. It opens at once: small pictures and words are made afterwards (rice-clip fill).
// Type to search, arrows to move, Enter puts the entry back (and pastes it into the window you were in, when
// Paste is on), Delete removes it, CTRL + P pins a text to the top, Tab goes through the kinds, CTRL + O opens a link,
// Esc closes. Settings > Desktop > Clipboard.
PanelWindow {
    screen: Mon.screen
    id: cb
    property bool open: false
    property real dockClearance: 0
    readonly property real bottomGap: Math.max(40, dockClearance + 26)
    property real t: 0
    Behavior on t { NumberAnimation { duration: Look.ms(cb.open ? 520 : 200); easing.type: Easing.Linear } }
    function ease(p) { return 1 - Math.pow(1 - Math.max(0, Math.min(1, p)), 4) }
    readonly property real et: ease(t)
    onOpenChanged: {
        t = open ? 1 : 0
        if (open) { query = ""; cur = 0; filter = "all"; armed = false; extra = ({}); listP.running = true; field.forceActiveFocus(); appear.restart() }
        else fillP.running = false
    }

    Trigger {
        name: "clip-open"; fresh: true
        onFired: function(o) {
            const w = o.trim().split(/\s+/)[1] || "toggle"
            cb.open = w === "open" ? true : (w === "close" ? false : !cb.open)
        }
    }

    NPal { id: pal; theme: "shell"; alpha: Look.panel; cardAlpha: Look.tiles }
    readonly property color fg: pal.fg
    readonly property color dim: pal.dim
    readonly property color acc: pal.primary
    readonly property color ink: pal.inkPrimary

    // ---------- the entries ----------
    property var items: []
    property var pins: []
    property bool ok: true
    property bool loaded: false
    Process {
        id: listP
        command: [Quickshell.env("HOME") + "/.local/bin/rice-clip", "list", "80"]
        stdout: StdioCollector { onStreamFinished: {
            try { const j = JSON.parse(text); cb.items = j.items || []; cb.pins = j.pins || []; cb.ok = j.ok !== false; if (j.todo > 0) fillP.running = true } catch (e) { cb.items = []; cb.ok = false }
            cb.loaded = true
        } }
    }
    // what is still missing comes in one by one: id -> { img, words }
    property var extra: ({})
    Process {
        id: fillP
        command: [Quickshell.env("HOME") + "/.local/bin/rice-clip", "fill", "80"]
        stdout: SplitParser { onRead: function(l) { try { const j = JSON.parse(l), e = Object.assign({}, cb.extra); e[j.id] = j; cb.extra = e } catch (x) { } } }
    }
    function pic(e) { return e ? (e.img || (extra[e.id] ? extra[e.id].img : "") || "") : "" }
    function words(e) { return e ? (e.words || (extra[e.id] ? extra[e.id].words : "") || "") : "" }
    // what a text is: a link, a color or just text
    function what(e) {
        if (!e) return ""
        if (e.kind === "image") return "image"
        const s = String(e.text).trim()
        if (/^(https?:\/\/|www\.)\S+$/.test(s)) return "link"
        if (/^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(s)) return "color"
        return "text"
    }
    function icon(w) { return ({ link: ["link", 0xF0337], color: ["palette", 0xF03D8], image: ["image", 0xF02E9], text: ["notes", 0xF09ED] })[w] || ["notes", 0xF09ED] }

    function run(a) { Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-clip"].concat(a)) }

    property string query: ""
    property string filter: "all"              // all | text | link | image | color | pin
    readonly property var filters: [{ k: "all", n: Tr.t("All"), i: "apps", g: 0xF003B }, { k: "text", n: Tr.t("Text"), i: "notes", g: 0xF09ED }, { k: "link", n: Tr.t("Links"), i: "link", g: 0xF0337 },
                                    { k: "color", n: Tr.t("Colors"), i: "palette", g: 0xF03D8 }, { k: "image", n: Tr.t("Pictures"), i: "image", g: 0xF02E9 }, { k: "pin", n: Tr.t("Pinned"), i: "keep", g: 0xF0403 }]
    readonly property var shown: {
        const q = query.toLowerCase()
        const o = []
        if (filter === "all" || filter === "pin")
            for (let i = 0; i < pins.length; i++) if (q === "" || pins[i].toLowerCase().indexOf(q) >= 0) o.push({ kind: "pin", text: pins[i] })
        if (filter !== "pin")
            for (let i = 0; i < items.length; i++) {
                const e = items[i]
                if (filter !== "all" && what(e) !== filter) continue
                if (q !== "" && (e.kind === "image" ? words(e) : e.text).toLowerCase().indexOf(q) < 0) continue
                o.push(e)
            }
        return o
    }
    property int cur: 0
    onShownChanged: if (cur >= shown.length) cur = Math.max(0, shown.length - 1)

    property var pendingCopy: null
    property int focusChecks: 0
    Timer {
        interval: 25
        repeat: true
        running: cb.pendingCopy !== null && !cb.open
        onTriggered: {
            const window = cb.contentItem.Window.window
            if (window && window.active && ++cb.focusChecks < 16) return
            const args = cb.pendingCopy
            cb.pendingCopy = null
            cb.run(args)
        }
    }

    function pick(i) {
        const e = shown[i]
        if (!e) return
        Sfx.play("click")
        focusChecks = 0
        pendingCopy = e.kind === "pin" ? ["copy-text", e.text] : ["copy", String(e.id)]
        open = false
    }
    function remove(i) {
        const e = shown[i]
        if (!e) return
        if (e.kind === "pin") { run(["unpin", e.text]); pins = pins.filter(function(p) { return p !== e.text }) }
        else { run(["delete", String(e.id)]); items = items.filter(function(x) { return x.id !== e.id }) }
    }
    function pin(i) {
        const e = shown[i]
        if (!e || e.kind !== "text") return
        run(["pin", String(e.id)])
        pinLater.restart()
    }
    Timer { id: pinLater; interval: 350; onTriggered: listP.running = true }
    function openIt(i) { const e = shown[i]; if (!e) return; const w = what(e); if (e.kind === "pin" ? w === "link" : (w === "link" || w === "image")) {
        if (e.kind === "pin") { const u = e.text.trim(); Quickshell.execDetached(["xdg-open", u.indexOf("www.") === 0 ? "https://" + u : u]) } else run(["open-it", String(e.id)])
        open = false } }

    // ---------- the chosen one, big ----------
    readonly property var now: shown[cur] || null
    readonly property string nowWhat: what(now)
    property var full: ({ id: -1, text: "" })
    onNowChanged: fullT.restart()
    Timer { id: fullT; interval: 90; onTriggered: {
        const e = cb.now
        if (!e || !cb.open) return
        if (e.kind === "pin") cb.full = ({ id: -2, text: e.text, chars: e.text.length, words: e.text.trim().split(/\s+/).length, lines: e.text.split("\n").length })
        else if (e.kind === "text" && cb.full.id !== e.id) { fullP.running = false; fullP.command = [Quickshell.env("HOME") + "/.local/bin/rice-clip", "full", String(e.id)]; fullP.running = true }
    } }
    Process { id: fullP; stdout: StdioCollector { onStreamFinished: { try { cb.full = JSON.parse(text) } catch (e) { } } } }
    readonly property string nowText: !now ? "" : (now.kind === "pin" ? now.text : (full.id === now.id ? full.text : now.text))
    readonly property bool two: cb.width > 860

    // the bin: first press arms it, the second (within 3 s) forgets everything
    property bool armed: false
    Timer { id: disarm; interval: 3000; onTriggered: cb.armed = false }
    function wipe() {
        if (!armed) { armed = true; disarm.restart(); return }
        armed = false
        run(["wipe"]); sweep = true; sweepT.interval = 330 + Math.min(8, shown.length) * 45; sweepT.restart()
    }

    // V8.40: they leave one after another
    property bool sweep: false
    Timer { id: sweepT; onTriggered: { cb.items = []; cb.sweep = false } }

    // ---------- the window ----------
    visible: open || (t > 0.01 && !closeT.done)
    Timer { id: closeT; property bool done: false; interval: 900; running: !cb.open; onRunningChanged: if (running) done = false; onTriggered: done = true }
    // V9.1.3: (the timer is still "done" from the last time: the window went away and came back at the start of every close)
    Connections { target: cb; function onOpenChanged() { if (cb.open) closeT.done = false } }
    NiriBlur { win: cb; items: [card] }
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-clipboard"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { width: cb.open ? cb.width : 0; height: cb.height }
    MouseArea { anchors.fill: parent; onClicked: cb.open = false }

    Shadow { anchors.fill: card; radius: Look.sq ? 0 : (card.radius); opacity: card.opacity; scale: card.scale; on: Look.shadows && Look.shadowPanels }
    Rectangle {
        id: card
        Frame { }      // V4.98 Minimal mode
        width: Math.min(cb.two ? 980 : 560, cb.width - 32)
        height: Math.min(cb.height - cb.bottomGap - 36, cb.two ? 640 : Math.min(620, Math.max(340, list.y + list.contentHeight + 16)))
        Behavior on height { enabled: cb.t > 0.98; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        x: Math.round((cb.width - width) / 2)
        // it rises from the bottom edge with a soft landing
        y: cb.height - height - cb.bottomGap + (1 - cb.et) * 16
        radius: Look.sq ? 0 : Look.rk * (30)
        color: pal.surface
        border.width: 1; border.color: pal.line
        Fog { under: parent }
        Skin { r: parent.radius; live: true }
        opacity: Math.min(1, cb.t * 2.2)
        scale: 0.92 + 0.08 * cb.et
        transformOrigin: Item.Bottom
        clip: true
        MouseArea { anchors.fill: parent }

        // ---- the head: your shape with the clipboard in it, the name, how many, the bin
        Item {
            id: head
            x: 18; y: 16; width: parent.width - 36; height: 44
            Item {
                id: badge
                width: 44; height: 44
                Blob { anchors.fill: parent; kind: Look.shape; color: pal.container
                    rotation: (1 - cb.et) * -90
                    SlowSpin { turn: 360; period: 50000; running: cb.open } }
                MIcon { anchors.centerIn: parent; size: 20; name: "content_paste"; glyph: String.fromCodePoint(0xF0192); color: pal.inkContainer }
            }
            Column {
                anchors.left: badge.right; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter
                Text { text: Tr.t("Clipboard"); color: cb.fg; font.family: Fonts.main; font.pixelSize: 18; font.weight: Font.Bold }
                Text { text: cb.items.length + " " + Tr.t("copied") + (cb.pins.length ? "  ·  " + cb.pins.length + " " + Tr.t("pinned") : "")
                    color: cb.dim; font.family: Fonts.main; font.pixelSize: 11 }
            }
            Rectangle {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                height: 36; radius: Look.sq ? 0 : Look.rk * (18); width: binRow.implicitWidth + 24
                color: cb.armed ? "#e06c75" : (binM.containsMouse ? pal.cardHi : pal.card)
                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                Row { id: binRow; anchors.centerIn: parent; spacing: 6
                    MIcon { anchors.verticalCenter: parent.verticalCenter; size: 17; name: "delete_sweep"; glyph: String.fromCodePoint(0xF0A7A); color: cb.armed ? "#2a0b0e" : cb.fg }
                    Text { visible: cb.armed; anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Clear all?"); color: "#2a0b0e"; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold } }
                MouseArea { id: binM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cb.wipe() }
            }
        }

        // ---- the search
        Rectangle {
            id: search
            x: 16; y: head.y + head.height + 14; width: card.lw; height: 46; radius: Look.sq ? 0 : Look.rk * (23)
            color: pal.card
            border.width: field.activeFocus ? 2 : 0; border.color: cb.acc
            MIcon { x: 16; anchors.verticalCenter: parent.verticalCenter; size: 19; name: "search"; glyph: String.fromCodePoint(0xF0349); color: cb.dim }
            TextInput {
                id: field
                x: 46; width: parent.width - 60; anchors.verticalCenter: parent.verticalCenter
                color: cb.fg; font.family: Fonts.main; font.pixelSize: 14; clip: true
                selectionColor: cb.acc; selectedTextColor: cb.ink
                focus: cb.open
                onTextChanged: { cb.query = text; cb.cur = 0 }
                Keys.onPressed: function(e) {
                    if (e.key === Qt.Key_Escape) { cb.open = false; e.accepted = true }
                    else if (e.key === Qt.Key_Down) { cb.cur = Math.min(cb.shown.length - 1, cb.cur + 1); e.accepted = true }
                    else if (e.key === Qt.Key_Up) { cb.cur = Math.max(0, cb.cur - 1); e.accepted = true }
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { cb.pick(cb.cur); e.accepted = true }
                    else if (e.key === Qt.Key_Delete) { cb.remove(cb.cur); e.accepted = true }
                    else if (e.key === Qt.Key_P && (e.modifiers & Qt.ControlModifier)) { cb.pin(cb.cur); e.accepted = true }
                    else if (e.key === Qt.Key_O && (e.modifiers & Qt.ControlModifier)) { cb.openIt(cb.cur); e.accepted = true }
                    else if (e.key === Qt.Key_PageDown) { cb.cur = Math.min(cb.shown.length - 1, cb.cur + 6); e.accepted = true }
                    else if (e.key === Qt.Key_PageUp) { cb.cur = Math.max(0, cb.cur - 6); e.accepted = true }
                    else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) {
                        const ks = cb.filters.map(function(f) { return f.k })
                        const i = ks.indexOf(cb.filter)
                        cb.filter = ks[(i + (e.key === Qt.Key_Backtab ? ks.length - 1 : 1)) % ks.length]; cb.cur = 0; e.accepted = true
                    }
                }
            }
            Text { x: 46; anchors.verticalCenter: parent.verticalCenter; visible: field.text === ""; text: Tr.t("Search, also the words in pictures")
                color: cb.dim; font.family: Fonts.main; font.pixelSize: 14 }
        }

        readonly property real lw: cb.two ? 470 : width - 32

        // ---- the kinds (their names only where there is room: the chosen one always has it)
        Row {
            id: chips
            x: 16; y: search.y + search.height + 10
            spacing: 6
            Repeater {
                model: cb.filters
                delegate: Rectangle {
                    readonly property bool on: cb.filter === modelData.k
                    height: 32; radius: Look.sq ? 0 : Look.rk * (on ? 12 : 16); width: chR.implicitWidth + 24
                    clip: true
                    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    color: on ? cb.acc : (chM.containsMouse ? pal.cardHi : pal.card)
                    Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Row { id: chR; anchors.centerIn: parent; spacing: 5
                        MIcon { anchors.verticalCenter: parent.verticalCenter; size: 15; name: modelData.i; glyph: String.fromCodePoint(modelData.g); color: parent.parent.on ? cb.ink : cb.dim }
                        Text { visible: parent.parent.on || modelData.k === "all"; anchors.verticalCenter: parent.verticalCenter; text: modelData.n; color: parent.parent.on ? cb.ink : cb.fg; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium } }
                    MouseArea { id: chM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { cb.filter = modelData.k; cb.cur = 0 } }
                }
            }
        }

        // ---- the list
        // the entries come in one after another when it opens
        property real ap: 1
        NumberAnimation { id: appear; target: card; property: "ap"; from: 0; to: 1; duration: 700 }
        ListView {
            SmoothWheel { flick: list }
            id: list
            x: 12; y: chips.y + chips.height + 12
            width: card.lw + 8; height: parent.height - y - 12
            clip: true
            spacing: 8
            model: cb.shown
            currentIndex: cb.cur
            highlightMoveDuration: 180
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: 400
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool sel: index === cb.cur
                readonly property bool img: modelData.kind === "image"
                readonly property string w: cb.what(modelData)
                readonly property real k: Math.max(0, Math.min(1, (card.ap - Math.min(index, 8) * 0.07) / 0.45))
                width: list.width
                height: img ? (cb.two ? 92 : 150) : Math.min(96, Math.max(54, txt.implicitHeight + 28))
                property real go: 0
                Connections { target: cb; function onSweepChanged() { if (cb.sweep && row.modelData.kind !== "pin") sweepA.start(); else { sweepA.stop(); row.go = 0 } } }
                SequentialAnimation { id: sweepA; PauseAnimation { duration: Math.max(0, Math.min(8, Math.round((row.y - list.contentY) / 62))) * 45 } NumberAnimation { target: row; property: "go"; to: 1; duration: 300; easing.type: Easing.InCubic } }
                opacity: k * (1 - go)
                transform: Translate { y: (1 - row.k) * 24; x: row.go * (list.width + 30) }
                Rectangle {
                    anchors.fill: parent
                    radius: Look.sq ? 0 : Look.rk * (row.sel ? 22 : 18)
                    color: row.sel ? Qt.rgba(cb.acc.r, cb.acc.g, cb.acc.b, 0.16) : (rm.containsMouse ? pal.cardHi : pal.card)
                    border.width: row.sel ? 2 : 0; border.color: cb.acc
                    Behavior on radius { NumberAnimation { duration: 200 } }
                    Behavior on color { ColorAnimation { duration: 140 } }
                }
                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onEntered: cb.cur = row.index; onClicked: cb.pick(row.index) }
                // what kind it is
                Rectangle {
                    x: 12; y: (row.height - height) / 2
                    width: 30; height: 30; radius: Look.sq ? 0 : Look.rk * (row.modelData.kind === "pin" ? 10 : 15)
                    color: row.w === "color" ? row.modelData.text.trim() : (row.modelData.kind === "pin" ? cb.acc : pal.container)
                    border.width: row.w === "color" ? 1 : 0; border.color: pal.line
                    MIcon { anchors.centerIn: parent; size: 15; visible: row.w !== "color"
                        name: row.modelData.kind === "pin" ? "keep" : cb.icon(row.w)[0]
                        glyph: String.fromCodePoint(row.modelData.kind === "pin" ? 0xF0403 : cb.icon(row.w)[1])
                        color: row.modelData.kind === "pin" ? cb.ink : pal.inkContainer }
                }
                Text {
                    id: txt
                    visible: !row.img
                    x: 54; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 54 - (row.sel || rm.containsMouse ? 96 : 16)
                    text: row.modelData.text || ""
                    color: cb.fg; font.family: Fonts.main; font.pixelSize: 13
                    wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                ShapeImage {
                    visible: row.img
                    x: 54; y: 10; width: parent.height - 20; height: parent.height - 20
                    kind: "square"; empty: pal.container; fallbackIcon: "image"; fallbackColor: cb.dim
                    source: cb.pic(row.modelData) !== "" ? "file://" + cb.pic(row.modelData) : ""
                }
                Column { visible: row.img; x: 54 + parent.height - 6; width: parent.width - x - (row.sel || rm.containsMouse ? 56 : 14); anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Text { visible: text !== ""; width: parent.width; text: cb.words(row.modelData); color: cb.fg; font.family: Fonts.main; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; textFormat: Text.PlainText }
                    Text { width: parent.width; text: row.modelData.text || ""; color: cb.dim; font.family: Fonts.main; font.pixelSize: 10; elide: Text.ElideRight } }
                // pin and remove, on the picked or hovered entry
                Row {
                    id: acts
                    anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    opacity: row.sel || rm.containsMouse ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 140 } }
                    Act { visible: row.modelData.kind === "text"; icon: "keep"; g: 0xF0403; onHit: cb.pin(row.index) }
                    Act { icon: "close"; g: 0xF0156; onHit: cb.remove(row.index) }
                }
            }
            // nothing (yet)
            Column {
                anchors.centerIn: parent
                visible: cb.shown.length === 0
                spacing: 10
                Blob { anchors.horizontalCenter: parent.horizontalCenter; width: 64; height: 64; kind: Look.shape; color: pal.container
                    MIcon { anchors.centerIn: parent; size: 26; name: "content_paste_off"; glyph: String.fromCodePoint(0xF0192); color: pal.inkContainer } }
                Text { anchors.horizontalCenter: parent.horizontalCenter; color: cb.dim; font.family: Fonts.main; font.pixelSize: 13
                    text: !cb.ok ? Tr.t("cliphist is not installed (run the installer again)") : (!cb.loaded ? Tr.t("Loading...") : (cb.query !== "" ? Tr.t("Nothing found") : Tr.t("Copy something, it shows up here"))) }
            }
        }

        // ---- the chosen one, big
        Rectangle {
            id: big
            visible: cb.two
            x: card.lw + 32; y: search.y; width: parent.width - x - 16; height: parent.height - y - 16
            radius: Look.sq ? 0 : Look.rk * 24
            color: pal.card
            clip: true
            opacity: Math.max(0, Math.min(1, (card.ap - 0.15) / 0.5))
            transform: Translate { x: (1 - big.opacity) * 26 }
            Floaty { seed: 4; from: 0.05; strong: cb.nowWhat === "text" || cb.nowWhat === "link" ? 0.45 : 0.8; color: cb.acc; count: 6; base: 190; running: cb.open && big.visible }
            // what it is
            Row {
                id: bh
                x: 18; y: 16; spacing: 10
                visible: cb.now !== null
                Item { width: 34; height: 34
                    Blob { anchors.fill: parent; kind: Look.shape; color: pal.container }
                    MIcon { anchors.centerIn: parent; size: 16; name: cb.icon(cb.nowWhat)[0]; glyph: String.fromCodePoint(cb.icon(cb.nowWhat)[1]); color: pal.inkContainer } }
                Column { anchors.verticalCenter: parent.verticalCenter
                    Text { text: ({ link: Tr.t("Link"), color: Tr.t("Color"), image: Tr.t("Picture"), text: Tr.t("Text") })[cb.nowWhat] || ""; color: cb.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.Bold }
                    Text { color: cb.dim; font.family: Fonts.main; font.pixelSize: 11
                        text: !cb.now ? "" : (cb.nowWhat === "image" ? cb.now.text : (cb.nowText === cb.full.text && cb.full.chars !== undefined ? cb.full.chars + " " + Tr.t("letters") + "  ·  " + cb.full.words + " " + Tr.t("words") + (cb.full.lines > 1 ? "  ·  " + cb.full.lines + " " + Tr.t("lines") : "") : "")) } }
            }
            // a picture
            Image {
                visible: cb.nowWhat === "image"
                x: 18; y: 66; width: parent.width - 36; height: parent.height - y - bf.height - (bw.visible ? bw.height + 12 : 0) - 34
                source: visible && cb.pic(cb.now) !== "" ? "file://" + cb.pic(cb.now) : ""
                fillMode: Image.PreserveAspectFit; asynchronous: true; smooth: true; mipmap: true
            }
            Text { id: bw; visible: cb.nowWhat === "image" && cb.words(cb.now) !== ""
                x: 18; width: parent.width - 36; anchors.bottom: bf.top; anchors.bottomMargin: 12
                text: cb.words(cb.now); color: cb.dim; font.family: Fonts.main; font.pixelSize: 11; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; textFormat: Text.PlainText }
            // a color
            Rectangle {
                visible: cb.nowWhat === "color"
                anchors.centerIn: parent; width: 190; height: 190; radius: Look.sq ? 0 : Look.rk * 60
                color: visible ? cb.now.text.trim() : "transparent"
                border.width: 1; border.color: pal.line
                Text { anchors.centerIn: parent; text: cb.now ? cb.now.text.trim().substring(0, 9) : ""; font.family: Fonts.main; font.pixelSize: 20; font.weight: Font.Bold
                    color: parent.color.r * 0.299 + parent.color.g * 0.587 + parent.color.b * 0.114 > 0.55 ? "#1a1a1d" : "white" }
            }
            // a text
            Flickable {
                id: bt
                visible: cb.nowWhat === "text" || cb.nowWhat === "link"
                x: 18; y: 66; width: parent.width - 36; height: parent.height - y - bf.height - 34
                contentHeight: btx.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
                SmoothWheel { flick: bt }
                Text { id: btx; width: bt.width; text: bt.visible ? cb.nowText : ""; color: cb.fg; font.family: Fonts.main; font.pixelSize: cb.nowText.length < 90 ? 18 : 13
                    lineHeight: 1.15; wrapMode: Text.Wrap; textFormat: Text.PlainText; onTextChanged: bt.contentY = 0 }
            }
            // what to do with it
            Row {
                id: bf
                x: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 14
                spacing: 8; height: 40
                visible: cb.now !== null
                Do { main: true; icon: "content_paste_go"; g: 0xF0192; label: Tr.t("Paste"); onHit: cb.pick(cb.cur) }
                Do { visible: cb.nowWhat === "link" || (cb.nowWhat === "image" && cb.now.kind === "image"); icon: "open_in_new"; g: 0xF03CC; label: Tr.t("Open"); onHit: cb.openIt(cb.cur) }
                Do { visible: cb.nowWhat === "image" && cb.words(cb.now) !== ""; icon: "text_fields"; g: 0xF09A8; label: Tr.t("Its words"); onHit: { cb.run(["words", String(cb.now.id)]); cb.open = false } }
                Do { visible: cb.nowWhat === "image"; icon: done ? "check" : "download"; g: done ? 0xF012C : 0xF01DA; property bool done: false; property var of: cb.now; onOfChanged: done = false
                    onHit: { cb.run(["save", String(cb.now.id)]); done = true } }
                Do { visible: cb.now !== null && cb.now.kind === "text"; icon: "keep"; g: 0xF0403; onHit: cb.pin(cb.cur) }
                Do { icon: "delete"; g: 0xF01B4; onHit: cb.remove(cb.cur) }
            }
        }
    }
    component Do: Rectangle {
        id: d
        property string icon: ""
        property int g: 0
        property string label: ""
        property bool main: false
        signal hit()
        width: dr.implicitWidth + (label !== "" ? 28 : 22); height: 40
        radius: Look.sq ? 0 : Look.rk * (dm.pressed ? 12 : 20)
        color: main ? (dm.containsMouse ? Qt.lighter(pal.primary, 1.08) : pal.primary) : (dm.containsMouse ? pal.cardHi : Look.veil(0.08))
        Behavior on radius { NumberAnimation { duration: 180 } }
        Behavior on color { ColorAnimation { duration: 150 } }
        Row { id: dr; anchors.centerIn: parent; spacing: 6
            MIcon { anchors.verticalCenter: parent.verticalCenter; size: 18; name: d.icon; glyph: String.fromCodePoint(d.g); color: d.main ? pal.inkPrimary : cb.fg }
            Text { visible: d.label !== ""; anchors.verticalCenter: parent.verticalCenter; text: d.label; color: d.main ? pal.inkPrimary : cb.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold } }
        MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); d.hit() } }
    }
    Text {
        anchors.horizontalCenter: card.horizontalCenter; anchors.top: card.bottom; anchors.topMargin: 12
        opacity: cb.et * 0.8
        text: "Enter " + Tr.t("paste") + "   ·   Del " + Tr.t("remove") + "   ·   Ctrl+P " + Tr.t("pin") + "   ·   Tab " + Tr.t("kinds")
        color: "white"; style: Text.Outline; styleColor: Qt.rgba(0, 0, 0, 0.4); font.family: Fonts.main; font.pixelSize: 11
    }

    component Act: Rectangle {
        id: a
        property string icon: ""
        property int g: 0
        signal hit()
        width: 34; height: 34; radius: Look.sq ? 0 : Look.rk * (am.pressed ? 10 : 17)
        color: am.containsMouse ? pal.cardHi : Look.veil(0.06)
        Behavior on radius { NumberAnimation { duration: 160 } }
        MIcon { anchors.centerIn: parent; size: 16; name: a.icon; glyph: String.fromCodePoint(a.g); color: cb.fg }
        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: a.hit() }
    }
}
