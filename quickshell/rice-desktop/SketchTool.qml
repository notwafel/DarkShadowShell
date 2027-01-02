import Quickshell
import Quickshell.Io
import QtQuick

// V10, the tools: the sketch. An endless sheet you can zoom, small beside the row of tools or big over most of the screen; a part of
// the screen, a copied picture or a file lands on it and can be moved, made bigger and drawn on. It is kept (ToolSvc.qml).
FocusScope {
    id: sk
    property var pal: null
    readonly property var tp: ToolSvc
    readonly property bool wide: tp.wide
    implicitHeight: wide ? 4000 : 560
    readonly property var cols: ["#f5f5f5", "#ff5a5a", "#ff9f43", "#ffd54f", "#66bb6a", "#4db6ac", "#5c9dff", "#a67cf0", "#f48fb1", "#16171a"]
    readonly property string home: Quickshell.env("HOME")
    function export_(copy) {
        if (pad.empty) return
        Sfx.play("select")
        const d = copy ? home + "/.cache/rice/sketch.png" : "/tmp/rice-sketch-" + Date.now() + ".png"
        pad.snap(d, String(Qt.rgba(pal.card.r, pal.card.g, pal.card.b, 1)), function(ok) {
            if (!ok) return
            Quickshell.execDetached(copy ? ["bash", "-c", "wl-copy -t image/png < \"$1\"", "_", d] : ["bash", "-c", "p=\"$(xdg-user-dir PICTURES 2>/dev/null)\"; [ -n \"$p\" ] && [ \"$p\" != \"$HOME\" ] || p=\"$HOME/Pictures\"; mkdir -p \"$p/Drawings\"; f=\"$p/Drawings/sketch-$(date +%F-%H%M%S).png\"; mv \"$1\" \"$f\" && notify-send -a 'DarkShadowShell Reimagined' -i \"$f\" \"$2\" \"$f\"", "_", d, Tr.t("Drawing saved")])
        })
    }
    Component.onCompleted: { tp.readSketch(); pad.put(tp.sketch); const v = tp.sketchView; pad.zoom = v.z || 1; pad.vx = v.x || 0; pad.vy = v.y || 0; ready = true; take() }
    property bool ready: false
    function take() { if (tp.incoming !== "" && paper.width > 10) { const f = tp.incoming; tp.incoming = ""; pad.addImage(f) } }
    Connections { target: tp; function onIncomingChanged() { sk.take() } }
    Timer { interval: 200; repeat: true; running: tp.incoming !== ""; onTriggered: sk.take() }
    focus: true
    Keys.onPressed: function(e) {
        const c = e.modifiers & Qt.ControlModifier, k = e.key
        e.accepted = true
        if (c && k === Qt.Key_Z) { if (e.modifiers & Qt.ShiftModifier) pad.redo(); else pad.undo() }
        else if (c && k === Qt.Key_Y) pad.redo()
        else if (c && k === Qt.Key_V) tp.fetch("paste", "sketch")
        else if (c && k === Qt.Key_C) sk.export_(true)
        else if (c && k === Qt.Key_S) sk.export_(false)
        else if (c && k === Qt.Key_D) pad.twice()
        else if (k === Qt.Key_Delete || k === Qt.Key_Backspace) pad.drop()
        else if (k === Qt.Key_Plus || k === Qt.Key_Equal) pad.zoomTo(pad.zoom * 1.4)
        else if (k === Qt.Key_Minus) pad.zoomTo(pad.zoom / 1.4)
        else if (k === Qt.Key_0) pad.zoomTo(1)
        else if (k === Qt.Key_F) pad.fit()
        else if (k === Qt.Key_Space) { if (!e.isAutoRepeat) pad.grab = true }
        else e.accepted = false
    }
    Keys.onReleased: function(e) { if (e.key === Qt.Key_Space && !e.isAutoRepeat) { pad.grab = false; e.accepted = true } }

    component B: Rectangle {
        id: bb
        property string icon: ""
        property string tip: ""
        property bool on: false
        property bool can: true
        property real s: 34
        signal hit()
        width: s; height: s; radius: Look.sq ? 0 : Look.rk * (on || bm.pressed ? s * 0.32 : s / 2); color: on ? sk.pal.primary : bm.containsMouse && can ? sk.pal.cardHi : sk.pal.card; opacity: can ? 1 : 0.4
        Behavior on radius { NumberAnimation { duration: Look.ms(300); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } Behavior on color { ColorAnimation { duration: 140 } }
        MIcon { anchors.centerIn: parent; size: 18; name: bb.icon; glyph: ""; color: bb.on ? sk.pal.inkPrimary : sk.pal.fg }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onContainsMouseChanged: tipL.say(containsMouse ? bb.tip : ""); onClicked: { sk.endText(); if (bb.can) { Sfx.play("click"); bb.hit() } sk.forceActiveFocus() } }
    }
    function endText() { if (te.visible) te.done() }

    Rectangle {
        id: paper
        width: parent.width; height: parent.height - tools.height - 10; radius: Look.sq ? 0 : Look.rk * 22; color: sk.pal.card; clip: true
        DrawPad {
            id: pad
            anchors.fill: parent; roam: true; dots: true; dotInk: Qt.alpha(sk.pal.fg, 0.13); ink: sk.cols[0]; size: 4; font: Fonts.main
            onChanged: tp.sketch = strokes
            onZoomChanged: keep.restart(); onVxChanged: keep.restart(); onVyChanged: keep.restart()
            onWantText: function(x, y) { sk.endText(); te.x = x; te.y = y; te.text = ""; te.visible = true; te.forceActiveFocus() }
        }
        Timer { id: keep; interval: 500; onTriggered: if (sk.ready) tp.sketchView = { z: pad.zoom, x: pad.vx, y: pad.vy } }
        TextEdit { id: te; visible: false; color: pad.ink; font.family: Fonts.main; font.pixelSize: Math.max(6, Math.round((pad.size * 5 + 12)))
            function done() { visible = false; if (text.trim() !== "") { const s = { k: "text", c: String(pad.ink), w: ((pad.size * 5 + 12) / pad.zoom - 12) / 5, p: [pad.wx(x), pad.wy(y)], t: text }; pad.push(s) } sk.forceActiveFocus() }
            Keys.onEscapePressed: done()
            Keys.onPressed: function(e) { if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !(e.modifiers & Qt.ShiftModifier)) { done(); e.accepted = true } }
            Rectangle { z: -1; anchors.fill: parent; anchors.margins: -6; radius: 6; color: Qt.rgba(0.5, 0.5, 0.5, 0.18); border.width: 1; border.color: pad.ink } }
        Column { visible: pad.empty && !pad.cur; anchors.centerIn: parent; spacing: 6
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.t("Draw here"); color: sk.pal.fg; font.family: Fonts.main; font.pixelSize: 15; font.weight: Font.DemiBold }
            Text { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, paper.width - 40); wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; text: Tr.t("The wheel zooms, the middle button moves the sheet. Drop a picture here, or press Ctrl+V"); color: sk.pal.dim; font.family: Fonts.main; font.pixelSize: 12 } }
        // small or big
        B { anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10; color: sk.pal.surface; icon: sk.wide ? "close_fullscreen" : "open_in_full"; tip: sk.wide ? Tr.t("Smaller") : Tr.t("Bigger"); onHit: tp.wide = !tp.wide }
        // how near
        Rectangle { x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; width: zr.width + 8; height: 38; radius: Look.sq ? 0 : Look.rk * 19; color: sk.pal.surface
            Row { id: zr; x: 4; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                B { s: 30; color: "transparent"; icon: "remove"; tip: Tr.t("Farther"); onHit: pad.zoomTo(pad.zoom / 1.4) }
                Item { width: 50; height: 30; Text { anchors.centerIn: parent; text: Math.round(pad.zoom * 100) + "%"; color: sk.pal.fg; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.DemiBold } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); pad.zoomTo(1) } } }
                B { s: 30; color: "transparent"; icon: "add"; tip: Tr.t("Nearer"); onHit: pad.zoomTo(pad.zoom * 1.4) }
                B { s: 30; color: "transparent"; icon: "fit_screen"; tip: Tr.t("See all of it"); can: !pad.empty; onHit: pad.fit() } } }
        // what the sign under the pointer does
        Rectangle { id: tipL; property string t: ""; function say(x) { if (x !== "") { t = x; op.stop(); opacity = 1 } else op.restart() }
            opacity: 0; visible: opacity > 0.01; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 12; width: tl.implicitWidth + 22; height: 30; radius: Look.sq ? 0 : Look.rk * 15; color: sk.pal.surface
            Behavior on width { NumberAnimation { duration: Look.ms(180); easing.type: Easing.OutCubic } }
            SequentialAnimation { id: op; PauseAnimation { duration: 260 } NumberAnimation { target: tipL; property: "opacity"; to: 0; duration: 160 } }
            Text { id: tl; anchors.centerIn: parent; text: tipL.t; color: sk.pal.fg; font.family: Fonts.main; font.pixelSize: 12 } }
        Rectangle { visible: tp.fetchWhy === "none"; anchors.horizontalCenter: parent.horizontalCenter; y: 14; width: nT.implicitWidth + 28; height: 34; radius: Look.sq ? 0 : Look.rk * 17; color: sk.pal.surface; Text { id: nT; anchors.centerIn: parent; text: Tr.t("You have not copied a picture"); color: sk.pal.fg; font.family: Fonts.main; font.pixelSize: 13 }
            Timer { interval: 2600; running: parent.visible; onTriggered: tp.fetchWhy = "" } }
    }
    Flow {
        id: tools
        anchors.bottom: parent.bottom; width: parent.width; spacing: 4
        Repeater { model: [["pick", "arrow_selector_tool", "Pick and move"], ["hand", "pan_tool", "Move the sheet"], ["pen", "stylus", "Pen"], ["marker", "ink_highlighter", "Marker"], ["line", "pen_size_3", "Line"], ["arrow", "arrow_outward", "Arrow"], ["rect", "rectangle", "Box"], ["circle", "circle", "Circle"], ["text", "title", "Text"], ["erase", "ink_eraser", "Eraser"]]
            B { required property var modelData; icon: modelData[1]; tip: Tr.t(modelData[2]); on: pad.tool === modelData[0]; onHit: pad.tool = modelData[0] } }
        Item { width: sk.wide ? 14 : 0; height: 34; visible: sk.wide }
        Repeater { model: sk.cols
            Item { id: co; required property var modelData; readonly property bool on: Qt.colorEqual(pad.ink, modelData); width: 24; height: 34
                Rectangle { anchors.centerIn: parent; width: co.on ? 24 : 20; height: width; radius: Look.sq ? 0 : Look.rk * (co.on ? 9 : 10); color: co.modelData; border.width: co.on ? 3 : 1; border.color: co.on ? sk.pal.primary : sk.pal.line; Behavior on width { NumberAnimation { duration: Look.ms(260); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { sk.endText(); Sfx.play("click"); pad.ink = co.modelData; if (pad.held && pad.held.k !== "img") { const i = pad.picked; pad.set(pad.strokes.map(function(s, j) { return j === i ? Object.assign({}, s, { c: String(pad.ink) }) : s })); pad.picked = i } sk.forceActiveFocus() } } } }
        // how thick
        Item { width: 92; height: 34
            Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 80; height: 5; radius: 2.5; color: sk.pal.track; Rectangle { width: (pad.size - 1) / 29 * parent.width; height: 5; radius: 2.5; color: sk.pal.primary } }
            Rectangle { x: 6 + (pad.size - 1) / 29 * 80 - width / 2; anchors.verticalCenter: parent.verticalCenter; width: Math.max(12, Math.min(24, pad.size + 8)); height: width; radius: width / 2; color: pad.ink; border.width: 2; border.color: sk.pal.primary }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; preventStealing: true; function at(x) { pad.size = Math.round(1 + Math.max(0, Math.min(1, (x - 6) / 80)) * 29) } onPressed: function(m) { at(m.x) } onPositionChanged: function(m) { if (pressed) at(m.x) } } }
        Item { width: sk.wide ? 14 : 0; height: 34; visible: sk.wide }
        B { icon: "screenshot_region"; tip: Tr.t("A part of the screen"); onHit: tp.fetch("region", "sketch") }
        B { icon: "screenshot_monitor"; tip: Tr.t("The whole screen"); onHit: tp.fetch("screen", "sketch") }
        B { icon: "content_paste"; tip: Tr.t("The picture you copied") + "  ·  Ctrl+V"; onHit: tp.fetch("paste", "sketch") }
        B { icon: "undo"; tip: Tr.t("Undo") + "  ·  Ctrl+Z"; can: pad.canUndo; onHit: pad.undo() }
        B { icon: "redo"; tip: Tr.t("Redo"); can: pad.canRedo; onHit: pad.redo() }
        B { icon: pad.held ? "delete" : "delete_sweep"; tip: pad.held ? Tr.t("Take it away") : Tr.t("Wipe it"); can: !pad.empty; onHit: if (pad.held) pad.drop(); else pad.clear() }
        B { icon: "format_color_fill"; tip: Tr.t("Filled"); on: pad.fill; onHit: pad.fill = !pad.fill }
        B { icon: "content_copy"; tip: Tr.t("Copy") + "  ·  Ctrl+C"; can: !pad.empty; onHit: sk.export_(true) }
        B { icon: "save"; tip: Tr.t("Save") + "  ·  Ctrl+S"; can: !pad.empty; onHit: sk.export_(false) }
    }
}
