import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// A string of lights made from the wire and two alternating bulb images (xmas/*.svg).
// Each affected swag masks the wire and bulbs with the same outline as the panel.
// `up`: the string lies on an edge below it (a bar at the bottom).
Item {
    id: ga
    property bool up: false
    property var cuts: []
    property point cutOrigin: Qt.point(x, y)
    property string bulbs: Fest.bulbs
    property bool still: Fest.lights !== "twinkle" || Fest.calm
    property real step: 120                    // about as wide as one swag
    readonly property int swags: Math.max(1, Math.round(width / step))
    height: 34
    clip: true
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
        fillMode: Image.Stretch
        smooth: true
        mipmap: true
    }
    Repeater {
        model: ga.swags
        delegate: Item {
            id: tile
            required property int index
            x: Math.round(index * ga.width / ga.swags)
            width: Math.round((index + 1) * ga.width / ga.swags) - x; height: ga.height
            readonly property bool software: GraphicsInfo.api === GraphicsInfo.Software
            readonly property real barX: ga.cutOrigin.x + x
            readonly property real barY: ga.cutOrigin.y
            readonly property var covers: ga.cuts.filter(c => c.bounds.x < barX + width
                && c.bounds.x + c.bounds.width > barX && c.bounds.y < barY + height
                && c.bounds.y + c.bounds.height > barY)
            Item {
                anchors.fill: parent
                visible: !softwareMask.active
                layer.enabled: shapeMask.item !== null
                layer.effect: MultiEffect {
                    autoPaddingEnabled: false
                    maskEnabled: true
                    maskInverted: true
                    maskSource: shapeMask.item
                }
                Art { id: wire }
                Art { id: bulbsA; part: "-a"; opacity: ga.lightA }
                Art { id: bulbsB; part: "-b"; opacity: ga.lightB }
            }
            Loader {
                id: shapeMask
                anchors.fill: parent
                active: !tile.software && tile.covers.length > 0
                sourceComponent: Item {
                    visible: false
                    layer.enabled: true
                    Repeater {
                        model: tile.covers.length
                        Shape {
                            id: silhouette
                            required property int index
                            readonly property var cut: tile.covers[index]
                            x: cut ? cut.x - tile.barX : 0
                            y: cut ? (ga.up ? tile.height + tile.barY - cut.y : cut.y - tile.barY) : 0
                            transform: Scale { yScale: ga.up ? -1 : 1 }
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                fillColor: "white"
                                strokeWidth: -1
                                fillRule: ShapePath.WindingFill
                                PathSvg { path: silhouette.cut ? silhouette.cut.path : "" }
                            }
                        }
                    }
                }
            }
            Loader {
                id: softwareMask
                anchors.fill: parent
                active: tile.software && tile.covers.length > 0
                sourceComponent: Canvas {
                    readonly property var covers: tile.covers
                    readonly property real originX: tile.barX
                    readonly property real originY: tile.barY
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
                    onAvailableChanged: loadArt()
                    onImageLoaded: requestPaint()
                    onCoversChanged: requestPaint()
                    onOriginXChanged: requestPaint()
                    onOriginYChanged: requestPaint()
                    onUpChanged: requestPaint()
                    onLightAChanged: requestPaint()
                    onLightBChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        ctx.clearRect(0, 0, width, height)
                        const opacity = [1, lightA, lightB]
                        for (let i = 0; i < sources.length; i++) {
                            if (!isImageLoaded(sources[i])) continue
                            ctx.globalAlpha = opacity[i]
                            ctx.drawImage(sources[i], 0, 0, width, height)
                        }
                        ctx.globalAlpha = 1
                        ctx.globalCompositeOperation = "destination-out"
                        ctx.fillRule = Qt.WindingFill
                        if (up) { ctx.translate(0, height); ctx.scale(1, -1) }
                        ctx.translate(-originX, -originY)
                        for (const cut of covers) {
                            ctx.save()
                            ctx.translate(cut.x, cut.y)
                            ctx.path = cut.path
                            ctx.fill()
                            ctx.restore()
                        }
                    }
                }
            }
        }
    }
}
