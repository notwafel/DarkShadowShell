import QtQuick

// One way a new wallpaper comes in, shown by itself: your own wallpapers change in the tile while the pointer is on
// it (wallfx.frag, the same drawing the desktop uses). Settings > Wallpaper > Animation.
Rectangle {
    id: tt
    property string name: ""
    property string sym: ""
    property int fx: -1                     // the style in wallfx.frag; -1: only its icon
    property string from: ""                // two pictures (small previews)
    property string to: ""
    property bool on: false
    property bool ours: false
    signal picked()
    readonly property real inner: 6
    height: 118; radius: M3.sq ? 0 : M3.rk * (M3.rM)
    color: on ? M3.secondaryContainer : (ma.containsMouse ? M3.cardHi : M3.card)
    Behavior on color { ColorAnimation { duration: M3.d(200) } }
    scale: ma.pressed ? 0.97 : 1
    Behavior on scale { NumberAnimation { duration: M3.d(180); easing.type: Easing.OutCubic } }
    function play() { run.restart() }

    Item {
        id: stage
        x: tt.inner; y: tt.inner; width: parent.width - 2 * tt.inner; height: 72
        readonly property real r: M3.sq ? 0 : M3.rk * 10
        component Pic: Item {
            id: pc
            property string src: ""
            property color a: M3.primaryContainer
            property color b: M3.primary
            width: stage.width; height: stage.height; clip: true
            Rectangle { anchors.fill: parent; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: pc.a } GradientStop { position: 1; color: pc.b } } }
            Image { anchors.fill: parent; source: pc.src; asynchronous: true; fillMode: Image.PreserveAspectCrop; sourceSize.width: 360 }
        }
        Pic { id: pa; visible: false; src: tt.from; a: M3.surfaceHighest; b: M3.secondaryContainer }
        Pic { id: pb; visible: false; src: tt.to }
        ShaderEffectSource { id: sa; sourceItem: pa; live: true; visible: false; width: 1; height: 1 }
        ShaderEffectSource { id: sb; sourceItem: pb; live: true; visible: false; width: 1; height: 1 }
        component Fx: ShaderEffect {
            anchors.fill: parent
            fragmentShader: Qt.resolvedUrl("wallfx.frag.qsb")
            property var source: sb
            property real t: 0
            property real style: Math.max(0, tt.fx)
            property real asp: width / Math.max(1, height)
            property real seed: 0.37
            property point at: Qt.point(0.5, 0.5)
            property color glow: M3.primary
            property real rnd: stage.r / Math.max(1, height)
            property point sc: Qt.point(1, 1)
        }
        Fx { source: sa; t: 1 }
        Fx { t: tt.fx >= 0 ? tt.t : 0 }
        Icon { anchors.centerIn: parent; visible: tt.fx < 0; name: tt.sym; glyph: ""; size: 26; color: M3.ink }
    }
    // it plays, rests on the new one, and starts again while the pointer stays
    // resting: caught in the middle, so each one looks like itself
    readonly property real rest: fx < 0 ? 0 : fx === 16 ? 0.35 : fx === 14 ? 0.4 : fx === 3 ? 0.5 : (fx === 13 || fx === 11 || fx === 12 || fx === 15) ? 0.24 : 0.44
    property real t: rest
    SequentialAnimation {
        id: run
        running: false
        loops: ma.containsMouse ? Animation.Infinite : 1
        NumberAnimation { target: tt; property: "t"; from: 0; to: 1; duration: 1500 }
        PauseAnimation { duration: 500 }
        NumberAnimation { target: tt; property: "t"; to: 0; duration: 0 }
        PauseAnimation { duration: 260 }
        onStopped: tt.t = tt.rest
    }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter; y: 86; spacing: 6
        Icon { visible: tt.on; anchors.verticalCenter: parent.verticalCenter; name: "check"; glyph: ""; size: 15; color: M3.inkSecondaryC }
        T { anchors.verticalCenter: parent.verticalCenter; text: tt.name; font.pixelSize: 12; font.weight: tt.on ? Font.DemiBold : Font.Normal; color: tt.on ? M3.inkSecondaryC : M3.ink }
    }
    MouseArea {
        id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onEntered: if (tt.fx >= 0) run.restart()
        onClicked: { tt.picked(); if (tt.fx >= 0) run.restart() }
    }
}
