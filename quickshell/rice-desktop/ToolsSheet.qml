import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "calc.js" as Calc

// V10: the tools themselves. The row of signs grows out of the edge of the screen, and an open tool is the same piece grown
// wider: one surface, like Material's containers that turn into each other. Made when you ask for it (ToolsPanel.qml), its state
// is in ToolSvc.qml.
PanelWindow {
    readonly property var tp: ToolSvc
    id: w
    screen: Mon.screen
    color: "transparent"
    anchors { right: !tp.left; left: tp.left; top: true; bottom: true }
    implicitWidth: 560
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-tools"      // (its glass: config/hypr/rice-rofi.lua, bin/rice-rofi)
    WlrLayershell.keyboardFocus: tp.tool !== "" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // ---------- how it moves ----------
    // t: how much of the row is out of the edge, o: how far the tool is open. It starts with the second frame: the first one takes
    // longer (everything is made in it), and the way in was over before it could be seen
    property bool here: false
    FrameAnimation { property int n: 0; running: !w.here; onTriggered: if (++n >= 2) w.here = true }
    readonly property bool out: tp.shown && here
    readonly property bool wide: out && tp.tool !== ""
    property real t: 0
    property real o: 0
    onOutChanged: { tA.stop(); tA.to = out ? 1 : 0; tA.duration = Look.ms(out ? 460 : 260); tA.easing.bezierCurve = out ? Look.spatial : Look.away; tA.start() }
    onWideChanged: { oA.stop(); oA.to = wide ? 1 : 0; oA.duration = Look.ms(wide ? 520 : 300); oA.easing.bezierCurve = wide ? Look.spatial : Look.emph; oA.start() }
    NumberAnimation { id: tA; target: w; property: "t"; easing.type: Easing.BezierSpline; onFinished: if (!tp.shown) ToolSvc.up = false }
    NumberAnimation { id: oA; target: w; property: "o"; easing.type: Easing.BezierSpline }
    Component.onCompleted: ToolSvc.up = true
    Connections { target: tp; function onShownChanged() { if (!tp.shown && !w.here) ToolSvc.up = false } }
    readonly property real t1: Math.max(0, Math.min(1, t))
    readonly property real o1: Math.max(0, Math.min(1, o))
    function part(v, from, to) { return Math.max(0, Math.min(1, (v - from) / (to - from))) }

    mask: Region { item: catcher }
    Item { id: catcher; x: tp.left ? 0 : parent.width - width; width: Math.max(24, shell.seen + 16); y: shell.y - 26; height: shell.height + 52 }
    NPal { id: pal; theme: "shell"; alpha: Look.panel; cardAlpha: Look.tiles }
    NiriBlur { win: w; items: [shell, earA, earB]; radius: 30 }

    Item {
        id: all
        anchors.fill: parent
        // the pointer went away: the row goes too (an open tool stays until you close it). It is on the item that holds everything:
        // a sign under the pointer takes the pointer for itself, and a sibling below it was told that it had left
        HoverHandler { id: hv; onHoveredChanged: if (hovered) outT.stop(); else outT.restart() }
        Timer { interval: 2600; running: true; onTriggered: if (!hv.hovered) outT.restart() }        // (it was opened without coming to it)
        Timer { id: outT; interval: 800; onTriggered: if (!hv.hovered && tp.tool === "" && tp.shown) tp.hide() }

        // ---------- the one surface ----------
        Rectangle {
            id: shell
            readonly property real bleed: 60                     // it goes on past the edge, so a spring never shows a gap there
            readonly property real railW: 60
            readonly property real railH: rc.implicitHeight + 20
            readonly property real sheetW: 412
            property real sheetH: Math.min(all.height - 80, head.height + (ld.item ? ld.item.implicitHeight : 300) + 42)
            Behavior on sheetH { enabled: w.o > 0.9; NumberAnimation { duration: Look.ms(440); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
            readonly property real openW: railW + sheetW * w.o
            readonly property real seen: Math.max(0, openW * (0.2 + 0.8 * w.t) - (railW + 14) * (1 - w.t))      // how much of it is on the screen
            width: seen + bleed; height: (railH + (Math.max(railH, sheetH) - railH) * w.o) * (0.5 + 0.5 * w.t)
            x: tp.left ? -bleed : all.width - seen
            y: Math.round((all.height - height) / 2)
            readonly property real rr: Look.sq ? 0 : 30
            topLeftRadius: tp.left ? 0 : rr; bottomLeftRadius: tp.left ? 0 : rr; topRightRadius: tp.left ? rr : 0; bottomRightRadius: tp.left ? rr : 0
            color: pal.surface
            visible: seen > 0.5
            clip: true
            Frame { }
            MouseArea { anchors.fill: parent }

            // ---------- the row of signs ----------
            Item {
                id: rail
                width: shell.railW; height: shell.railH
                x: tp.left ? shell.bleed + Math.min(0, shell.seen - shell.openW) : shell.seen - Math.min(shell.seen, shell.openW) + Math.max(0, shell.openW - width)
                y: (shell.height - height) / 2
                // the mark of the open one runs to the next sign: the front edge first, the back edge after it
                readonly property int at: rc.list.indexOf(tp.tool)
                property int was: 0
                property real y0: 0
                property real y1: 0
                onAtChanged: if (at >= 0) { const down = at >= was, first = w.o < 0.1; mA.stop(); mB.stop(); mA.to = at * 48; mB.to = at * 48 + 44; mA.duration = first ? 1 : Look.ms(down ? 460 : 280); mB.duration = first ? 1 : Look.ms(down ? 280 : 460); mA.start(); mB.start(); was = at }
                NumberAnimation { id: mA; target: rail; property: "y0"; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial }
                NumberAnimation { id: mB; target: rail; property: "y1"; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial }
                Rectangle { x: 8 + (1 - k) * 12; width: 44 - (1 - k) * 24; y: 10 + rail.y0 + (1 - k) * 12; height: Math.max(8, rail.y1 - rail.y0 - (1 - k) * 24); radius: Look.sq ? 0 : 15; color: pal.primary
                    property real k: tp.tool !== "" ? 1 : 0; opacity: Math.min(1, k * 1.6); visible: k > 0.01
                    Behavior on k { NumberAnimation { duration: Look.ms(340); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } }
                Column {
                    id: rc
                    readonly property var list: tp.conf.order.filter(function(k) { return !!tp.defs[k] }).concat(["board"])
                    x: 8; y: 10; spacing: 4
                    Repeater {
                        model: rc.list
                        delegate: Item {
                            id: rb
                            required property var modelData
                            required property int index
                            readonly property bool on: tp.tool === modelData
                            width: 44; height: 44
                            // one after the other out of the edge
                            property real k: 0
                            SequentialAnimation { running: w.here; PauseAnimation { duration: Look.ms(70 + rb.index * 26) } NumberAnimation { target: rb; property: "k"; to: 1; duration: Look.ms(430); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
                            Item {
                                anchors.fill: parent
                                opacity: Math.max(0, Math.min(1, rb.k * 1.3)); scale: 0.55 + 0.45 * rb.k
                                transform: Translate { x: (tp.left ? -1 : 1) * (1 - rb.k) * 26 }
                                // under the pointer: a round layer that turns into a square one while you press
                                Rectangle { anchors.centerIn: parent; width: 44; height: 44; color: rb.on ? pal.inkPrimary : pal.fg
                                    opacity: rm.pressed ? 0.16 : rm.containsMouse ? 0.1 : 0; scale: rm.containsMouse ? 1 : 0.6; radius: Look.sq ? 0 : rb.on || rm.pressed ? 14 : 22
                                    Behavior on opacity { NumberAnimation { duration: Look.ms(200); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects } }
                                    Behavior on scale { NumberAnimation { duration: Look.ms(350); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.quick } }
                                    Behavior on radius { NumberAnimation { duration: Look.ms(350); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } }
                                MIcon { anchors.centerIn: parent; size: 22; name: rb.modelData === "board" ? "ink_pen" : tp.defs[rb.modelData][0]; glyph: ""; color: rb.on ? pal.inkPrimary : pal.fg
                                    Behavior on color { ColorAnimation { duration: Look.ms(200) } }
                                    scale: rm.pressed ? 0.84 : rm.containsMouse ? 1.14 : 1
                                    Behavior on scale { NumberAnimation { duration: Look.ms(350); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.quick } } }
                                // the timer runs: how much is left
                                Rectangle { visible: rb.modelData === "timer" && !rb.on && TimerSvc.runs; anchors.horizontalCenter: parent.horizontalCenter; y: 32; width: tT.implicitWidth + 8; height: 15; radius: 7; color: pal.primary
                                    Text { id: tT; anchors.centerIn: parent; text: TimerSvc.clock(TimerSvc.rest, true); color: pal.inkPrimary; font.family: Fonts.numbers; font.pixelSize: 9; font.weight: Font.Bold } }
                            }
                            MouseArea { id: rm; anchors.fill: parent; anchors.margins: -2; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onContainsMouseChanged: if (containsMouse) tip.at = rb.index
                                onClicked: { Sfx.play("click"); if (rb.modelData === "board") { tp.hide(); Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-tools", "board"]) } else if (rb.on) tp.tool = ""; else tp.show(rb.modelData) } }
                        }
                    }
                }
                readonly property bool over: rh.hovered
                HoverHandler { id: rh }
            }
            // ---------- the open one ----------
            Item {
                id: sheet
                readonly property real k: w.part(w.o, 0.25, 0.85) * w.t1
                width: shell.sheetW; height: shell.height
                x: (tp.left ? rail.x + rail.width : rail.x - width) + (tp.left ? -1 : 1) * (1 - w.o1) * 44
                opacity: k; visible: w.o > 0.01
                Item { id: head; x: 22; y: 16; width: parent.width - 38; height: 38
                    Text { anchors.verticalCenter: parent.verticalCenter; opacity: ld.opacity; text: ld.now !== "" ? Tr.t(tp.defs[ld.now][1]) : ""; color: pal.fg; font.family: Fonts.title; font.pixelSize: 20; font.weight: Font.Bold }
                    Rectangle { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 36; height: 36; radius: Look.sq ? 0 : xm.pressed ? 11 : 18; color: xm.containsMouse ? pal.cardHi : pal.card
                        Behavior on radius { NumberAnimation { duration: Look.ms(300); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } Behavior on color { ColorAnimation { duration: 160 } }
                        MIcon { anchors.centerIn: parent; size: 18; name: "close"; glyph: ""; color: pal.fg; rotation: xm.containsMouse ? 90 : 0; Behavior on rotation { NumberAnimation { duration: Look.ms(400); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } }
                        MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); tp.hide() } } } }
                FocusScope {
                    id: body
                    x: 18; y: head.y + head.height + 10; width: parent.width - 32; height: Math.max(0, shell.sheetH - y - 16); focus: true
                    Keys.onEscapePressed: tp.hide()
                    // from one tool to the next: the old one leaves up or down, the new one comes after it from the other side
                    Loader { id: ld; width: parent.width; height: parent.height; focus: true
                        property string now: ""
                        property int way: 1
                        function go() {
                            if (tp.tool === "" || tp.tool === now) return
                            if (now === "" || w.o < 0.5) { sw.stop(); y = 0; opacity = 1; now = tp.tool; return }
                            way = rc.list.indexOf(tp.tool) >= rc.list.indexOf(now) ? 1 : -1
                            sw.restart()
                        }
                        Connections { target: tp; function onToolChanged() { ld.go() } }
                        Component.onCompleted: go()
                        sourceComponent: ({ calc: cCalc, convert: cConv, notes: cNotes, timer: cTimer, draw: cDraw, system: cSys, clicker: cClick })[now] || null
                        onLoaded: item.forceActiveFocus()
                        SequentialAnimation { id: sw
                            ParallelAnimation {
                                NumberAnimation { target: ld; property: "opacity"; to: 0; duration: Look.ms(100) }
                                NumberAnimation { target: ld; property: "y"; to: -24 * ld.way; duration: Look.ms(100); easing.type: Easing.InQuad } }
                            ScriptAction { script: { if (tp.tool !== "") ld.now = tp.tool; ld.y = 40 * ld.way } }
                            ParallelAnimation {
                                NumberAnimation { target: ld; property: "opacity"; to: 1; duration: Look.ms(240) }
                                NumberAnimation { target: ld; property: "y"; to: 0; duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } } }
                }
            }
        }
        // the soft corners where it leaves the edge
        Ear { id: earA; r: Look.sq ? 0 : 24 * w.t1; turn: tp.left ? 3 : 2; fill: pal.surface; x: tp.left ? 0 : all.width - width; y: shell.y - height }
        Ear { id: earB; r: Look.sq ? 0 : 24 * w.t1; turn: tp.left ? 0 : 1; fill: pal.surface; x: tp.left ? 0 : all.width - width; y: shell.y + shell.height }

        // the name of the sign under the pointer: one label that glides along
        Rectangle {
            id: tip
            property int at: 0
            readonly property bool on: rail.over && tp.tool === "" && w.t > 0.8
            property real k: on ? 1 : 0
            Behavior on k { NumberAnimation { duration: Look.ms(tip.on ? 320 : 160); easing.type: Easing.BezierSpline; easing.bezierCurve: tip.on ? Look.spatial : Look.accel } }
            readonly property string say: rc.list[at] === "board" ? Tr.t("Draw on the screen") : tp.defs[rc.list[at]] ? Tr.t(tp.defs[rc.list[at]][1]) : ""
            width: nm.implicitWidth + 26; height: 34; radius: Look.sq ? 0 : 17; color: pal.surface
            Behavior on width { enabled: tip.k > 0.5; NumberAnimation { duration: Look.ms(300); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
            y: shell.y + rail.y + 10 + at * 48 + 5
            Behavior on y { enabled: tip.k > 0.5; NumberAnimation { duration: Look.ms(340); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
            x: tp.left ? shell.seen + 12 - (1 - k) * 18 : all.width - shell.seen - 12 - width + (1 - k) * 18
            opacity: Math.max(0, Math.min(1, k)); scale: 0.8 + 0.2 * k; transformOrigin: tp.left ? Item.Left : Item.Right; visible: k > 0.01
            Text { id: nm; anchors.centerIn: parent; text: tip.say; color: pal.fg; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium }
        }
    }

    // ---------- parts ----------
    component Key: Rectangle {
        id: ky
        property string text: ""
        property string icon: ""
        property bool main: false
        property bool soft: false
        property real px: 19
        signal hit()
        height: 52; radius: Look.sq ? 0 : km.pressed ? 13 : Math.min(26, height / 2); color: main ? pal.primary : soft ? pal.container : km.containsMouse ? pal.cardHi : pal.card
        Behavior on radius { NumberAnimation { duration: Look.ms(300); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } Behavior on color { ColorAnimation { duration: 140 } }
        scale: km.pressed ? 0.95 : 1; Behavior on scale { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.quick } }
        Text { visible: ky.icon === ""; anchors.centerIn: parent; text: ky.text; color: ky.main ? pal.inkPrimary : ky.soft ? pal.inkContainer : pal.fg; font.family: Fonts.numbers; font.pixelSize: ky.px; font.weight: Font.Medium }
        MIcon { visible: ky.icon !== ""; anchors.centerIn: parent; size: ky.px + 2; name: ky.icon; glyph: ""; color: ky.main ? pal.inkPrimary : ky.soft ? pal.inkContainer : pal.fg }
        MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); ky.hit() } }
    }
    component Chip: Rectangle {
        id: ch
        property string text: ""
        property bool on: false
        signal hit()
        width: ct.implicitWidth + 24; height: 32; radius: Look.sq ? 0 : on ? 11 : 16; color: on ? pal.primary : cm.containsMouse ? pal.cardHi : pal.card
        Behavior on radius { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } } Behavior on color { ColorAnimation { duration: 160 } }
        scale: cm.pressed ? 0.93 : 1; Behavior on scale { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.quick } }
        Text { id: ct; anchors.centerIn: parent; text: ch.text; color: ch.on ? pal.inkPrimary : pal.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); ch.hit() } }
    }
    component Line: Rectangle {
        id: ln
        property alias text: li.text
        property string hint: ""
        property alias input: li
        signal enter()
        height: 44; radius: Look.sq ? 0 : 16; color: pal.card; border.width: li.activeFocus ? 2 : 0; border.color: pal.primary
        TextInput { id: li; x: 14; width: parent.width - 28; anchors.verticalCenter: parent.verticalCenter; clip: true; color: pal.fg; selectionColor: pal.primary; selectedTextColor: pal.inkPrimary; font.family: Fonts.main; font.pixelSize: 15; onAccepted: ln.enter()
            Text { visible: li.text === ""; text: ln.hint; color: pal.dim; font: li.font } }
    }

    // ================= calculator =================
    Component { id: cCalc; FocusScope {
        id: ca
        implicitHeight: cc.implicitHeight
        property bool more: false
        property bool deg: true
        property real ans: 0
        property var past: []
        readonly property var res: Calc.calc(ci.text, deg, ans)
        function add(s) { ci.insert(ci.cursorPosition, s); ci.forceActiveFocus() }
        function eq() { if (res === null) return; const r = Calc.show(res); past = [[ci.text, r]].concat(past).slice(0, 20); ans = res; ci.text = r }
        Column { id: cc; width: parent.width; spacing: 8
            Rectangle { width: parent.width; height: 118; radius: Look.sq ? 0 : 22; color: pal.card
                ListView { x: 16; y: 8; width: parent.width - 32; height: 24; clip: true; orientation: ListView.Horizontal; layoutDirection: Qt.RightToLeft; spacing: 14; model: ca.past
                    delegate: Text { required property var modelData; text: modelData[0] + " = " + modelData[1]; color: pal.dim; font.family: Fonts.numbers; font.pixelSize: 12; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ca.add(parent.modelData[1]) } } }
                TextInput { id: ci; focus: true; x: 16; y: 34; width: parent.width - 32; horizontalAlignment: Text.AlignRight; clip: true; color: pal.fg; font.family: Fonts.numbers; font.pixelSize: 26; selectionColor: pal.primary; selectedTextColor: pal.inkPrimary
                    onAccepted: ca.eq(); Keys.onPressed: function(e) { if (e.text === "=") { ca.eq(); e.accepted = true } } }
                Text { x: 16; y: 74; width: parent.width - 32; horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft; text: ca.res !== null ? "= " + Calc.show(ca.res) : ""; color: pal.primary; font.family: Fonts.numbers; font.pixelSize: 22; font.weight: Font.Bold
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Quickshell.execDetached(["wl-copy", Calc.show(ca.res)]); Sfx.play("select"); ca.said = true; saidT.restart() } } }
                Text { visible: ca.said; x: 16; y: 82; text: Tr.t("Copied"); color: pal.dim; font.family: Fonts.main; font.pixelSize: 12 } }
            Row { spacing: 6; Chip { text: Tr.t("Scientific"); on: ca.more; onHit: ca.more = !ca.more } Chip { visible: ca.more; text: ca.deg ? Tr.t("Degrees") : Tr.t("Radians"); onHit: ca.deg = !ca.deg } }
            Grid { visible: ca.more; columns: 6; spacing: 6; Repeater { model: ["sin(", "cos(", "tan(", "ln(", "log(", "√(", "asin(", "acos(", "atan(", "π", "e", "^", "!", "abs(", "exp(", "cbrt(", "log2(", "ans"]
                Key { required property var modelData; width: (cc.width - 30) / 6; height: 38; px: 14; text: modelData.replace("(", ""); onHit: ca.add(modelData) } } }
            Grid { columns: 4; spacing: 6; Repeater { model: ["C", "( )", "%", "÷", "7", "8", "9", "×", "4", "5", "6", "−", "1", "2", "3", "+", "0", ".", "⌫", "="]
                Key { required property var modelData; width: (cc.width - 18) / 4; text: modelData === "⌫" ? "" : modelData; icon: modelData === "⌫" ? "backspace" : ""; main: modelData === "="; soft: "÷×−+".indexOf(modelData) >= 0
                    onHit: { if (modelData === "C") ci.text = ""; else if (modelData === "=") ca.eq(); else if (modelData === "⌫") { if (ci.cursorPosition > 0) ci.remove(ci.cursorPosition - 1, ci.cursorPosition) }
                        else if (modelData === "( )") ca.add((ci.text.match(/\(/g) || []).length > (ci.text.match(/\)/g) || []).length && /[\d).πe!%]$/.test(ci.text) ? ")" : "("); else ca.add(modelData) } } } }
        }
        property bool said: false
        Timer { id: saidT; interval: 1200; onTriggered: ca.said = false }
    } }

    // ================= converter =================
    Component { id: cConv; FocusScope {
        id: cv
        implicitHeight: vc.implicitHeight
        property string kind: "Length"
        property string a: "m"
        property string b: "km"
        readonly property var us: Object.keys(Calc.UNITS[kind])
        onKindChanged: { a = us[0]; b = us[1] }
        readonly property var num: Calc.calc(vi.text, true, 0)
        Column { id: vc; width: parent.width; spacing: 10
            Flow { width: parent.width; spacing: 6; Repeater { model: Object.keys(Calc.UNITS); Chip { required property var modelData; text: Tr.t(modelData === "Volume" ? "Capacity" : modelData); on: cv.kind === modelData; onHit: cv.kind = modelData } } }
            Line { id: vl; property alias t: vl.input; width: parent.width; text: "1"; hint: Tr.t("How much"); Component.onCompleted: { input.focus = true; input.selectAll() } }
            Flow { width: parent.width; spacing: 5; Repeater { model: cv.us; Chip { required property var modelData; text: modelData; on: cv.a === modelData; onHit: cv.a = modelData } } }
            Item { width: parent.width; height: 96
                Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : 24; color: pal.container
                    Text { anchors.centerIn: parent; width: parent.width - 110; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 14; text: cv.num === null ? "–" : Calc.show(Calc.convert(cv.kind, cv.num, cv.a, cv.b)) + " " + cv.b; color: pal.inkContainer; font.family: Fonts.numbers; font.pixelSize: 30; font.weight: Font.Bold }
                    MIcon { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; size: 20; name: "content_copy"; glyph: ""; color: pal.inkContainer; MouseArea { anchors.fill: parent; anchors.margins: -10; cursorShape: Qt.PointingHandCursor; onClicked: if (cv.num !== null) { Sfx.play("select"); Quickshell.execDetached(["wl-copy", Calc.show(Calc.convert(cv.kind, cv.num, cv.a, cv.b))]) } } }
                    MIcon { x: 18; anchors.verticalCenter: parent.verticalCenter; size: 22; name: "swap_vert"; glyph: ""; color: pal.inkContainer; MouseArea { anchors.fill: parent; anchors.margins: -10; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); const q = cv.a; cv.a = cv.b; cv.b = q } } } } }
            Flow { width: parent.width; spacing: 5; Repeater { model: cv.us; Chip { required property var modelData; text: modelData; on: cv.b === modelData; onHit: cv.b = modelData } } }
        }
        readonly property alias vi: vl.input
    } }

    // ================= notes =================
    Component { id: cNotes; FocusScope {
        id: no
        implicitHeight: 460
        property var notes: []
        property int at: 0
        FileView { id: nf; path: Quickshell.env("HOME") + "/.config/rice/notes.json"; printErrors: false; atomicWrites: true
            onLoaded: { try { const j = JSON.parse(text()); if (Array.isArray(j)) no.notes = j.filter(function(x) { return typeof x === "string" }) } catch (e) { } no.open(0) } onLoadFailed: no.open(0) }
        property bool filling: false
        function open(i) { if (!notes.length) notes = [""]; at = Math.max(0, Math.min(notes.length - 1, i)); filling = true; ta.text = notes[at]; filling = false; ta.forceActiveFocus(); ta.cursorPosition = ta.text.length }
        function save() { saveT.stop(); nf.setText(JSON.stringify(notes.filter(function(x, i) { return x.trim() !== "" })) + "\n") }
        Timer { id: saveT; interval: 600; onTriggered: no.save() }
        Component.onDestruction: if (saveT.running) save()
        Flickable { id: nr; width: parent.width; height: 34; contentWidth: nrw.width; clip: true; boundsBehavior: Flickable.StopAtBounds
            Row { id: nrw; spacing: 6
                Chip { text: "+"; onHit: { no.notes = [""].concat(no.notes.filter(function(x) { return x.trim() !== "" })); no.open(0) } }
                Repeater { model: no.notes; Chip { required property var modelData; required property int index; text: (modelData.trim().split("\n")[0] || Tr.t("New note")).slice(0, 16); on: no.at === index; onHit: no.open(index) } } } }
        Rectangle { y: 44; width: parent.width; height: parent.height - 44 - 46; radius: Look.sq ? 0 : 22; color: pal.card
            Flickable { id: tf; anchors.fill: parent; anchors.margins: 16; clip: true; contentHeight: ta.implicitHeight; boundsBehavior: Flickable.StopAtBounds
                TextEdit { id: ta; focus: true; width: tf.width; height: Math.max(tf.height, implicitHeight); wrapMode: TextEdit.Wrap; color: pal.fg; font.family: Fonts.reading; font.pixelSize: 15; selectByMouse: true; selectionColor: pal.primary; selectedTextColor: pal.inkPrimary
                    onCursorRectangleChanged: if (cursorRectangle.y < tf.contentY) tf.contentY = cursorRectangle.y; else if (cursorRectangle.y + 20 > tf.contentY + tf.height) tf.contentY = cursorRectangle.y + 20 - tf.height
                    onTextChanged: { if (no.filling || no.notes[no.at] === text) return; const l = no.notes.slice(); l[no.at] = text; no.notes = l; saveT.restart() }
                    Text { visible: ta.text === ""; text: Tr.t("Write something. It is kept by itself."); color: pal.dim; font: ta.font } } } }
        Row { anchors.bottom: parent.bottom; spacing: 6
            Chip { text: Tr.t("Copy"); onHit: Quickshell.execDetached(["wl-copy", "--", ta.text]) }
            Chip { text: Tr.t("Delete"); onHit: { no.notes = no.notes.filter(function(x, i) { return i !== no.at }); no.save(); no.open(no.at) } } }
    } }

    // ================= timer and stopwatch =================
    Component { id: cTimer; FocusScope {
        id: ti
        implicitHeight: tc.implicitHeight
        property bool watch: TimerSvc.swRuns && !TimerSvc.runs
        Binding { target: TimerSvc; property: "fast"; value: ti.watch && ti.visible }
        Column { id: tc; width: parent.width; spacing: 14
            Row { spacing: 6; Chip { text: Tr.t("Timer"); on: !ti.watch; onHit: ti.watch = false } Chip { text: Tr.t("Stopwatch"); on: ti.watch; onHit: ti.watch = true } }
            Item { width: parent.width; height: 230
                readonly property real part: ti.watch ? (TimerSvc.sw / 60000) % 1 : TimerSvc.rest > 0 ? TimerSvc.rest / (TimerSvc.total * 1000) : 1
                id: dial
                Canvas { id: dc; anchors.centerIn: parent; width: 224; height: 224; property real p: dial.part; property color c1: pal.primary; property color c0: pal.card; onPChanged: requestPaint(); onC1Changed: requestPaint()
                    onPaint: { const c = getContext("2d"); c.reset(); c.lineCap = "round"; c.lineWidth = 14; c.strokeStyle = c0; c.beginPath(); c.arc(112, 112, 102, 0, 2 * Math.PI); c.stroke(); if (p > 0.002) { c.strokeStyle = c1; c.beginPath(); c.arc(112, 112, 102, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.min(0.9999, p)); c.stroke() } } }
                Column { anchors.centerIn: parent; spacing: 2
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: ti.watch ? TimerSvc.clock(TimerSvc.sw, false) + "." + TimerSvc.two(Math.floor(TimerSvc.sw / 10) % 100) : TimerSvc.clock(TimerSvc.rest > 0 ? TimerSvc.rest : TimerSvc.total * 1000, true); color: pal.fg; font.family: Fonts.numbers; font.pixelSize: ti.watch ? 34 : 44; font.weight: Font.Bold }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; visible: !ti.watch; text: TimerSvc.runs ? Tr.t("It runs on when this is closed") : TimerSvc.paused ? Tr.t("Paused") : Tr.t("The wheel changes it"); color: pal.dim; font.family: Fonts.main; font.pixelSize: 11 } }
                WheelHandler { enabled: !ti.watch && TimerSvc.rest <= 0; onWheel: function(e) { TimerSvc.total = Math.max(60, Math.min(86400, TimerSvc.total + (e.angleDelta.y > 0 ? 60 : -60))) } } }
            Flow { visible: !ti.watch && TimerSvc.rest <= 0; width: parent.width; spacing: 6; Repeater { model: [1, 3, 5, 10, 15, 20, 25, 30, 45, 60, 90]; Chip { required property var modelData; text: modelData + " min"; on: TimerSvc.total === modelData * 60; onHit: TimerSvc.total = modelData * 60 } } }
            Row { visible: !ti.watch; width: parent.width; spacing: 8
                Key { width: TimerSvc.rest > 0 ? (tc.width - 8) / 2 : tc.width; main: true; icon: TimerSvc.runs ? "pause" : "play_arrow"; onHit: TimerSvc.runs ? TimerSvc.pause() : TimerSvc.paused ? TimerSvc.go() : TimerSvc.start(TimerSvc.total) }
                Key { visible: TimerSvc.rest > 0; width: (tc.width - 8) / 2; icon: "stop"; onHit: TimerSvc.stop() } }
            Row { visible: ti.watch; width: parent.width; spacing: 8
                Key { width: (tc.width - 16) / 3; main: true; icon: TimerSvc.swRuns ? "pause" : "play_arrow"; onHit: TimerSvc.swGo() }
                Key { width: (tc.width - 16) / 3; icon: "flag"; onHit: if (TimerSvc.sw > 0) TimerSvc.lap() }
                Key { width: (tc.width - 16) / 3; icon: "restart_alt"; onHit: TimerSvc.swReset() } }
            Column { visible: ti.watch; width: parent.width; spacing: 5; Repeater { model: TimerSvc.laps.slice(0, 6); Item { required property var modelData; required property int index; width: tc.width; height: 20
                Text { text: Tr.t("Lap") + " " + (TimerSvc.laps.length - index); color: pal.dim; font.family: Fonts.main; font.pixelSize: 13 } Text { anchors.right: parent.right; text: TimerSvc.clock(modelData, false) + "." + TimerSvc.two(Math.floor(modelData / 10) % 100); color: pal.fg; font.family: Fonts.numbers; font.pixelSize: 13 } } } }
        }
    } }

    // ================= sketch =================
    Component { id: cDraw; FocusScope {
        id: sk
        implicitHeight: 520
        readonly property var cols: ["#f5f5f5", "#ff5a5a", "#ff9f43", "#ffd54f", "#66bb6a", "#4db6ac", "#5c9dff", "#a67cf0", "#f48fb1", "#16171a"]
        Rectangle { id: paper; width: parent.width; height: parent.height - 104; radius: Look.sq ? 0 : 22; color: pal.card; clip: true
            DrawPad { id: pad; anchors.fill: parent; ink: sk.cols[0]; size: 4; onStrokesChanged: tp.sketch = strokes; Component.onCompleted: put(tp.sketch) }
            Text { visible: !pad.canUndo && !pad.cur; anchors.centerIn: parent; text: Tr.t("Draw here. Shift: straight lines"); color: pal.dim; font.family: Fonts.main; font.pixelSize: 13 } }
        Row { id: r1; y: paper.height + 10; spacing: 4
            Repeater { model: [["pen", "stylus"], ["marker", "ink_highlighter"], ["line", "pen_size_3"], ["arrow", "arrow_outward"], ["rect", "rectangle"], ["circle", "circle"], ["erase", "ink_eraser"]]
                Rectangle { required property var modelData; readonly property bool on: pad.tool === modelData[0]; width: 38; height: 38; radius: Look.sq ? 0 : on ? 13 : 19; color: on ? pal.primary : pal.card; MIcon { anchors.centerIn: parent; size: 19; name: parent.modelData[1]; glyph: ""; color: parent.on ? pal.inkPrimary : pal.fg } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); pad.tool = parent.modelData[0] } } } }
            Repeater { model: [["undo", 0], ["delete", 1]]
                Rectangle { required property var modelData; width: 38; height: 38; radius: Look.sq ? 0 : 19; color: pal.card; opacity: pad.canUndo ? 1 : 0.4; MIcon { anchors.centerIn: parent; size: 19; name: parent.modelData[0]; glyph: ""; color: pal.fg } MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); if (parent.modelData[1]) pad.clear(); else pad.undo() } } } } }
        Row { y: r1.y + 48; spacing: 6
            Repeater { model: sk.cols; Rectangle { required property var modelData; readonly property bool on: Qt.colorEqual(pad.ink, modelData); width: 26; height: 26; radius: Look.sq ? 0 : on ? 9 : 13; color: modelData; border.width: on ? 3 : 1; border.color: on ? pal.primary : pal.line; MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { pad.ink = parent.modelData; Sfx.play("click") } } } }
            Repeater { model: [["content_copy", 1], ["save", 0]]
                MIcon { required property var modelData; size: 20; name: modelData[0]; glyph: ""; color: pal.fg; height: 26; MouseArea { anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor
                    onClicked: { Sfx.play("select"); const cp = parent.modelData[1], f = cp ? Quickshell.env("HOME") + "/.cache/rice/sketch.png" : ""
                        const d = cp ? f : "/tmp/rice-sketch-" + Date.now() + ".png"
                        paper.grabToImage(function(r) { if (r.saveToFile(d)) Quickshell.execDetached(cp ? ["bash", "-c", "wl-copy -t image/png < \"$1\"", "_", d] : ["bash", "-c", "p=\"$(xdg-user-dir PICTURES 2>/dev/null)\"; [ -n \"$p\" ] && [ \"$p\" != \"$HOME\" ] || p=\"$HOME/Pictures\"; mkdir -p \"$p/Drawings\"; f=\"$p/Drawings/sketch-$(date +%F-%H%M%S).png\"; mv \"$1\" \"$f\" && notify-send -a 'DarkShadowShell Reimagined' -i \"$f\" \"$2\" \"$f\"", "_", d, Tr.t("Drawing saved")]) }, Qt.size(paper.width * 2, paper.height * 2)) } } } } }
    } }

    // ================= system =================
    Component { id: cSys; FocusScope {
        id: sy
        implicitHeight: sc.implicitHeight
        StatsHold { on: true; gpu: true }
        readonly property var s: Stats.st
        Column { id: sc; width: parent.width; spacing: 12
            Row { spacing: 8; Repeater { model: [["CPU", sy.s.cpu, "%"], ["RAM", sy.s.ram, "%"], ["GPU", sy.s.gpu, "%"], ["CPU", sy.s.temp, "°"]]
                Rectangle { id: rg; required property var modelData; width: (sc.width - 24) / 4; height: 112; radius: Look.sq ? 0 : 22; color: pal.card
                    Canvas { x: (parent.width - 62) / 2; y: 12; width: 62; height: 62; property real p: Math.min(1, (rg.modelData[1] || 0) / 100); property color c1: pal.primary; Behavior on p { NumberAnimation { duration: 500 } } onPChanged: requestPaint()
                        onPaint: { const c = getContext("2d"); c.reset(); c.lineWidth = 6; c.lineCap = "round"; c.strokeStyle = pal.track; c.beginPath(); c.arc(31, 31, 27, 0, 7); c.stroke(); if (p > 0.005) { c.strokeStyle = c1; c.beginPath(); c.arc(31, 31, 27, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * p); c.stroke() } } }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; y: 34; text: Math.round(rg.modelData[1] || 0) + rg.modelData[2]; color: pal.fg; font.family: Fonts.numbers; font.pixelSize: 14; font.weight: Font.Bold }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; y: 84; text: rg.modelData[0]; color: pal.dim; font.family: Fonts.main; font.pixelSize: 11 } } } }
            Rectangle { width: parent.width; height: 130; radius: Look.sq ? 0 : 22; color: pal.card
                Text { x: 16; y: 10; text: Tr.t("Processor, the last minutes"); color: pal.dim; font.family: Fonts.main; font.pixelSize: 11 }
                Sparkline { x: 12; y: 32; width: parent.width - 24; height: 86; values: Stats.hist.cpu; color: pal.primary } }
            Column { width: parent.width; spacing: 7; Repeater { model: [[Tr.t("Memory"), (sy.s.ramu || 0).toFixed(1) + " / " + (sy.s.ramt || 0).toFixed(1) + " GB"], [Tr.t("Disk"), Math.round(sy.s.disku || 0) + " / " + Math.round(sy.s.diskt || 0) + " GB"], [Tr.t("Speed"), sy.s.freq ? Number(sy.s.freq).toFixed(2) + " GHz" : ""], [Tr.t("Download"), sy.net(sy.s.rx)], [Tr.t("Upload"), sy.net(sy.s.tx)]].filter(function(x) { return x[1] !== "" })
                Item { required property var modelData; width: sc.width; height: 20; Text { x: 4; text: modelData[0]; color: pal.dim; font.family: Fonts.main; font.pixelSize: 13 } Text { anchors.right: parent.right; anchors.rightMargin: 4; text: modelData[1]; color: pal.fg; font.family: Fonts.numbers; font.pixelSize: 13 } } } }
            Key { width: parent.width; height: 44; px: 14; text: Tr.t("Task manager"); onHit: { tp.hide(); Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-dashboard", "monitor"]) } }
        }
        function net(b) { b = b || 0; return b > 1e6 ? (b / 1e6).toFixed(1) + " MB/s" : Math.round(b / 1000) + " kB/s" }
    } }

    // ================= auto clicker =================
    Component { id: cClick; FocusScope {
        id: ck
        implicitHeight: kc.implicitHeight
        property var c: ({ every: 500, button: "left", double: false, count: 0, jitter: 0, wait: 2, where: "pointer", x: -1, y: -1 })
        readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rice-clicker"
        Process { id: kg; command: [ck.bin, "state"]; running: true; stdout: StdioCollector { onStreamFinished: { try { ck.c = JSON.parse(text) } catch (e) { } } } }
        Connections { target: ClickSvc; function onSpotChanged() { if (ClickSvc.spot === 0) kg.running = true } }
        function put(k, v) { const n = Object.assign({}, c); n[k] = v; c = n; Quickshell.execDetached([bin, "set", k, v === true ? "on" : v === false ? "off" : String(v)]) }
        component Head: Text { color: pal.dim; font.family: Fonts.main; font.pixelSize: 12 }
        Column { id: kc; width: parent.width; spacing: 9
            Head { text: Tr.t("One click every") }
            Flow { width: parent.width; spacing: 6; Repeater { model: [50, 100, 250, 500, 1000, 5000, 30000]; Chip { required property var modelData; text: modelData < 1000 ? modelData + " ms" : modelData / 1000 + " s"; on: ck.c.every === modelData; onHit: { ck.put("every", modelData); ev.text = String(modelData) } } } }
            Line { id: ev; width: parent.width; hint: Tr.t("Milliseconds, 20 or more"); text: String(ck.c.every); input.validator: IntValidator { bottom: 1; top: 600000 } onEnter: ck.put("every", Math.max(20, parseInt(text) || 500)); input.onEditingFinished: if (parseInt(ev.text) !== ck.c.every) ck.put("every", Math.max(20, parseInt(ev.text) || 500)) }
            Head { text: Tr.t("Button") }
            Row { spacing: 6; Repeater { model: [["left", "Left button"], ["right", "Right button"], ["middle", "Middle button"]]; Chip { required property var modelData; text: Tr.t(modelData[1]); on: ck.c.button === modelData[0]; onHit: ck.put("button", modelData[0]) } } Chip { text: Tr.t("Double click"); on: ck.c.double; onHit: ck.put("double", !ck.c.double) } }
            Head { text: Tr.t("How many") }
            Flow { width: parent.width; spacing: 6; Repeater { model: [0, 10, 50, 100, 1000]; Chip { required property var modelData; text: modelData === 0 ? Tr.t("Until I stop it") : String(modelData); on: ck.c.count === modelData; onHit: ck.put("count", modelData) } } }
            Head { text: Tr.t("Where") }
            Flow { width: parent.width; spacing: 6; Chip { text: Tr.t("Where the pointer is"); on: ck.c.where === "pointer"; onHit: ck.put("where", "pointer") }
                Chip { text: ClickSvc.spot > 0 ? Tr.t("Point at it ...") + " " + ClickSvc.spotLeft : ck.c.x >= 0 ? Tr.t("One place") + " " + ck.c.x + ", " + ck.c.y : Tr.t("Pick a place"); on: ck.c.where === "spot"; onHit: Quickshell.execDetached([ck.bin, "spot"]) } }
            Head { text: Tr.t("Not quite evenly") }
            Flow { width: parent.width; spacing: 6; Repeater { model: [0, 10, 25, 50]; Chip { required property var modelData; text: modelData === 0 ? Tr.t("Even") : "± " + modelData + "%"; on: ck.c.jitter === modelData; onHit: ck.put("jitter", modelData) } } }
            Item { width: 1; height: 2 }
            Key { width: parent.width; main: !ClickSvc.on; soft: ClickSvc.on; px: 16; text: ClickSvc.on ? Tr.t("Stop") + " · " + ClickSvc.n : Tr.t("Start in 2 seconds"); onHit: Quickshell.execDetached([ck.bin, "toggle"]) }
            Text { width: parent.width; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; text: Tr.t("Super + Shift + K starts and stops it anywhere. Online games often ban accounts for it."); color: pal.dim; font.family: Fonts.main; font.pixelSize: 11 }
        }
    } }
}
