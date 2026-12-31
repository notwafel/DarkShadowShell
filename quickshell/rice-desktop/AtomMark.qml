import QtQuick
import QtQuick.Shapes

// The logo of DarkShadowShell Reimagined, alive: an atom. Three electrons run round a nucleus on tilted orbits and
// leave a fading tail, the nucleus breathes and turns, and now and then a soft wave leaves it. Pointing at it makes
// the electrons faster, a click excites it. No background, so it sits on anything.
//   size     width and height
//   running  play the animations (pause them when the logo is not on screen)
//   intro    draw itself in when it appears (the nucleus pops up, the orbits are drawn, the electrons start)
//   extras   the wave and the glow around it, and the pointer (off for small places, like the bar)
//   live     V9.6.1, the bar: it lives with the computer: the busier the processor (load, 0 .. 1), the faster the electrons, and the
//            nucleus beats with the music (beat, 0 .. 1)
Item {
    id: logo
    property real size: 140
    property bool running: visible && !Look.covered && !Look.calm
    property bool intro: false
    property bool extras: true
    // hot: the light part of the nucleus and the electrons, warm: the orbits, cool: the other part, glowColor: the light
    property color hot: "#e9f2ff"
    property color warm: "#8fb4ff"
    property color cool: "#6b7dff"
    property color glowColor: "#7d9dff"
    // 0 → 1 while it draws in (stays 1 without intro)
    property real reveal: intro ? 0 : 1
    function ease(a, b) { const p = Math.max(0, Math.min(1, (reveal - a) / (b - a))); return 1 - Math.pow(1 - p, 3) }

    width: size
    height: size

    readonly property real rx: size * 0.45
    readonly property real ry: size * 0.165
    readonly property real thick: Math.max(1.5, size * 0.014)

    function replay() { reveal = 0; revealAnim.restart() }
    NumberAnimation {
        id: revealAnim
        target: logo; property: "reveal"; from: 0; to: 1
        duration: 1900; easing.type: Easing.Linear
    }
    Component.onCompleted: if (intro && visible) revealAnim.start()
    onVisibleChanged: if (intro && visible && reveal === 0 && !revealAnim.running) revealAnim.start()

    // ---- the clock of it all: one step a frame, faster while the pointer is on it or after a click
    property real t: 0
    property real burst: 0
    property bool live: false
    property real load: 0
    property real beat: 0
    property real pace: 0.3 + 3.9 * Math.pow(Math.max(0, Math.min(1, load)), 1.25)
    Behavior on pace { NumberAnimation { duration: 1500; easing.type: Easing.InOutSine } }
    // no more pictures than the movement needs: at rest it creeps, about ten a second are smooth; at work thirty
    readonly property real go_: pace + 2.4 * beat
    Timer { interval: Math.max(Look.eco ? 60 : 33, Math.min(110, 1400 / Math.max(1, logo.rx * 2.2 * logo.go_))); repeat: true; running: logo.live && logo.running && logo.visible
        onTriggered: logo.t += interval / 1000 * logo.go_ }
    property real speed: (extras && hover.hovered ? 1.9 : 1) + 4 * burst
    Behavior on speed { enabled: logo.burst === 0; NumberAnimation { duration: 500; easing.type: Easing.InOutSine } }
    NumberAnimation { id: burstA; target: logo; property: "burst"; from: 1; to: 0; duration: 1500; easing.type: Easing.OutCubic }
    FrameAnimation { running: logo.running && logo.visible && !logo.live; onTriggered: logo.t += Math.min(0.05, frameTime) * logo.speed }
    HoverHandler { id: hover; enabled: logo.extras }
    TapHandler { enabled: logo.extras; onTapped: { burstA.restart(); wave.restart() } }

    // ---- a soft light behind it
    Rectangle {
        visible: logo.extras
        anchors.centerIn: parent
        width: logo.size * 0.62; height: width; radius: width / 2
        color: "transparent"
        opacity: logo.ease(0, 0.4) * (0.75 + 0.25 * Math.sin(logo.t * 1.5))
        Repeater {
            model: 7
            Rectangle { anchors.centerIn: parent; width: parent.width * (1 - index * 0.13); height: width; radius: width / 2
                color: Qt.rgba(logo.glowColor.r, logo.glowColor.g, logo.glowColor.b, 0.035) }
        }
    }
    // ---- a wave that leaves the nucleus
    Rectangle {
        id: ring
        property real k: 1
        visible: logo.extras && k < 1
        anchors.centerIn: parent
        width: logo.size * (0.2 + 0.78 * k); height: width; radius: width / 2
        color: "transparent"
        border.width: Math.max(1, logo.thick * 1.4 * (1 - k)); border.color: logo.warm
        opacity: 0.6 * (1 - k)
        NumberAnimation { id: wave; target: ring; property: "k"; from: 0; to: 1; duration: 1500; easing.type: Easing.OutCubic }
        Timer { interval: 4600; repeat: true; running: logo.running && logo.extras && logo.visible; onTriggered: wave.restart() }
    }

    // ---- the orbits and their electrons; the whole of them turns very slowly
    Item {
        id: orbits
        anchors.fill: parent
        rotation: logo.t * 5
        Repeater {
            model: 3
            delegate: Item {
                id: orb
                required property int index
                anchors.fill: parent
                rotation: index * 60 + 90
                readonly property real drawn: logo.ease(0.18 + index * 0.13, 0.62 + index * 0.13)
                readonly property real a: logo.t * (2.1 + index * 0.23) + index * 2.1
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    opacity: logo.size < 60 ? 0.9 : 0.62
                    ShapePath {
                        strokeWidth: logo.thick; strokeColor: logo.warm; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: logo.size / 2; centerY: logo.size / 2; radiusX: logo.rx; radiusY: logo.ry; startAngle: 0; sweepAngle: 360 * orb.drawn }
                    }
                }
                // the electron (0) and its tail
                Repeater {
                    model: 9
                    delegate: Rectangle {
                        required property int index
                        readonly property real an: orb.a - index * 0.085
                        // nearer in the lower half of its orbit: a little bigger there
                        readonly property real near: 0.86 + 0.2 * Math.sin(an)
                        width: Math.max(2.4, logo.size * 0.062) * near * (index === 0 ? 1 : 0.8 - index * 0.075); height: width; radius: width / 2
                        x: logo.size / 2 + Math.cos(an) * logo.rx - width / 2
                        y: logo.size / 2 + Math.sin(an) * logo.ry - height / 2
                        color: index === 0 ? logo.hot : logo.warm
                        opacity: (index === 0 ? 1 : 0.5 * (1 - index / 9)) * Math.max(0, Math.min(1, (orb.drawn - 0.8) * 5))
                    }
                }
            }
        }
    }

    // ---- the nucleus: seven balls, packed, breathing
    Item {
        id: core
        anchors.centerIn: parent
        width: logo.size * 0.2; height: width
        rotation: -logo.t * 22
        scale: logo.ease(0, 0.3) * (1 + 0.045 * Math.sin(logo.t * 3) + 0.22 * logo.burst + 0.62 * logo.beat)
        // small (the bar): one ball reads better than seven
        Rectangle { visible: logo.size < 60; anchors.centerIn: parent; width: parent.width * 1.15; height: width; radius: width / 2; color: logo.hot }
        Repeater {
            model: logo.size < 60 ? 0 : 7
            delegate: Rectangle {
                required property int index
                // six round one in the middle; the middle one lies on top
                readonly property int k: index
                readonly property real an: k * Math.PI / 3
                readonly property color c: k === 6 || k % 2 === 0 ? logo.hot : logo.cool
                width: core.width * 0.47; height: width; radius: width / 2
                x: core.width / 2 + (k === 6 ? 0 : Math.cos(an) * core.width * 0.29) - width / 2
                y: core.width / 2 + (k === 6 ? 0 : Math.sin(an) * core.width * 0.29) - height / 2
                color: c
                border.width: Math.max(0.5, logo.size * 0.005); border.color: Qt.darker(c, 1.35)
                // a small light on every ball
                Rectangle { visible: logo.size > 60; x: parent.width * 0.24; y: parent.height * 0.2; width: parent.width * 0.26; height: width; radius: width / 2; color: Qt.rgba(1, 1, 1, 0.5) }
            }
        }
    }
}
