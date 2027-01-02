import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// V10: the board (SUPER + SHIFT + D): draw over everything that is on the screen, or on a sheet of paper. "Leave it there": the
// drawing stays and your clicks go through it; the shortcut brings the pens back. Esc puts it away (the drawing is kept until
// you clear it or log out).
PanelWindow {
    id: bd
    screen: Mon.screen
    property bool open: false
    property bool stay: false                  // the drawing is there, the pens are away
    property string paper: "glass"             // glass | dark | light
    property string grid: "off"
    property bool shooting: false
    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Look.ms(bd.open ? 380 : 180); easing.type: Easing.OutCubic } }
    Trigger { name: "board-open"; fresh: true; onFired: function(o) { const a = o.split(" ")[1] || ""; if (a === "clear") { pad.put([]); bd.stay = false } else if (bd.stay) { bd.stay = false; bd.open = true } else bd.open = !bd.open; if (bd.open) { Sfx.play("click"); keys.forceActiveFocus() } } }
    Process { running: true; command: [Quickshell.env("HOME") + "/.local/bin/rice-tools", "state"]; stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); bd.paper = j.paper; bd.grid = j.grid } catch (e) { } } } }
    Connections { target: ToolSvc; function onPicture(f, to) { if (to !== "board") return; if (!bd.open) { bd.open = true; keys.forceActiveFocus() } if (f !== "") pad.addImage(f) } }
    function set(k, v) { bd[k] = v; Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-tools", "set", k, v]) }
    visible: open || stay || t > 0.01
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-board"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    Item { id: whole; width: bd.stay ? 0 : bd.width; height: bd.stay ? 0 : bd.height }
    mask: Region { item: whole }
    NPal { id: pal; theme: "shell"; alpha: 0.96 }

    Rectangle { anchors.fill: parent; opacity: bd.t; color: bd.paper === "dark" ? "#16171b" : bd.paper === "light" ? "#fbfaf6" : Qt.rgba(0, 0, 0, bd.shooting ? 0 : 0.04) ; visible: !bd.stay || bd.paper !== "glass" }
    Canvas { anchors.fill: parent; visible: bd.grid !== "off" && bd.open; opacity: bd.t; property string g: bd.grid; property string p: bd.paper; property real zm: pad.zoom; property real ox: pad.vx; property real oy: pad.vy; onGChanged: requestPaint(); onPChanged: requestPaint(); onZmChanged: requestPaint(); onOxChanged: requestPaint(); onOyChanged: requestPaint()
        onPaint: { const c = getContext("2d"); c.reset(); if (bd.grid === "off") return; c.fillStyle = c.strokeStyle = bd.paper === "light" ? "rgba(0,0,0,0.16)" : "rgba(255,255,255,0.2)"; c.lineWidth = 1; let s = 40 * zm; while (s < 24) s *= 2; while (s > 90) s /= 2; const X0 = ((-ox * zm) % s + s) % s, Y0 = ((-oy * zm) % s + s) % s
            if (bd.grid === "dots") { for (let x = X0; x < width; x += s) for (let y = Y0; y < height; y += s) c.fillRect(x - 1, y - 1, 2, 2) }
            else { c.beginPath(); for (let x = X0; x < width; x += s) { c.moveTo(x + 0.5, 0); c.lineTo(x + 0.5, height) } for (let y = Y0; y < height; y += s) { c.moveTo(0, y + 0.5); c.lineTo(width, y + 0.5) } c.stroke() } } }
    DrawPad { id: pad; anchors.fill: parent; enabled: bd.open; roam: bd.paper !== "glass"; opacity: bd.stay ? 1 : bd.t; ink: bd.cols[1]; size: 5; font: Fonts.main; step: bd.grid !== "off" && (tool === "rect" || tool === "circle" || tool === "line" || tool === "arrow") ? 20 : 0
        onWantText: function(x, y) { if (te.visible) te.done(); te.x = x; te.y = y; te.visible = true; te.text = ""; te.forceActiveFocus() } }
    TextEdit { id: te; visible: false; color: pad.ink; font.family: Fonts.main; font.pixelSize: Math.round(pad.size * 5 + 12)
        function done() { visible = false; if (text.trim() !== "") pad.push({ k: "text", c: String(pad.ink), w: ((pad.size * 5 + 12) / pad.zoom - 12) / 5, p: [pad.wx(x), pad.wy(y)], t: text }); keys.forceActiveFocus() }
        Keys.onEscapePressed: done()
        Keys.onPressed: function(e) { if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !(e.modifiers & Qt.ShiftModifier)) { done(); e.accepted = true } }
        Rectangle { z: -1; anchors.fill: parent; anchors.margins: -6; radius: 6; color: Qt.rgba(0.5, 0.5, 0.5, 0.18); border.width: 1; border.color: pad.ink } }

    readonly property var cols: ["#ffffff", "#ff4d4d", "#ff9f43", "#ffd54f", "#5fd068", "#3fc6d6", "#5c9dff", "#a67cf0", "#f48fb1", "#111214"]
    readonly property var tools: [["pick", "arrow_selector_tool", "Pick and move"], ["pen", "stylus", "Pen"], ["marker", "ink_highlighter", "Marker"], ["line", "pen_size_3", "Line"], ["arrow", "arrow_outward", "Arrow"], ["rect", "rectangle", "Box"], ["circle", "circle", "Circle"], ["text", "title", "Text"], ["erase", "ink_eraser", "Eraser"], ["laser", "point_scan", "Pointer that fades"]]
    function shoot(copy) { if (te.visible) te.done(); shooting = true; shootT.copy = copy; shootT.restart() }
    Timer { id: shootT; property bool copy: false; interval: 180; onTriggered: { sp.command = [Quickshell.env("HOME") + "/.local/bin/rice-tools", "shot", bd.screen.name].concat(copy ? ["copy"] : []); sp.running = true } }
    Process { id: sp; onExited: { bd.shooting = false; Sfx.play("select") } }
    Item {
        id: keys
        focus: true
        Keys.onPressed: function(e) {
            const c = e.modifiers & Qt.ControlModifier, k = e.key
            e.accepted = true
            if (k === Qt.Key_Escape) bd.open = false
            else if (c && k === Qt.Key_Z) { if (e.modifiers & Qt.ShiftModifier) pad.redo(); else pad.undo() }
            else if (c && k === Qt.Key_Y) pad.redo()
            else if (c && k === Qt.Key_S) bd.shoot(false)
            else if (c && k === Qt.Key_C) bd.shoot(true)
            else if (k === Qt.Key_Delete) { if (pad.held) pad.drop(); else pad.clear() }
            else if (k >= Qt.Key_1 && k <= Qt.Key_9) pad.tool = bd.tools[k - Qt.Key_1][0]
            else if (c && k === Qt.Key_V) ToolSvc.fetch("paste", "board")
            else if (c && k === Qt.Key_0) pad.zoomTo(1)
            else if (k === Qt.Key_Plus || k === Qt.Key_Equal) { if (pad.roam) pad.zoomTo(pad.zoom * 1.4) }
            else if (k === Qt.Key_Minus) { if (pad.roam) pad.zoomTo(pad.zoom / 1.4) }
            else if (k === Qt.Key_Backspace) pad.drop()
            else if (k === Qt.Key_BracketLeft) pad.size = Math.max(1, pad.size - 1)
            else if (k === Qt.Key_BracketRight) pad.size = Math.min(40, pad.size + 1)
            else if (k === Qt.Key_Space) { bd.stay = true; bd.open = false }
            else e.accepted = false
        }
    }
    // ---------- the pens ----------
    component B: Rectangle {
        id: bb
        property string icon: ""
        property string tip: ""
        property bool on: false
        property bool can: true
        signal hit()
        width: 44; height: 44; radius: Look.sq ? 0 : Look.rk * (on ? 15 : 22); color: on ? pal.primary : bm.containsMouse ? pal.cardHi : "transparent"; opacity: can ? 1 : 0.35
        Behavior on radius { NumberAnimation { duration: 240; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 140 } }
        MIcon { anchors.centerIn: parent; size: 22; name: bb.icon; glyph: ""; color: bb.on ? pal.inkPrimary : pal.fg }
        Rectangle { visible: bm.containsMouse; anchors.horizontalCenter: parent.horizontalCenter; y: -42; width: tt.implicitWidth + 20; height: 28; radius: Look.sq ? 0 : Look.rk * 14; color: pal.surface; Text { id: tt; anchors.centerIn: parent; text: bb.tip; color: pal.fg; font.family: Fonts.main; font.pixelSize: 12 } }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); if (te.visible) te.done(); if (bb.can) bb.hit(); keys.forceActiveFocus() } }
    }
    component Gap: Rectangle { width: 1; height: 26; anchors.verticalCenter: parent.verticalCenter; color: pal.line }
    Rectangle {
        visible: !bd.shooting && bd.open
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - height - 28 + (1 - bd.t) * 100
        width: br.implicitWidth + 20; height: 60; radius: Look.sq ? 0 : Look.rk * 30; color: pal.surface; border.width: 1; border.color: pal.line
        scale: Math.min(1, (parent.width - 30) / width)
        Frame { }
        MouseArea { anchors.fill: parent }
        Row {
            id: br
            anchors.centerIn: parent; spacing: 3
            Repeater { model: bd.tools; B { required property var modelData; required property int index; icon: modelData[1]; tip: Tr.t(modelData[2]) + "  ·  " + (index + 1); on: pad.tool === modelData[0]; onHit: pad.tool = modelData[0] } }
            B { visible: pad.tool === "rect" || pad.tool === "circle"; icon: "format_color_fill"; tip: Tr.t("Filled"); on: pad.fill; onHit: pad.fill = !pad.fill }
            Gap { }
            Repeater { model: bd.cols
                Item { id: ci; required property var modelData; readonly property bool on: Qt.colorEqual(pad.ink, modelData); width: 30; height: 44
                    Rectangle { anchors.centerIn: parent; width: ci.on ? 28 : 20; height: width; radius: Look.sq ? 0 : Look.rk * (ci.on ? 10 : 10); color: ci.modelData; border.width: ci.on ? 3 : 1; border.color: ci.on ? pal.primary : pal.dim; Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutBack } } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); pad.ink = ci.modelData; if (pad.tool === "erase" || pad.tool === "laser") pad.tool = "pen" } } } }
            Gap { }
            // how thick
            Item { width: 120; height: 44
                Rectangle { anchors.verticalCenter: parent.verticalCenter; x: 8; width: 104; height: 6; radius: 3; color: pal.track; Rectangle { width: (pad.size - 1) / 29 * parent.width; height: 6; radius: 3; color: pal.primary } }
                Rectangle { x: 8 + Math.min(1, (pad.size - 1) / 29) * 104 - width / 2; anchors.verticalCenter: parent.verticalCenter; width: Math.max(14, Math.min(30, pad.size)); height: width; radius: width / 2; color: pad.ink; border.width: 2; border.color: pal.primary }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; function at(x) { pad.size = Math.round(1 + Math.max(0, Math.min(1, (x - 8) / 104)) * 29) } onPressed: function(m) { at(m.x) } onPositionChanged: function(m) { if (pressed) at(m.x) } } }
            Gap { }
            B { icon: "undo"; tip: Tr.t("Undo") + "  ·  Ctrl+Z"; can: pad.canUndo; onHit: pad.undo() }
            B { icon: "redo"; tip: Tr.t("Redo"); can: pad.canRedo; onHit: pad.redo() }
            B { icon: "delete"; tip: pad.held ? Tr.t("Take it away") : Tr.t("Wipe it"); can: !pad.empty; onHit: if (pad.held) pad.drop(); else pad.clear() }
            B { icon: "add_photo_alternate"; tip: Tr.t("The picture you copied") + "  ·  Ctrl+V"; onHit: ToolSvc.fetch("paste", "board") }
            B { visible: pad.roam; icon: "screenshot_region"; tip: Tr.t("A part of the screen"); onHit: { bd.open = false; ToolSvc.fetch("region", "board") } }
            B { visible: pad.roam && Math.abs(pad.zoom - 1) > 0.01; icon: "fit_screen"; tip: Tr.t("See all of it"); onHit: pad.fit() }
            Gap { }
            B { icon: bd.paper === "glass" ? "layers" : bd.paper === "dark" ? "dark_mode" : "light_mode"; tip: bd.paper === "glass" ? Tr.t("Over your apps") : bd.paper === "dark" ? Tr.t("Dark paper") : Tr.t("White paper"); onHit: bd.set("paper", ({ glass: "dark", dark: "light", light: "glass" })[bd.paper]) }
            B { icon: bd.grid === "lines" ? "grid_4x4" : bd.grid === "dots" ? "grain" : "grid_off"; tip: Tr.t("Grid"); on: bd.grid !== "off"; onHit: bd.set("grid", ({ off: "dots", dots: "lines", lines: "off" })[bd.grid]) }
            B { icon: "content_copy"; tip: Tr.t("Copy") + "  ·  Ctrl+C"; onHit: bd.shoot(true) }
            B { icon: "save"; tip: Tr.t("Save") + "  ·  Ctrl+S"; onHit: bd.shoot(false) }
            B { icon: "keep"; tip: Tr.t("Leave it there and work on") + "  ·  " + Tr.t("Space"); can: !pad.empty; onHit: { bd.stay = true; bd.open = false } }
            B { icon: "close"; tip: Tr.t("Close") + "  ·  Esc"; onHit: bd.open = false }
        }
    }
}
