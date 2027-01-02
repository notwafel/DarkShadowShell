import QtQuick
import Quickshell.Widgets

// V8.20: a thick slider with its name inside, for the cards of the bar: the sound of everything, of an app, of the microphone,
// the brightness. A click on the icon mutes, the wheel nudges.
Rectangle {
    id: vr
    property var bp: null
    property string name: ""
    property string icon: "volume_up"
    property string iconOff: "volume_off"
    property string iconSrc: ""
    property bool main: false
    property bool off: false
    property real v: 0
    signal moved(real v)
    signal hit()
    signal nudged(real d)
    width: parent ? parent.width : 300; height: 56
    radius: Look.sq ? 0 : Look.rk * (vm.pressed ? 20 : 28); color: bp.chip; clip: true
    Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
    readonly property color inside: main ? bp.ink : bp.inkCont
    readonly property real w: 56 + (width - 56) * Math.max(0, Math.min(1, v))
    Rectangle { id: fill; height: parent.height; radius: parent.radius; color: vr.main ? vr.bp.acc : vr.bp.cont; opacity: vr.off ? 0.35 : 1; width: vr.w
        Behavior on width { enabled: !vm.pressed; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } } Behavior on opacity { NumberAnimation { duration: 180 } } }
    IconImage { visible: vr.iconSrc !== ""; x: 16; anchors.verticalCenter: parent.verticalCenter; implicitSize: 24; source: vr.iconSrc; opacity: vr.off ? 0.45 : 1 }
    // the words are drawn twice, each half in the color that reads on what lies under it
    component Words: Item {
        id: wd
        property color col: vr.bp.fg
        width: vr.width; height: vr.height
        Text { x: 68; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 142; elide: Text.ElideRight; text: vr.name; color: wd.col; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
        Text { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; text: Math.round(vr.v * 100) + "%"; color: wd.col; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.DemiBold }
    }
    Item { x: fill.width; width: Math.max(0, vr.width - x); height: parent.height; clip: true; Words { x: -fill.width } }
    Item { width: fill.width; height: parent.height; clip: true; Words { col: vr.off ? vr.bp.fg : vr.inside } }
    MIcon { visible: vr.iconSrc === ""; x: 18; anchors.verticalCenter: parent.verticalCenter; size: 20; name: vr.off ? vr.iconOff : vr.icon; glyph: ""; color: vr.off ? vr.bp.fg : vr.inside }
    MouseArea { id: vm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; preventStealing: true
        function at(x) { return Math.max(0, Math.min(1, (x - 28) / (width - 56))) }
        property real x0: 0
        property bool drag: false
        onPressed: function(m) { x0 = m.x; drag = false }
        onPositionChanged: function(m) { if (drag || Math.abs(m.x - x0) > 4) { drag = true; vr.moved(at(m.x)) } }
        onClicked: function(m) { if (drag) return; if (m.x < 54) vr.hit(); else vr.moved(at(m.x)) }
        onWheel: function(e) { vr.nudged(Look.notches(e) * 0.04) } }
}
