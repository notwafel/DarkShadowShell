import QtQuick

// V8.10: one page of a card of the bar (BarPop.qml): the open one is in place, the others wait beside it and slide in. V8.40: the
// two slide past each other, whole; nothing goes out and comes back any more.
Item {
    id: pg
    property var bp: null
    property int nth: 0
    readonly property bool on: !!bp && bp.tab === nth
    width: parent ? parent.width : 0
    property bool seen: on                       // on, or still on its way out
    visible: on || seen
    property real off: 0
    Component.onCompleted: off = on ? 0 : side()
    function side() { return bp && bp.tab > nth ? -1 : 1 }
    // where it comes from: the side it was left on
    onOnChanged: { a.stop(); if (on) { seen = true; a.to = 0 } else a.to = side(); a.start() }
    Connections { target: pg.bp; ignoreUnknownSignals: true; function onTabChanged() { if (!pg.on && !pg.seen) pg.off = pg.side() } }
    transform: Translate { x: pg.off * (pg.width + 26) }
    NumberAnimation { id: a; target: pg; property: "off"; duration: Look.ms(400); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph; onFinished: if (!pg.on) pg.seen = false }
}
