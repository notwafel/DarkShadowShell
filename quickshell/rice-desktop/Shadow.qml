import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// A soft shadow under one of the shell's own parts (Settings > Desktop > Windows > Shell shadows): a few
// rounded layers that fade out, cheap to draw. Put it before the thing it belongs to, with the same geometry.
Item {
    id: sh
    property real radius: 20
    property bool on: Look.shadows
    property real size: Look.shadowSize
    property real strength: Look.shadowStrength
    property real offsetY: Math.round(size * 0.25)
    // with blur on, Hyprland blurs every pixel of the layer that is more opaque than the rule's ignore_alpha (0.1 to 0.3);
    // a strong shadow crossed it and left a lighter square of blur past the rounded corners. It is kept below that.
    readonly property real amp: Look.blur ? Math.min(strength * 0.16, 0.026) : strength * 0.16
    // (keep: it lies on the wallpaper, where nothing is blurred by the window manager)
    property bool keep: false
    property bool outline: false
    property var cutouts: []
    property Item glass: null
    // A shadow drawn through the translucent host is darker than the adjacent card.
    // Once they join, subtract both shapes rather than cutting only the card below it.
    readonly property bool ring: outline || glass !== null
    readonly property var maskedCuts: {
        if (!glass || cutouts.length === 0) return cutouts
        return [{ x: 0, y: 0, w: glass.width, h: glass.height,
            tl: glass.topLeftRadius, tr: glass.topRightRadius,
            bl: glass.bottomLeftRadius, br: glass.bottomRightRadius }].concat(cutouts)
    }
    readonly property real extent: Math.ceil(outline ? Math.max(1, size / 3) + Math.abs(offsetY) : size + Math.abs(offsetY))
    visible: on && strength > 0.01 && (outline || keep || !Look.blursAll)
    Item {
        id: ink
        x: -sh.extent; y: -sh.extent
        width: sh.width + 2 * sh.extent; height: sh.height + 2 * sh.extent
        layer.enabled: mask.item !== null
        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            maskEnabled: true
            maskInverted: true
            maskSource: mask.item
        }
        Repeater {
            model: sh.outline ? 4 : 6
            Rectangle {
                required property int index
                readonly property real spread: sh.outline
                    ? Math.max(1, Math.round((index + 1) * sh.size / 12))
                    : sh.size * (index + 1) / 6
                x: sh.extent - spread; y: sh.extent + sh.offsetY - spread
                width: sh.width + 2 * spread; height: sh.height + 2 * spread
                radius: Look.sq ? 0 : sh.radius + spread
                readonly property real shade: sh.outline ? sh.strength * 0.07 : sh.amp * (1 - (index + 1) * 0.8 / 6)
                color: sh.ring ? "transparent" : Qt.rgba(0, 0, 0, shade)
                border.width: sh.ring ? spread : 0
                border.color: Qt.rgba(0, 0, 0, shade)
            }
        }
    }
    Loader {
        id: mask
        active: sh.visible && sh.maskedCuts.length > 0
        width: ink.width; height: ink.height
        sourceComponent: Item {
            id: cutMask
            visible: false
            layer.enabled: true
            // Reuse delegates when curved pieces appear and disappear during the reveal.
            readonly property int count: sh.maskedCuts.length
            property int capacity: 0
            Component.onCompleted: capacity = Math.max(capacity, count)
            onCountChanged: capacity = Math.max(capacity, count)
            Repeater {
                model: cutMask.capacity
                Item {
                    required property int index
                    readonly property var cut: sh.maskedCuts[index]
                    readonly property real bleed: 1
                    x: cut ? cut.x + sh.extent - bleed : 0; y: cut ? cut.y + sh.extent - bleed : 0
                    width: cut ? cut.w + 2 * bleed : 0; height: cut ? cut.h + 2 * bleed : 0
                    Rectangle {
                        anchors.fill: parent
                        visible: !!parent.cut && !parent.cut.path && parent.cut.turn === undefined
                        color: "white"
                        topLeftRadius: parent.cut ? parent.cut.tl || 0 : 0
                        topRightRadius: parent.cut ? parent.cut.tr || 0 : 0
                        bottomLeftRadius: parent.cut ? parent.cut.bl || 0 : 0
                        bottomRightRadius: parent.cut ? parent.cut.br || 0 : 0
                    }
                    Loader {
                        id: exactCut
                        readonly property var cut: parent.cut
                        active: !!cut && !!cut.path
                        x: active ? parent.bleed + cut.dx : 0
                        y: active ? parent.bleed + cut.dy : 0
                        sourceComponent: Shape {
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                fillColor: "white"; strokeWidth: -1
                                PathSvg { path: exactCut.cut ? exactCut.cut.path : "" }
                            }
                        }
                    }
                    Ear {
                        r: parent.cut && parent.cut.turn !== undefined ? parent.width : 0
                        turn: parent.cut ? parent.cut.turn || 0 : 0
                        fill: "white"
                        visible: r > 0.5
                    }
                }
            }
        }
    }
}
