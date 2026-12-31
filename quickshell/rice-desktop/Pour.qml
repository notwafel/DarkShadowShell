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
    property real drawnHeight: cardH
    Behavior on drawnHeight { enabled: pw.visible && pw.t >= 0.99; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    property real room: cardH                   // the most it can grow to while it is open (the window keeps one size)
    property color fill: pal ? pal.surface : "#141414"
    default property alias inside: hold.data
    readonly property alias card: shape
    property real t: 0
    property bool hug: false
    readonly property bool joined: hug && bar.unifiedCards
    readonly property bool showing: open || (t > 0.005 && !closeT.done)
    property bool up: false
    property var host: null
    readonly property color hostFill: hug && bar ? bar.fillOf(host) : fill
    property bool pre: false                    // the clear sheet behind it (Catch.qml) comes first, so it lies below
    readonly property bool queued: !!bar && !!bar.popNext && bar.popNext.target === pw
    function show() {
        if (pre || queued) return
        if (!showing) {
            host = bar ? bar.gameHost : null
            hug = !!host && !(ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.fullscreen)
            up = hug && bar.atBottom
            edge = hug ? bar.pourEdge : 0
            hostCenter = hug ? host.hx + host.hw / 2 + bar.gap : screenW / 2
        }
        if (hug) bar.switchCard(pw, "game", pw.reveal)
        else reveal()
    }
    function reveal() {
        if (joined) bar.reservedGameRoom = Math.max(bar.reservedGameRoom, room, cardH)
        pre = true
        Qt.callLater(function() {
            if (!pw.pre) return
            pw.open = true
            goT.restart()
        })
    }
    function hide() {
        if (queued) bar.popNext = null
        pre = false
        if (!open) return
        open = false
        goT.stop()
        run(0, Look.ms(joined ? 280 : 240))
    }
    SampledMotion { id: tA; target: pw; property: "t"; easing.type: Easing.Linear }
    Timer { id: goT; interval: 16; onTriggered: pw.run(1, Look.ms(pw.joined ? 480 : 360)) }
    function run(v, ms) {
        tA.stop(); tA.from = t; tA.to = v
        tA.duration = Math.max(1, ms * Math.abs(v - t))
        tA.start()
    }
    readonly property real give: Math.min(0.35, 0.3 * Look.give)
    readonly property real joinSpan: hug ? bar.joinSpan : 0
    readonly property real startW: hug ? Math.min(0.98, host.hw / cardW) : 1
    readonly property real kh: joined ? P.islandHeight(t) : hug ? Math.min(1, P.high(P.joinHeight(t, joinSpan), true, give)) : 1
    readonly property real kw: joined ? P.islandWidth(t, startW) : hug ? Math.min(1, P.wide(P.joinWidth(t, joinSpan), true, give, startW)) : 1
    readonly property real fit: P.fit(kw, kh, Look.broad)
    readonly property real soft: P.smooth(t)

    readonly property int padX: 26
    readonly property int screenW: screen ? screen.width : 1920
    property real hostCenter: 0
    property real edge: 0
    readonly property real leftEdge: Math.round(Math.max(0, Math.min(screenW - implicitWidth, hostCenter - implicitWidth / 2)))
    readonly property rect spot: Qt.rect(leftEdge, up && screen ? screen.height - edge - implicitHeight : edge,
        implicitWidth, implicitHeight)
    screen: bar ? bar.screen : Mon.screen
    visible: !joined && showing
    Timer {
        id: closeT
        property bool done: false
        interval: 900
        running: !pw.open
        onRunningChanged: if (running) done = false
        onTriggered: done = true
    }
    Connections { target: pw; function onOpenChanged() { if (pw.open) closeT.done = false } }
    color: "transparent"
    anchors { left: true; top: !pw.up; bottom: pw.up }
    readonly property int off: hug ? 0 : 12
    margins { left: pw.leftEdge; top: pw.edge; bottom: pw.edge }
    implicitWidth: cardW + 2 * padX
    implicitHeight: Math.max(room, cardH) + off + 34
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    MouseArea { anchors.fill: parent; onClicked: pw.hide() }
    Item { focus: pw.open; Keys.onEscapePressed: pw.hide() }

    Item {
        id: shape
        parent: pw.joined ? pw.bar.cardRoot : pw.contentItem
        visible: pw.showing && pw.t > 0.005
        z: pw.joined ? 39 : 0
        width: Math.max(1, pw.cardW * pw.kw - 2 * P.joinInset(pw.host, pw.t, pw.joinSpan))
        height: Math.max(0, pw.drawnHeight * pw.kh)
        readonly property real spread: pw.hug ? P.clamp((pw.kw - pw.startW) / (1 - pw.startW)) : 1
        readonly property real middle: pw.hostCenter - pw.leftEdge
        function leftOf(w) {
            if (pw.joined) return Math.max(0, Math.min(parent.width - w, pw.hostCenter - pw.bar.gap - w / 2))
            return Math.max(0, Math.min(pw.width - w, middle + (pw.width / 2 - middle) * spread - w / 2))
        }
        x: leftOf(width)
        y: pw.joined ? (pw.up ? -height : pw.bar.barH)
            : pw.up ? pw.height - height - pw.off : pw.hug ? 0 : pw.off - (1 - pw.soft) * 18
        readonly property real screenX: pw.joined ? pw.bar.gap + x : pw.leftEdge + x
        scale: pw.hug ? 1 : 0.96 + 0.04 * pw.soft
        transformOrigin: pw.up ? Item.Bottom : Item.Top
        opacity: pw.hug ? 1 : Math.min(1, pw.t * 4)
        readonly property var skin: pw.hug ? joint.skin : [bg]
        Rectangle {
            id: bg
            anchors.fill: parent
            visible: !pw.hug
            radius: Look.sq ? 0 : Math.min(height / 2, width / 2, 32)
            color: pw.fill
            border.width: 1
            border.color: pw.pal ? pw.pal.line : Qt.rgba(1, 1, 1, 0.06)
            Frame { }
        }
        Joint {
            id: joint
            anchors.fill: parent
            visible: pw.hug
            fill: pw.hostFill
            host: pw.hug ? pw.host : null
            at: shape.screenX - (pw.bar ? pw.bar.gap : 0)
            paintRoot: pw.joined ? pw.bar.islandGlass : null
            hostHeight: pw.joined ? pw.bar.barH : 0
            down: !pw.up
            grows: pw.hug && pw.bar.notch
            roundedJoin: pw.joinSpan > 0
            revealRounding: pw.joined ? 1 - P.smooth(pw.t) : 0
            progress: P.clamp(pw.t / (pw.joinSpan || 0.6))
        }
        Pourer {
            bar: pw.bar
            host: joint.host
            on: pw.hug && pw.showing
            sx: shape.screenX
            w: shape.width; h: shape.height
            progress: joint.progress
            joint: joint
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        CardReveal {
            glass: joint
            settledSize: Qt.size(pw.cardW, pw.cardH)
            rounding: pw.joined && pw.t < 0.999 && !Look.sq
            Item {
                id: hold
                x: pw.joined ? shape.leftOf(width) - shape.x : (shape.width - width) / 2; y: pw.up ? shape.height - height : 0
                width: pw.cardW; height: pw.cardH
                opacity: pw.hug && !pw.joined ? P.seen(pw.kw, pw.kh, true, Look.broad) : 1; scale: pw.joined ? 1 : pw.fit
                transformOrigin: pw.up ? Item.Bottom : Item.Top
            }
        }
    }
}
