import QtQuick
import qs
import "../pour.js" as P

Item {
    id: card
    required property var isl
    readonly property alias joint: jt
    readonly property alias hovering: hovC.hovered
    signal retired()
    // V9.1.7: it pours out of the part of the bar the island stands in, like every card of the bar (pour.js)
    property real t: 0
    readonly property bool out: isl.big
    readonly property real joinSpan: isl.bar ? isl.bar.joinSpan : 0
    function reveal() {
        if (joinSpan === 0 && t > 0) t = P.turn(t, out, give)
        tA.stop()
        tA.to = out ? 1 : 0
        tA.duration = Math.max(1, out ? Look.ms(480) * (1 - t) : Look.ms(isl.bar && isl.bar.popNext !== null ? 145 : 280) * t)
        tA.start()
    }
    onOutChanged: if (ready) reveal()
    property bool ready: false
    Component.onCompleted: {
        ready = true
        if (out) reveal()
    }
    NumberAnimation {
        id: tA
        target: card; property: "t"; easing.type: Easing.Linear
        onFinished: if (!card.out) card.retired()
    }
    visible: t > 0.01
    readonly property real give: Math.min(1.3, 0.8 * Look.give)
    property real cwA: isl.cw
    property real chA: isl.ch
    Behavior on cwA { enabled: card.t > 0.5; NumberAnimation { duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    Behavior on chA { enabled: card.t > 0.5; NumberAnimation { duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    // The card grows from the island's edge with the same motion as the other bar cards.
    readonly property real kh: joinSpan > 0 ? P.islandHeight(t) : P.high(t, out, give)
    readonly property real startW: joinSpan > 0 && jt.host ? jt.host.hw : Math.max(isl.width, cwA * (0.38 + 0.62 * Look.broad))
    readonly property real part: Math.min(0.97, startW / Math.max(1, cwA))
    readonly property real kw: joinSpan > 0 ? P.islandWidth(t, part) : P.wide(t, out, give, part)
    readonly property real fit: P.fit(kw, kh, Look.broad)
    width: Math.min(isl.areaW, Math.max(20, cwA * kw - 2 * P.joinInset(jt.host, t, joinSpan)))
    height: Math.max(0, chA * kh)
    // the middle of the part of the bar the island sits in, and always on the screen
    readonly property real mid: isl.partMid < 0 ? isl.width / 2 : isl.partMid - isl.x
    function leftFor(w) { return Math.max(-isl.x, Math.min(isl.areaW - isl.x - w, mid - w / 2)) }
    x: leftFor(width)
    y: isl.down ? isl.bh : -height
    // (Joint of the original V9.1.7: the host opens as wide as the card, grows; no from/throat here)
    Joint { id: jt; anchors.fill: parent; fill: isl.fill; down: isl.down; at: isl.x + card.x
        grows: isl.bar ? isl.bar.cardGrows : false
        host: isl.bar ? isl.bar.pourHostFor(isl) : null
        roundedJoin: card.joinSpan > 0
        progress: P.clamp(card.t / (card.joinSpan || 0.6))
        wallL: 0; wallR: 0 }
    HoverHandler { id: hovC }
    Item {
        anchors.fill: parent; clip: true
        Item {
            id: hold
            x: card.joinSpan > 0 ? card.leftFor(width) - card.x : (card.width - width) / 2
            y: isl.down ? 0 : card.height - height
            width: card.cwA; height: card.chA
            opacity: card.joinSpan > 0 ? 1 : P.seen(card.kw, card.kh, card.out, Look.broad)
            scale: card.joinSpan > 0 ? 1 : card.fit
            transformOrigin: isl.down ? Item.Top : Item.Bottom

            Loader {
                active: card.isl.cardMode !== ""
                asynchronous: card.joinSpan > 0
                x: Math.round((hold.width - width) / 2)
                y: card.isl.down ? 0 : hold.height - height
                sourceComponent: card.isl.cardMode === "notif" ? notification : media
            }
        }
    }
    Component { id: notification; IslandNotification { isl: card.isl } }
    Component { id: media; IslandPlayer { isl: card.isl } }
}
