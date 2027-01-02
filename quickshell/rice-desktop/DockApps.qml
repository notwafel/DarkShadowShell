import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "calc.js" as Calc

// The dock's app menu (the apps button on the dock), made anew in V10. It grows out of that button: the button's shape stretches into the
// whole panel. On top a search that works out sums too; under it your pinned apps and all the others, as a grid or as a list (the round
// button beside the search). At the bottom who you are, Settings, and the power buttons. The pin on an app keeps it on the dock.
// Keys: the arrows, Enter, Esc.
PanelWindow {
    screen: Mon.screen
    id: am
    property var dock: null
    property bool open: false
    property real bx: -1                       // the middle of the button it grows out of, along the dock
    property real t: 0
    // the pointer is on the menu's card: the dock waits to slide away while that is true
    property bool overPanel: false
    Behavior on t { NumberAnimation { duration: Look.ms(am.open ? 520 : 240); easing.type: Easing.Linear } }
    readonly property real k: open ? bez(t, 0.55) : 1 - Math.pow(1 - t, 2.2)          // how far the shape is
    // out quickly, a little past its place, and back
    function bez(x, over) { const p = 1 - Math.pow(1 - x, 3.6); return p + over * 0.09 * Math.sin(Math.min(1, x * 1.15) * Math.PI) * (1 - x) }
    onOpenChanged: { t = open ? 1 : 0; cur = -1; armed = ""; if (open) { search.text = ""; list.contentY = 0; search.forceActiveFocus() } }
    function stg(i) { return 1 - Math.pow(1 - Math.max(0, Math.min(1, (t - 0.22 - Math.min(i, 24) * 0.014) / 0.42)), 3) }

    readonly property string edge: dock ? dock.edge : "bottom"
    readonly property var pinnedIds: dock && dock.dc.apps ? dock.dc.apps : []
    NPal { id: pal; theme: "shell"; alpha: dock ? Math.min(1, dock.alpha + 0.04) : Look.panel; cardAlpha: Look.tiles }

    function idOf(e) { return (e.id || "").replace(/\.desktop$/, "") }
    function isPinned(e) { const i = idOf(e); return pinnedIds.indexOf(i) >= 0 }
    function togglePin(e) {
        const i = idOf(e)
        const pinned = isPinned(e)
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" \"$1\" \"$2\"", "_", pinned ? "dock-unpin" : "dock-pin", i])
        // show it at once; desktop.json brings the same list back in a moment
        if (dock) dock.pinNow(i, !pinned)
    }
    readonly property string query: search.text.trim().toLowerCase()
    readonly property var apps: {
        const l = DesktopEntries.applications.values.filter(function(e) { return !e.noDisplay })
        const q = am.query
        const f = q === "" ? l : l.filter(function(e) {
            return (e.name || "").toLowerCase().indexOf(q) >= 0 || (e.genericName || "").toLowerCase().indexOf(q) >= 0
                || (e.keywords || []).join(" ").toLowerCase().indexOf(q) >= 0
        })
        // plain rows (id, name, icon), not the DesktopEntry objects: those are deleted when the desktop files reload,
        // and a binding that read a dead one crashed the shell (issue #21). The entry is looked up when started
        const at = function(e) { const n = (e.name || "").toLowerCase().indexOf(q); return q === "" ? 0 : n === 0 ? 0 : n > 0 ? 1 : 2 }
        return f.slice().sort(function(a, b) {
            const pa = am.isPinned(a) ? 0 : 1, pb = am.isPinned(b) ? 0 : 1
            return q === "" && pa !== pb ? pa - pb : at(a) !== at(b) ? at(a) - at(b) : (a.name || "").localeCompare(b.name || "")
        }).map(function(e) { return { id: e.id || "", name: e.name || "", icon: e.icon || "", sub: e.genericName || e.comment || "", pin: am.isPinned(e) } })
    }
    // a sum: "12*3+4", "200 + 10%"
    readonly property string sum: {
        const q = search.text.trim()
        if (!/\d/.test(q) || !/[-+*\/×÷^%!(]|sqrt|sin|cos|tan|log|ln/.test(q)) return ""
        try { const v = Calc.calc(q, true, 0); return typeof v === "number" && isFinite(v) ? String(Calc.show(v)) : "" } catch (e) { return "" }
    }
    function launch(r) {
        const all = DesktopEntries.applications.values
        let e = null
        for (let i = 0; i < all.length; i++) if (all[i].id === r.id) { e = all[i]; break }
        if (!e) e = DesktopEntries.heuristicLookup((r.id || "").replace(/\.desktop$/, ""))
        if (e) e.execute()
        open = false
    }
    function copySum() { Quickshell.execDetached(["wl-copy", "--", sum]); open = false }

    // ---------- grid or list, kept in a small file ----------
    property bool rows: false
    readonly property bool lines: rows || query !== ""
    FileView { id: keep; path: Quickshell.env("HOME") + "/.config/rice/dockmenu.json"; printErrors: false; onLoaded: { try { am.rows = JSON.parse(text()).list === true } catch (e) { } } }
    readonly property int cols: 7
    // what the list shows: ["head", text], ["apps", first, count], ["line", which]
    readonly property var plan: {
        const o = [], n = apps.length, p = query === "" ? apps.filter(function(a) { return a.pin }).length : 0
        const put = function(a, b) { if (am.lines) for (let i = a; i < b; i++) o.push(["line", i, 1]); else for (let i = a; i < b; i += am.cols) o.push(["apps", i, Math.min(am.cols, b - i)]) }
        if (p > 0) { o.push(["head", Tr.t("Pinned"), 0]); put(0, p) }
        if (n > p) { if (query === "") o.push(["head", Tr.t("All apps"), 1]); put(p, n) }
        return o
    }
    // ---------- the chosen one ----------
    property int cur: -1
    onQueryChanged: cur = query !== "" && sum === "" ? 0 : -1
    readonly property int pins: query === "" ? apps.filter(function(a) { return a.pin }).length : 0
    function step(dx, dy) {
        const n = apps.length
        if (n === 0) return
        if (cur < 0) { cur = 0; show(); return }
        if (lines) cur = Math.max(0, Math.min(n - 1, cur + dy + dx))
        else if (dx !== 0) cur = Math.max(0, Math.min(n - 1, cur + dx))
        else {
            // one row up or down: the pinned ones are rows of their own
            const r = []; for (const p of plan) if (p[0] === "apps") r.push(p)
            let i = r.findIndex(function(p) { return am.cur >= p[1] && am.cur < p[1] + p[2] })
            const c = cur - r[i][1]; i = Math.max(0, Math.min(r.length - 1, i + dy)); cur = r[i][1] + Math.min(c, r[i][2] - 1)
        }
        show()
    }
    function show() { const i = plan.findIndex(function(p) { return p[0] !== "head" && am.cur >= p[1] && am.cur < p[1] + p[2] }); if (i >= 0) list.positionViewAtIndex(i, ListView.Contain) }

    // ---------- power ----------
    property string armed: ""
    Timer { id: calm; interval: 3000; onTriggered: am.armed = "" }
    readonly property string b: "\"$HOME/.local/bin/"
    readonly property var ends: [["lock", "lock", b + "rice-power\" lock", false, "Lock"], ["suspend", "bedtime", b + "rice-power\" lock; sleep 0.6; " + b + "rice-sys\" suspend", false, "Sleep"],
        ["reboot", "restart_alt", b + "rice-sys\" reboot", true, "Restart"], ["poweroff", "power_settings_new", b + "rice-sys\" poweroff", true, "Shut down"]]
    function end(e) {
        if (e[3] && armed !== e[0]) { armed = e[0]; calm.restart(); Sfx.play("click"); return }
        armed = ""; Sfx.play("select"); open = false; Quickshell.execDetached(["bash", "-c", "sleep 0.3; " + e[2]])
    }

    visible: open || (t > 0.01 && !closeT.done)
    // if the closing animation ever stalls (the compositor sent no frames for a moment), it still goes away
    Timer { id: closeT; property bool done: false; interval: 900; running: !open; onRunningChanged: if (running) done = false; onTriggered: done = true }
    // V9.1.3: (the timer is still "done" from the last time: the window went away and came back at the start of every close)
    Connections { target: am; function onOpenChanged() { if (am.open) closeT.done = false } }
    // niri: blur behind the card (Hyprland blurs this layer with its own rule)
    NiriBlur { win: am; items: [panel] }
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-dock-apps"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    MouseArea { anchors.fill: parent; onClicked: am.open = false }

    // the whole panel at rest
    readonly property real pw: Math.min(width - 24, 712)
    readonly property real ph: Math.min(height - 150, 640)
    readonly property real thick: dock ? dock.thick + dock.off + 10 : 92
    readonly property real spot: bx >= 0 ? bx : (edge === "bottom" ? width : height) / 2
    readonly property real px: edge === "left" ? thick : edge === "right" ? width - pw - thick : Math.max(12, Math.min(width - pw - 12, Math.abs(spot - width / 2) < pw / 2 ? (width - pw) / 2 : spot - 70))
    readonly property real py: edge === "bottom" ? height - ph - thick : Math.max(12, Math.min(height - ph - 12, (height - ph) / 2))
    // and the button it comes from
    readonly property real bs: dock ? dock.tile : 40
    readonly property real sx: edge === "left" ? 16 : edge === "right" ? width - bs - 16 : spot - bs / 2
    readonly property real sy: edge === "bottom" ? height - bs - 23 : spot - bs / 2
    function mix(a, b) { return a + (b - a) * k }

    Shadow { x: panel.x; y: panel.y; width: panel.width; height: panel.height; radius: panel.radius; opacity: panel.opacity; on: Look.shadows && Look.shadowPanels }
    Rectangle {
        id: panel
        Frame { }      // V4.98 Minimal mode
        x: am.mix(am.sx, am.px); y: am.mix(am.sy, am.py)
        width: Math.max(4, am.mix(am.bs, am.pw)); height: Math.max(4, am.mix(am.bs, am.ph))
        radius: Look.sq ? 0 : Look.rk * Math.min(width / 2, height / 2, 34)
        color: pal.surface
        border.width: 1; border.color: pal.line
        Fog { under: parent }
        Skin { r: parent.radius }
        opacity: Math.min(1, am.t * 5)
        clip: true
        HoverHandler { onHoveredChanged: am.overPanel = hovered }
        MouseArea { anchors.fill: parent }

        Item {
            id: card
            width: am.pw; height: am.ph
            // (it stands still while the shape opens around it)
            x: (panel.width - width) * (am.edge === "right" ? 1 : am.edge === "left" ? 0 : 0.5); y: am.edge === "bottom" ? panel.height - height : (panel.height - height) / 2
            opacity: Math.max(0, Math.min(1, am.open ? (am.t - 0.16) / 0.3 : (am.t - 0.35) / 0.5))

            // ---------- search ----------
            Rectangle {
                id: sbox
                x: 18; y: 18; width: parent.width - 36 - 62; height: 52; radius: Look.sq ? 0 : Look.rk * (search.text !== "" ? 20 : 26)
                color: pal.card; border.width: 2; border.color: search.text !== "" ? pal.primary : "transparent"
                Behavior on radius { NumberAnimation { duration: 280; easing.type: Easing.OutBack } } Behavior on border.color { ColorAnimation { duration: 180 } }
                MIcon { x: 18; anchors.verticalCenter: parent.verticalCenter; size: 21; name: am.sum !== "" ? "calculate" : "search"; glyph: String.fromCodePoint(0xF0349); color: am.sum !== "" ? pal.primary : pal.dim }
                TextInput {
                    id: search
                    x: 52; width: parent.width - 52 - 46; anchors.verticalCenter: parent.verticalCenter
                    color: pal.fg; font.family: Fonts.main; font.pixelSize: 16
                    selectionColor: pal.primary; selectedTextColor: pal.inkPrimary
                    clip: true
                    Keys.onEscapePressed: if (text !== "") text = ""; else am.open = false
                    Keys.onUpPressed: am.step(0, -1)
                    Keys.onDownPressed: am.step(0, 1)
                    Keys.onLeftPressed: function(e) { if (am.cur >= 0 && !am.lines) am.step(-1, 0); else e.accepted = false }
                    Keys.onRightPressed: function(e) { if (am.cur >= 0 && !am.lines) am.step(1, 0); else e.accepted = false }
                    Keys.onReturnPressed: enter()
                    Keys.onEnterPressed: enter()
                    function enter() { if (am.sum !== "" && am.cur < 0) am.copySum(); else if (am.apps.length > 0) am.launch(am.apps[Math.max(0, am.cur)]) }
                    Text { visible: search.text === ""; text: Tr.t("Search, or type a sum"); color: pal.dim; font: search.font }
                }
                MIcon { visible: search.text !== ""; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; size: 18; name: "close"; glyph: ""; color: pal.dim
                    MouseArea { anchors.fill: parent; anchors.margins: -10; cursorShape: Qt.PointingHandCursor; onClicked: search.text = "" } }
            }
            Rectangle {
                anchors.right: parent.right; anchors.rightMargin: 18; y: 18; width: 52; height: 52; radius: Look.sq ? 0 : Look.rk * (am.rows ? 18 : 26); color: am.rows ? pal.primary : gm.containsMouse ? pal.cardHi : pal.card
                Behavior on radius { NumberAnimation { duration: 280; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 150 } }
                MIcon { anchors.centerIn: parent; size: 21; name: am.rows ? "view_list" : "grid_view"; glyph: ""; color: am.rows ? pal.inkPrimary : pal.fg }
                MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); am.rows = !am.rows; am.cur = -1; keep.setText(JSON.stringify({ list: am.rows }) + "\n") } }
            }
            // ---------- what the sum comes to ----------
            Rectangle {
                id: res
                property real k: am.sum !== "" ? 1 : 0
                Behavior on k { NumberAnimation { duration: Look.ms(260); easing.type: Easing.OutCubic } }
                property string said: ""
                Connections { target: am; function onSumChanged() { if (am.sum !== "") res.said = am.sum } }
                x: 18; y: 78; width: parent.width - 36; height: 64 * k; visible: k > 0.01; opacity: k; radius: Look.sq ? 0 : Look.rk * 22; color: pal.container; clip: true
                Text { x: 20; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 180; elide: Text.ElideRight; text: "= " + res.said; color: pal.inkContainer; font.family: Fonts.numbers; font.pixelSize: 26; font.weight: Font.Bold }
                Row { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; spacing: 7
                    MIcon { anchors.verticalCenter: parent.verticalCenter; size: 17; name: "content_copy"; glyph: ""; color: pal.inkContainer }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Enter copies it"); color: pal.inkContainer; opacity: 0.8; font.family: Fonts.main; font.pixelSize: 12 } }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: am.copySum() }
            }

            // ---------- the apps ----------
            ListView {
                SmoothWheel { flick: list }
                id: list
                x: 14; y: 82 + 72 * res.k
                width: parent.width - 28; height: parent.height - y - 66
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                cacheBuffer: 300
                // V4.96: the app icons only exist while the menu is out (they were made at start and kept)
                model: am.visible ? am.plan : []
                delegate: Item {
                    id: rw
                    required property var modelData
                    required property int index
                    readonly property string kind: modelData[0]
                    width: list.width; height: kind === "head" ? 34 : kind === "line" ? 54 : 104
                    opacity: am.stg(index * 3); transform: Translate { y: (1 - am.stg(rw.index * 3)) * 26 }
                    Text { visible: rw.kind === "head"; x: 12; y: 10; text: rw.kind === "head" ? rw.modelData[1] : ""; color: pal.dim; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Row {
                        Repeater {
                            model: rw.kind === "head" ? 0 : rw.modelData[2]
                            delegate: Item {
                                id: it
                                required property int index
                                readonly property int n: rw.modelData[1] + index
                                readonly property var a: am.apps[n] || { id: "", name: "", icon: "", sub: "", pin: false }
                                readonly property bool line: rw.kind === "line"
                                readonly property bool sel: am.cur === n
                                readonly property bool hot: cm.containsMouse || pm.containsMouse
                                width: line ? list.width : Math.floor(list.width / am.cols); height: rw.height
                                Rectangle {
                                    anchors.fill: parent; anchors.margins: 3; radius: Look.sq ? 0 : Look.rk * (cm.pressed ? 14 : it.line ? 18 : 24)
                                    color: it.sel ? pal.container : it.hot ? pal.card : "transparent"
                                    Behavior on color { ColorAnimation { duration: 120 } } Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                                }
                                // V4.89: drawn like the dock draws its apps (Edit mode > Icons)
                                AppIcon { x: it.line ? 14 : (it.width - width) / 2; y: it.line ? (it.height - height) / 2 : 15; size: it.line ? 34 : 50
                                    name: it.a.icon || ""; keys: [it.a.id, it.a.name]
                                    look: am.dock ? am.dock.look : "original"; shape: am.dock ? am.dock.shape : ""; colors: pal
                                    filledColor: am.dock ? am.dock.filledColor : "transparent"; symbolScale: am.dock ? am.dock.symbolScale : 1
                                    hover: cm.containsMouse; pressed: cm.pressed
                                    scale: cm.pressed ? 0.9 : it.hot && !it.line ? 1.08 : 1; Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } } }
                                Text { visible: !it.line; y: 74; x: 5; width: it.width - 10; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: it.a.name; color: it.sel ? pal.inkContainer : pal.fg; font.family: Fonts.main; font.pixelSize: 12 }
                                Column { visible: it.line; x: 62; width: it.width - x - 54; anchors.verticalCenter: parent.verticalCenter
                                    Text { width: parent.width; elide: Text.ElideRight; text: it.a.name; color: it.sel ? pal.inkContainer : pal.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
                                    Text { visible: text !== ""; width: parent.width; elide: Text.ElideRight; text: it.a.sub; color: it.sel ? pal.inkContainer : pal.dim; opacity: it.sel ? 0.75 : 1; font.family: Fonts.main; font.pixelSize: 11 } }
                                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onClicked: function(m) { if (m.button === Qt.RightButton) { Sfx.play("click"); am.togglePin(it.a) } else am.launch(it.a) } }
                                // the pin
                                Rectangle {
                                    x: it.line ? it.width - 46 : it.width - 31; y: it.line ? (it.height - height) / 2 : 9
                                    width: 24; height: 24; radius: Look.sq ? 0 : Look.rk * (12)
                                    visible: it.hot
                                    color: it.a.pin ? pal.primary : (pm.containsMouse ? pal.cardHi : pal.card)
                                    MIcon { anchors.centerIn: parent; size: 14; name: "keep"; glyph: "\uf08d"; color: it.a.pin ? pal.inkPrimary : pal.fg }
                                    MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); am.togglePin(it.a) } }
                                }
                            }
                        }
                    }
                }
            }
            Column { visible: am.apps.length === 0 && am.sum === ""; anchors.horizontalCenter: parent.horizontalCenter; y: 230; spacing: 8
                MIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 42; name: "search_off"; glyph: ""; color: pal.dim }
                Text { text: Tr.t("No app with that name"); color: pal.dim; font.family: Fonts.main; font.pixelSize: 13 } }

            // ---------- the foot ----------
            Item {
                x: 18; width: parent.width - 36; height: 44; y: parent.height - height - 14
                ShapeImage { anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; kind: Look.shape; source: am.visible ? "file://" + Quickshell.env("HOME") + "/.face" : ""; empty: pal.container; fallbackIcon: "person"; fallbackColor: pal.inkContainer }
                Column { x: 50; anchors.verticalCenter: parent.verticalCenter
                    Text { text: { const u = Quickshell.env("USER") || ""; return u.charAt(0).toUpperCase() + u.slice(1) } color: pal.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Text { text: am.pins > 0 ? am.pins + Tr.t(" pinned  ·  ") + am.apps.length + " " + Tr.t("apps") : am.apps.length + " " + Tr.t("apps"); color: pal.dim; font.family: Fonts.main; font.pixelSize: 11 } }
                Row {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Repeater {
                        model: [["settings", "settings", "", false, "Settings"]].concat(am.ends)
                        delegate: Rectangle {
                            id: eb
                            required property var modelData
                            readonly property bool hot: am.armed === modelData[0]
                            width: hot ? et.implicitWidth + 54 : 42; height: 42; radius: Look.sq ? 0 : Look.rk * (hot || em.pressed ? 14 : 21); color: hot ? Look.bad : em.containsMouse ? pal.cardHi : pal.card; clip: true
                            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } Behavior on radius { NumberAnimation { duration: 240; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 140 } }
                            MIcon { x: 11; anchors.verticalCenter: parent.verticalCenter; size: 20; name: eb.modelData[1]; glyph: ""; color: eb.hot ? "#1b1b1b" : eb.modelData[0] === "poweroff" ? Look.bad : pal.fg }
                            Text { id: et; visible: eb.hot; x: 38; anchors.verticalCenter: parent.verticalCenter; text: Tr.t(eb.modelData[4]) + "?"; color: "#1b1b1b"; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold }
                            MouseArea { id: em; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { if (eb.modelData[0] === "settings") { Sfx.play("click"); am.open = false; Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-settings"]) } else am.end(eb.modelData) } }
                        }
                    }
                }
            }
        }
    }
}
