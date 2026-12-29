import Quickshell
import Quickshell.Wayland
import QtQuick
import "pour.js" as P

// A card that pours out of the middle of the bar or the active island. Over a fullscreen game it opens from the screen edge. The window is as big as the card, so a
// frame of its way in costs the card and not the whole screen. What it shows goes inside; `t` runs evenly from 0 to 1.
PanelWindow {
    id: pw
    property var bar: null
    property var pal: null
    property bool open: false
    property real cardW: 880
    property real cardH: 400
    property real room: cardH                   // the most it can grow to while it is open (the window keeps one size)
    property color fill: pal ? pal.surface : "#141414"
    default property alias inside: hold.data
    readonly property alias card: shape
    property real t: 0
    property bool hug: false
    property bool up: false
    property var host: null
    readonly property color hostFill: hug && bar ? bar.fillOf(host) : fill
    property bool pre: false                    // the clear sheet behind it (Catch.qml) comes first, so it lies below
    function show() {
        if (pre) return
        host = bar ? bar.gameHost : null
        hug = !!host && !(ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.fullscreen)
        if (hug) bar.closeCards()
        up = hug ? bar.atBottom : false
        pre = true
        Qt.callLater(function() { if (pw.pre) { pw.open = true; goT.restart() } })
    }
    function hide() { pre = false; if (!open) return; open = false; goT.stop(); if (hug && seamLead === 0) t = P.turn(t, false, give); run(0, Look.ms(280)) }
    NumberAnimation { id: tA; target: pw; property: "t"; easing.type: Easing.Linear }
    Timer { id: goT; interval: 30; onTriggered: pw.run(1, Look.ms(480)) }
    function run(v, ms) { tA.stop(); tA.from = t; tA.to = v; tA.duration = Math.max(1, ms * Math.abs(v - t)); tA.start(); Look.hush(ms + 80) }
    // out of the bar (pour.js); without the Flow bar the whole card comes down and grows the last bit
    readonly property real give: Math.min(1.1, 0.6 * Look.give)
    readonly property real seamLead: hug ? bar.seamLead : 0
    readonly property real motionT: P.clamp((t - seamLead) / (1 - seamLead))
    readonly property real startW: hug ? Math.min(0.98, host.hw / cardW) : 1
    readonly property real kh: hug ? P.high(motionT, seamLead > 0 || open, give) : 1
    readonly property real kw: hug ? P.wide(motionT, seamLead > 0 || open, give, startW) : 1
    readonly property real fit: P.fit(kw, kh, Look.broad)
    readonly property real soft: hug ? 1 : open ? P.back(t, 0.5) : 1 - Math.pow(1 - t, 2)

    // where it lies on the screen
    readonly property rect spot: {
        const w = screen ? screen.width : 1920, h = screen ? screen.height : 1080
        const center = hug && host ? host.hx + host.hw / 2 + bar.gap : w / 2
        return Qt.rect(Math.max(0, Math.min(w - cardW, center - cardW / 2)), up ? h - edge - off - cardH : edge + off, cardW, cardH)
    }
    screen: Mon.screen
    visible: open || (t > 0.005 && !closeT.done)
    Timer { id: closeT; property bool done: false; interval: 900; running: !pw.open; onRunningChanged: if (running) done = false; onTriggered: done = true }
    // V9.1.3: (the timer is still "done" from the last time: the window went away and came back at the start of every close)
    Connections { target: pw; function onOpenChanged() { if (pw.open) closeT.done = false } }
    color: "transparent"
    anchors { left: true; top: !pw.up; bottom: pw.up }
    readonly property int off: hug ? 0 : 12
    readonly property real edge: hug && bar.shownBar ? bar.pourEdge : 0
    margins { left: pw.spot.x - 26; top: pw.edge; bottom: pw.edge }
    implicitWidth: cardW + 52
    implicitHeight: Math.max(room, cardH) + off + 34
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    MouseArea { anchors.fill: parent; onClicked: pw.hide() }
    Item { focus: pw.open; Keys.onEscapePressed: pw.hide() }

    Item {
        id: shape
        width: Math.max(20, pw.cardW * pw.kw)
        height: Math.max(0, pw.cardH * pw.kh)
        x: (pw.width - width) / 2
        y: pw.up ? pw.height - height - pw.off : pw.off - (1 - pw.soft) * 26
        scale: 0.94 + 0.06 * pw.soft; transformOrigin: pw.up ? Item.Bottom : Item.Top
        opacity: pw.hug ? 1 : Math.min(1, pw.t * 3)
        readonly property var skin: [bg, earL, earR]        // (NiriBlur.qml)
        Rectangle {
            id: bg
            anchors.fill: parent
            readonly property real r: Look.sq ? 0 : Math.min(height / 2, width / 2, 32)
            topLeftRadius: pw.hug && !pw.up ? 0 : r; topRightRadius: topLeftRadius
            bottomLeftRadius: pw.hug && pw.up ? 0 : r; bottomRightRadius: bottomLeftRadius
            color: pw.hostFill
            border.width: pw.hug ? 0 : 1; border.color: pw.pal ? pw.pal.line : Qt.rgba(1, 1, 1, 0.06)
            Frame { }
        }
        readonly property real er: pw.hug && !bar.notch && !Look.sq ? Math.min(22, height * 0.5) : 0
        Ear { id: earL; r: shape.er; fill: pw.hug ? pw.hostFill : "transparent"; turn: pw.up ? 2 : 1; x: -r; y: pw.up ? shape.height - r : 0 }
        Ear { id: earR; r: shape.er; fill: pw.hug ? pw.hostFill : "transparent"; turn: pw.up ? 3 : 0; x: shape.width; y: pw.up ? shape.height - r : 0 }
        Pourer {
            bar: pw.bar; host: pw.host; on: pw.hug && pw.visible; sx: pw.spot.x - 26 + shape.x
            w: shape.width; h: shape.height
            progress: P.clamp(pw.t / (pw.seamLead || 0.6))
            squareHost: pw.seamLead > 0
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        Item {
            anchors.fill: parent; clip: true
            Item {
                id: hold
                x: (shape.width - width) / 2; y: pw.up ? shape.height - height : 0
                width: pw.cardW; height: pw.cardH
                opacity: pw.hug ? P.seen(pw.kw, pw.kh, pw.open, Look.broad) : 1; scale: pw.fit
                transformOrigin: pw.up ? Item.Bottom : Item.Top
            }
        }
    }
}
