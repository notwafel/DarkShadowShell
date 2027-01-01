import QtQuick

// A string of lights made from the wire and two alternating bulb images (xmas/*.svg).
// Only tiles crossed by a panel need to composite those images against its outline.
// `up`: the string lies on an edge below it (a bar at the bottom).
Item {
    id: ga
    property bool up: false
    property var cuts: []
    property point cutOrigin: Qt.point(x, y)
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
            readonly property var covers: ga.cuts.filter(c => c.rect.x < ga.cutOrigin.x + x + width
                && c.rect.x + c.rect.width > ga.cutOrigin.x + x)
            Art { id: wire; visible: !mask.active }
            Art { id: bulbsA; part: "-a"; visible: !mask.active; opacity: ga.lightA }
            Art { id: bulbsB; part: "-b"; visible: !mask.active; opacity: ga.lightB }
            Loader {
                id: mask
                anchors.fill: parent
                active: tile.visible && tile.covers.length > 0
                sourceComponent: Canvas {
                    readonly property var covers: tile.covers
                    readonly property real originX: ga.cutOrigin.x + tile.x
                    readonly property real originY: ga.cutOrigin.y
                    readonly property bool up: ga.up
                    readonly property real lightA: ga.lightA
                    readonly property real lightB: ga.lightB
                    readonly property var sources: [wire.source, bulbsA.source, bulbsB.source]
                    function loadArt() {
                        if (!available) return
                        for (const source of sources) loadImage(source, wire.sourceSize)
                        requestPaint()
                    }
                    onSourcesChanged: loadArt()
                    onImageLoaded: requestPaint()
                    onCoversChanged: requestPaint()
                    onOriginXChanged: requestPaint()
                    onOriginYChanged: requestPaint()
                    onUpChanged: requestPaint()
                    onLightAChanged: requestPaint()
                    onLightBChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onAvailableChanged: loadArt()
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        ctx.clearRect(0, 0, width, height)
                        ctx.globalCompositeOperation = "source-over"
                        ctx.drawImage(isImageLoaded(sources[0]) ? sources[0] : wire, 0, 0, width, height)
                        ctx.globalAlpha = lightA
                        ctx.drawImage(isImageLoaded(sources[1]) ? sources[1] : bulbsA, 0, 0, width, height)
                        ctx.globalAlpha = lightB
                        ctx.drawImage(isImageLoaded(sources[2]) ? sources[2] : bulbsB, 0, 0, width, height)
                        ctx.globalAlpha = 1
                        ctx.globalCompositeOperation = "destination-out"
                        if (up) { ctx.translate(0, height); ctx.scale(1, -1) }
                        ctx.translate(-originX, -originY)
                        for (const cut of covers) {
                            ctx.save()
                            ctx.beginPath()
                            ctx.rect(cut.rect.x, cut.rect.y, cut.rect.width, cut.rect.height)
                            ctx.clip()
                            ctx.translate(cut.x, cut.y)
                            ctx.path = cut.path
                            ctx.fill()
                            ctx.lineWidth = 0.6
                            ctx.stroke()
                            ctx.restore()
                        }
                    }
                }
            }
        }
    }
}
