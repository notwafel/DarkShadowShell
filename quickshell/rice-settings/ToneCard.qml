import QtQuick
import QtQuick.Shapes

// V9.2.2: dark, light or by the clock (Color theme), each a small desktop. On "By the clock" the sun and the moon go round, and the
// land under them turns light and dark with them.
Rectangle {
    id: tc
    property string k: "dark"                 // dark | light | auto | wall (by the wallpaper)
    readonly property bool goes: k === "auto" || k === "wall"
    property string name: ""
    property string desc: ""
    property bool on: false
    property bool running: true
    signal picked()
    height: 214
    radius: M3.sq ? 0 : M3.rk * M3.rL
    color: on ? M3.secondaryContainer : (tm.containsMouse ? M3.cardHi : M3.card)
    border.width: on ? 2 : 0; border.color: M3.primary
    Behavior on color { ColorAnimation { duration: 160 } }
    scale: tm.pressed ? 0.985 : 1
    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    // 0 night .. 1 day
    property real turn: k === "light" ? 0.5 : 0
    Timer { interval: 40; repeat: true; running: tc.running && tc.goes && Prefs.moves && (tm.containsMouse || tc.on); onTriggered: tc.turn = (tc.turn + 0.0045) % 1 }
    readonly property real day: goes ? Math.max(0, Math.min(1, 0.5 - 1.3 * Math.cos(turn * Math.PI * 2))) : (k === "light" ? 1 : 0)
    function c(sd, ld, sl, ll) { return M3.hsl(M3.hue, (sd + (sl - sd) * day) * M3.sat, ld + (ll - ld) * day) }

    Rectangle {
        id: sky
        x: 10; y: 10; width: parent.width - 20; height: 132
        radius: M3.sq ? 0 : M3.rk * 16
        clip: true
        gradient: Gradient {
            GradientStop { position: 0; color: tc.c(0.9, 0.11, 1.1, 0.78) }
            GradientStop { position: 1; color: tc.c(0.9, 0.24, 1.2, 0.93) }
        }
        Repeater { model: 14; delegate: Rectangle { required property int index; x: sky.width * ((index * 0.618) % 1); y: 24 + 62 * ((index * 0.377) % 1); width: index % 3 ? 2 : 3; height: width; radius: width / 2; color: "#ffffff"; opacity: 0.8 * (1 - tc.day) } }
        // the sun and the moon on one wheel
        Item {
            id: wheel
            visible: tc.k !== "wall"
            width: 2; height: 2; x: sky.width * (tc.k === "auto" ? 0.5 : 0.72); y: tc.k === "auto" ? 122 : 108
            rotation: tc.k === "auto" ? tc.turn * 360 : (tc.k === "light" ? 180 : 0)
            Behavior on rotation { enabled: tc.k !== "auto"; NumberAnimation { duration: M3.d(600); easing.type: Easing.OutCubic } }
            Rectangle { x: -17; y: 52; width: 36; height: 36; radius: 18; color: "#FFC94D"
                Rectangle { anchors.centerIn: parent; width: 56; height: 56; radius: 28; color: "#FFC94D"; opacity: 0.25 } }
            Item { x: -15; y: -86; width: 32; height: 32; rotation: -wheel.rotation
                Rectangle { anchors.fill: parent; radius: 16; color: "#EDEBFF" }
                Rectangle { x: 8; y: 8; width: 7; height: 7; radius: 4; color: "#CFCBEA" }
                Rectangle { x: 18; y: 16; width: 5; height: 5; radius: 3; color: "#CFCBEA" } }
        }
        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeWidth: -1; fillColor: tc.c(0.8, 0.2, 0.7, 0.7); startX: 0; startY: 104
                PathCubic { x: sky.width; y: 96; control1X: sky.width * 0.3; control1Y: 62; control2X: sky.width * 0.65; control2Y: 128 }
                PathLine { x: sky.width; y: 134 } PathLine { x: 0; y: 134 } PathLine { x: 0; y: 104 } }
            ShapePath { strokeWidth: -1; fillColor: tc.c(0.8, 0.14, 0.7, 0.58); startX: 0; startY: 122
                PathCubic { x: sky.width; y: 112; control1X: sky.width * 0.35; control1Y: 134; control2X: sky.width * 0.7; control2Y: 92 }
                PathLine { x: sky.width; y: 134 } PathLine { x: 0; y: 134 } PathLine { x: 0; y: 122 } }
        }
        // by the wallpaper: the picture itself changes, a bright one and a dark one
        Item { anchors.fill: parent; visible: tc.k === "wall"
            Rectangle { width: 74; height: 74; radius: 37; x: sky.width * 0.62; y: 34; color: Qt.rgba(1, 0.9 - 0.3 * (1 - tc.day), 0.72 + 0.2 * (1 - tc.day), 0.55 + 0.35 * tc.day) }
        }
        // the bar and a window
        Rectangle { x: 8; y: 8; width: parent.width - 16; height: 14; radius: M3.sq ? 0 : M3.rk * 7; color: tc.c(0.4, 0.09, 0.8, 0.975)
            Rectangle { x: 5; y: 4; width: 16; height: 6; radius: 3; color: tc.c(1, 0.78, 1, 0.4) }
            Rectangle { anchors.centerIn: parent; width: 22; height: 4; radius: 2; color: tc.c(0.3, 0.8, 0.3, 0.25) } }
        Rectangle { x: 16; y: 34; width: Math.min(120, parent.width * 0.5); height: 74; radius: M3.sq ? 0 : M3.rk * 11; color: tc.c(0.4, 0.09, 0.8, 0.975)
            Column { x: 11; y: 11; spacing: 6
                Rectangle { width: 46; height: 7; radius: 3.5; color: tc.c(0.3, 0.9, 0.3, 0.15) }
                Rectangle { width: 72; height: 5; radius: 2.5; color: tc.c(0.2, 0.5, 0.2, 0.62) }
                Rectangle { width: 58; height: 5; radius: 2.5; color: tc.c(0.2, 0.5, 0.2, 0.62) }
                Rectangle { width: 40; height: 14; radius: M3.sq ? 0 : M3.rk * 7; color: tc.c(1, 0.78, 1, 0.4) } } }
        Rectangle { visible: tc.on; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 8; width: 24; height: 24; radius: M3.sq ? 0 : M3.rk * 12; color: M3.primary
            Icon { anchors.centerIn: parent; name: "check"; glyph: "\uf00c"; size: 14; color: M3.inkPrimary } }
    }
    T { x: 16; y: 152; width: parent.width - 32; elide: Text.ElideRight; text: tc.name; font.pixelSize: 15; font.weight: Font.DemiBold }
    T { kind: "reading"; x: 16; y: 174; width: parent.width - 32; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; text: tc.desc; font.pixelSize: 11; color: M3.inkDim }
    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tc.picked() }
}
