import QtQuick

// Fresh snow on the top edge of a card (Fest.qml): put it into the card's parent or the card, `r` is how round the card's corners are.
// It lies on the edge at y = 0 of its parent: a few pixels above it, and it hangs over in soft drops.
Item {
    id: sc
    property real r: 0
    property real size: 1                      // 0.7: for small things
    property real ridge: 0
    readonly property real inset: Math.min(r, width / 4)
    readonly property real endW: 30 * size
    readonly property real mid: Math.max(0, width - 2 * inset - 2 * endW)
    readonly property int n: Math.max(1, Math.round(mid / (96 * size)))
    y: ridge - 9 * size
    height: 22 * size
    visible: width - 2 * inset > 2.4 * endW
    component Pic: Image { height: sc.height; sourceSize.height: 44; smooth: true; mipmap: true }
    Pic { x: sc.inset; width: sc.endW + 0.5; source: Fest.art("snow-left.svg") }
    Repeater { model: sc.visible ? sc.n : 0
        delegate: Pic { required property int index; x: sc.inset + sc.endW + index * sc.mid / sc.n; width: sc.mid / sc.n + 0.5; source: Fest.art("snow-mid.svg") } }
    Pic { x: sc.inset + sc.endW + sc.mid; width: sc.endW; source: Fest.art("snow-right.svg") }
}
