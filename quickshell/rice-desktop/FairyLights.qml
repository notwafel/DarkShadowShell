import QtQuick

// A string of lights made from the wire and two alternating bulb images (xmas/*.svg).
// Clip each swag to the visible spans so the wire and bulbs cannot draw behind a panel.
// `up`: the string lies on an edge below it (a bar at the bottom).
Item {
    id: ga
    property bool up: false
    property var cuts: []                    // sorted [left, right] pairs in bar coordinates
    property real cutX: x
    property string bulbs: Fest.bulbs
    property bool still: Fest.lights !== "twinkle" || Fest.calm
    property real step: 120                    // about as wide as one swag
    readonly property int n: Math.max(1, Math.round(width / step))
    readonly property real one: width / n
    height: 34
    transform: Scale { origin.y: ga.height / 2; yScale: ga.up ? -1 : 1 }
    onVisibleChanged: count()
    property bool counted: false
    function count() { if (visible === counted) return; counted = visible; Fest.seen += visible ? 1 : -1 }
    Component.onCompleted: count()
    Component.onDestruction: if (counted) Fest.seen--
    property real lightA: ga.still || Fest.lit === 0 ? 1 : 0.12
    property real lightB: ga.still || Fest.lit === 1 ? 1 : 0.12
    Behavior on lightA { NumberAnimation { duration: 460; easing.type: Easing.InOutSine } }
    Behavior on lightB { NumberAnimation { duration: 460; easing.type: Easing.InOutSine } }
    function visibleSpans(left, width) {
        const right = left + width
        const spans = []
        let start = left
        for (const cut of cuts) {
            if (cut[1] <= start) continue
            if (cut[0] >= right) break
            if (cut[0] > start) spans.push([start - left, cut[0] - start])
            start = Math.max(start, cut[1])
            if (start >= right) return spans
        }
        if (start < right) spans.push([start - left, right - start])
        return spans
    }
    component Art: Image {
        property string part: ""
        anchors.fill: parent
        source: Fest.art("lights-" + ga.bulbs + part + ".svg")
        sourceSize: Qt.size(240, 68)
        smooth: true
        mipmap: true
    }
    Repeater {
        model: ga.n
        delegate: Item {
            id: tile
            required property int index
            x: Math.round(index * ga.one)
            width: Math.round((index + 1) * ga.one) - x; height: ga.height
            readonly property var spans: ga.visibleSpans(ga.cutX + x, width)
            Repeater {
                model: tile.spans.length
                delegate: Item {
                    id: span
                    required property int index
                    x: tile.spans[index]?.[0] ?? 0
                    width: tile.spans[index]?.[1] ?? 0
                    height: tile.height
                    clip: width < tile.width
                    Item {
                        x: -span.x; width: tile.width; height: tile.height
                        Art {}
                        Art { part: "-a"; opacity: ga.lightA }
                        Art { part: "-b"; opacity: ga.lightB }
                    }
                }
            }
        }
    }
}
