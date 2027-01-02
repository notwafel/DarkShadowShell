import QtQuick

// V10: the slider of the quick panel (CardQuick.qml): a full part, a small gap, an upright handle, a gap, the rest. The sign stands in the
// full part, and moves over to the rest when there is no room for it. Drag it, click anywhere, or turn the wheel.
Item {
    id: q
    property var bp: null
    property string icon: ""
    property bool off: false
    property real v: 0
    property bool held: ma.pressed
    signal moved(real v)
    signal hit()
    signal nudged(real d)
    height: 52
    readonly property real gap: 5
    readonly property real knob: 4
    readonly property real run: width - knob - 2 * gap
    property real at: Math.max(0, Math.min(1, v))
    Behavior on at { enabled: !ma.drag; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    readonly property real cut: Math.round(run * at)
    readonly property real r: Look.sq ? 0 : Look.rk * 20
    readonly property bool inside: cut > 46
    Rectangle { id: full; visible: width > 0.5; width: q.cut; height: parent.height; color: q.off ? q.bp.cont : q.bp.acc
        topLeftRadius: Math.min(q.r, width / 2); bottomLeftRadius: topLeftRadius; topRightRadius: Look.sq ? 0 : Look.rk * Math.min(5, width / 2); bottomRightRadius: topRightRadius
        Behavior on color { ColorAnimation { duration: 180 } } }
    Rectangle { width: q.knob; height: parent.height + (ma.pressed ? 10 : 6); y: (parent.height - height) / 2; x: q.cut + q.gap; radius: Look.sq ? 0 : Look.rk * 2; color: q.off ? q.bp.dim : q.bp.acc
        scale: ma.pressed ? 0.8 : 1; Behavior on scale { NumberAnimation { duration: 160 } } Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutBack } } }
    Rectangle { visible: width > 0.5; x: q.cut + q.knob + 2 * q.gap; width: Math.max(0, parent.width - x); height: parent.height; color: q.bp.chip
        topRightRadius: Math.min(q.r, width / 2); bottomRightRadius: topRightRadius; topLeftRadius: Look.sq ? 0 : Look.rk * Math.min(5, width / 2); bottomLeftRadius: topLeftRadius }
    MIcon { x: q.inside ? 16 : Math.min(q.width - 36, q.cut + q.knob + 2 * q.gap + 14); anchors.verticalCenter: parent.verticalCenter; size: 21; name: q.icon; glyph: ""; color: q.inside ? (q.off ? q.bp.inkCont : q.bp.ink) : q.bp.fg
        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } } }
    Text { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; visible: q.width - q.cut > 78; opacity: ma.containsMouse || ma.pressed ? 1 : 0; text: Math.round(q.v * 100)
        color: q.bp.fg; font.family: Fonts.numbers; font.pixelSize: 14; font.weight: Font.DemiBold; Behavior on opacity { NumberAnimation { duration: 160 } } }
    MouseArea {
        id: ma
        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; preventStealing: true
        property real x0: 0
        property bool drag: false
        function val(x) { return Math.max(0, Math.min(1, (x - q.gap - q.knob / 2) / q.run)) }
        onPressed: function(m) { x0 = m.x; drag = false }
        onPositionChanged: function(m) { if (pressed && (drag || Math.abs(m.x - x0) > 4)) { drag = true; q.moved(val(m.x)) } }
        onReleased: drag = false
        onClicked: function(m) { if (Math.abs(m.x - x0) > 4) return; if (m.x < 46) q.hit(); else q.moved(val(m.x)) }
        onWheel: function(e) { q.nudged(Look.notches(e) * 0.04) }
    }
}
