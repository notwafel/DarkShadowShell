import QtQuick

// A string of lights that hangs from its top edge, from one end to the other (Fest.qml). Pictures only (xmas/*.svg): the wire with the
// bulbs dark, and every second bulb lit in two more that take turns, so it costs three pictures and no drawing.
// `up`: the string lies on an edge below it (a bar at the bottom).
Item {
    id: ga
    property bool up: false
    property var exposed: null
    readonly property var panes: exposed === null ? [Qt.rect(0, 0, width, height)] : exposed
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
    component Pics: Item {
        id: pi
        required property rect pane
        property string part: ""
        x: -pane.x
        y: ga.up ? pane.y + pane.height - ga.height : -pane.y
        width: ga.width; height: ga.height
        Repeater {
            model: ga.n
            delegate: Image {
                required property int index
                x: index * ga.one; width: ga.one; height: ga.height
                visible: x < pi.pane.x + pi.pane.width && x + width > pi.pane.x
                source: Fest.art("lights-" + ga.bulbs + pi.part + ".svg"); sourceSize: Qt.size(240, 68); smooth: true; mipmap: true
            }
        }
    }
    Repeater {
        model: ga.panes.length
        delegate: Item {
            id: aperture
            required property int index
            readonly property rect pane: ga.panes[index] || Qt.rect(0, 0, 0, 0)
            x: pane.x; y: ga.up ? ga.height - pane.y - pane.height : pane.y
            width: pane.width; height: pane.height
            clip: ga.exposed !== null
            Pics { pane: aperture.pane }
            Pics { pane: aperture.pane; part: "-a"; opacity: ga.lightA }
            Pics { pane: aperture.pane; part: "-b"; opacity: ga.lightB }
        }
    }
}
