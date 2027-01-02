import QtQuick
import QtQuick.Shapes

// V8.30: the workspaces as a Pac-Man corridor. An empty one is a dot, one with windows is a ghost that watches him; he runs to
// the one you open, eats the dots, and a ghost he comes close to turns blue and is gone while he stands there. Behind him the
// dots grow back. Nothing moves while you stay where you are. (The same file in Settings, for the preview.)
Item {
    id: wp
    property int n: 5
    property int act: 0
    property var occ: []
    property int hover: -1
    property real u: 24
    property color acc: "#9ec9bd"
    property color ink: "#10201c"
    property color fg: "white"
    property color dim: "gray"
    property color cont: Qt.rgba(1, 1, 1, 0.13)
    property bool sq: false
    property real rk: 1          // how round its corners are (1: as drawn)
    property string family: "sans-serif"
    property int dur: 260
    property int ease: Easing.OutBack
    readonly property real cw: Math.round(u * 1.04)
    readonly property real pad: u * 0.16
    width: n * cw + 2 * pad; height: u
    readonly property var hues: ["#FF8A80", "#F8A5D0", "#80DEEA", "#FFCC80"]
    // the corridor
    Rectangle { anchors.fill: parent; radius: wp.sq ? 0 : wp.rk * height / 2; color: Qt.rgba(wp.acc.r, wp.acc.g, wp.acc.b, 0.07); border.width: Math.max(1, wp.u * 0.055); border.color: Qt.rgba(wp.acc.r, wp.acc.g, wp.acc.b, 0.38) }

    Repeater {
        model: wp.n
        delegate: Item {
            id: ce
            required property int index
            readonly property bool full: wp.occ[index] === true
            readonly property real cx: wp.pad + (index + 0.5) * wp.cw
            readonly property real d: pac.cx - cx                       // where he is, from here
            readonly property bool under: Math.abs(d) < wp.cw * 0.42
            readonly property bool eaten: !under && (pac.toLeft ? cx < pac.from && d < 0 : cx > pac.from && d > 0)
            x: cx - width / 2; width: wp.cw; height: wp.height
            // a dot
            Rectangle {
                anchors.centerIn: parent; width: Math.max(2, wp.u * 0.2); height: width; radius: wp.sq ? 0 : wp.rk * width / 2; color: wp.hover === ce.index ? wp.fg : wp.dim
                visible: !ce.full; scale: ce.under || (ce.eaten && run.running) ? 0 : (wp.hover === ce.index ? 1.5 : 1)
                Behavior on scale { NumberAnimation { duration: ce.under ? 90 : 320; easing.type: Easing.OutBack } }
            }
            // a ghost
            Item {
                id: gh
                visible: ce.full
                anchors.centerIn: parent; width: wp.u * 0.68; height: wp.u * 0.72
                readonly property bool scared: run.running && Math.abs(ce.d) < wp.cw * 1.7 && (pac.toLeft ? ce.d > 0 : ce.d < 0)
                readonly property color body: scared ? "#6C8CFF" : wp.hues[ce.index % 4]
                scale: ce.under ? 0 : (wp.hover === ce.index ? 1.14 : 1); opacity: ce.under ? 0 : 1
                Behavior on scale { NumberAnimation { duration: ce.under ? 110 : 420; easing.type: ce.under ? Easing.InQuad : Easing.OutBack } }
                Behavior on opacity { NumberAnimation { duration: 140 } }
                readonly property real foot: run.running && Math.floor(pac.cx / (wp.cw * 0.22)) % 2 ? 1 : 0       // his feet: two steps
                Shape {
                    anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        id: sp
                        readonly property real w: gh.width
                        readonly property real h: gh.height
                        fillColor: gh.body; strokeColor: "transparent"
                        Behavior on fillColor { ColorAnimation { duration: 120 } }
                        startX: 0; startY: sp.h * 0.94
                        PathLine { x: 0; y: sp.w / 2 }
                        PathArc { x: sp.w; y: sp.w / 2; radiusX: sp.w / 2; radiusY: sp.w / 2 }
                        PathLine { x: sp.w; y: sp.h * 0.94 }
                        PathQuad { x: sp.w * (gh.foot ? 0.62 : 0.72); y: sp.h * 0.86; controlX: sp.w * 0.86; controlY: sp.h * 1.12 }
                        PathQuad { x: sp.w * (gh.foot ? 0.3 : 0.4); y: sp.h * 0.86; controlX: sp.w * 0.5; controlY: sp.h * 1.12 }
                        PathQuad { x: 0; y: sp.h * 0.94; controlX: sp.w * 0.16; controlY: sp.h * 1.12 }
                    }
                }
                // the eyes follow him
                Repeater { model: 2
                    delegate: Rectangle { required property int index; width: gh.width * 0.3; height: gh.width * 0.36; radius: wp.sq ? 0 : wp.rk * width / 2; color: "white"; x: gh.width * (index ? 0.56 : 0.14) + look.v * gh.width * 0.03; y: gh.height * 0.26
                        Rectangle { width: parent.width * 0.55; height: width; radius: wp.sq ? 0 : wp.rk * width / 2; color: "#1b2340"; anchors.verticalCenter: parent.verticalCenter; x: (parent.width - width) * (0.5 + 0.5 * look.v) } } }
                QtObject { id: look; property real v: ce.d < 0 ? -1 : 1; Behavior on v { NumberAnimation { duration: 200 } } }
            }
        }
    }
    // him
    Item {
        id: pac
        visible: wp.act >= 0 && wp.act < wp.n
        width: wp.u * 0.78; height: width; anchors.verticalCenter: parent.verticalCenter
        readonly property real tx: wp.pad + (Math.max(0, wp.act) + 0.5) * wp.cw
        property real cx: 0
        x: cx - width / 2
        property bool placed: false
        property bool toLeft: false
        property real from: 0
        property real mouth: 30
        property real side: toLeft ? -1 : 1
        Behavior on side { NumberAnimation { duration: 130; easing.type: Easing.InOutSine } }
        function go() {
            if (!placed) { cx = tx; from = tx; placed = true; return }
            if (Math.abs(tx - cx) < 0.5) return
            toLeft = tx < cx; from = cx
            run.stop(); run.to = tx; run.duration = Math.round(wp.dur * 0.52 * Math.abs(tx - cx) / wp.cw + wp.dur * 0.5); run.start()
        }
        onTxChanged: go()
        Component.onCompleted: go()
        NumberAnimation { id: run; target: pac; property: "cx"; easing.type: Easing.InOutSine; onFinished: { settle.restart(); gulp.restart() } }
        SequentialAnimation { running: run.running; loops: Animation.Infinite
            NumberAnimation { target: pac; property: "mouth"; to: 2; duration: 70; easing.type: Easing.InQuad }
            NumberAnimation { target: pac; property: "mouth"; to: 44; duration: 70; easing.type: Easing.OutQuad } }
        NumberAnimation { id: settle; target: pac; property: "mouth"; to: 30; duration: 240; easing.type: Easing.OutBack; easing.overshoot: 2.5 }
        // he swallows
        SequentialAnimation { id: gulp; NumberAnimation { target: pac; property: "scale"; to: 1.18; duration: 90; easing.type: Easing.OutQuad } NumberAnimation { target: pac; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack } }
        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            transform: Scale { origin.x: pac.width / 2; xScale: pac.side }
            ShapePath { id: pp; readonly property real r: pac.width / 2; fillColor: wp.acc; strokeColor: "transparent"; startX: r; startY: r
                PathAngleArc { centerX: pp.r; centerY: pp.r; radiusX: pp.r; radiusY: pp.r; startAngle: pac.mouth; sweepAngle: 360 - 2 * pac.mouth }
                PathLine { x: pp.r; y: pp.r } }
        }
        Rectangle { width: pac.width * 0.15; height: width; radius: width / 2; color: wp.ink; y: pac.height * 0.18; x: pac.width / 2 + pac.side * pac.width * 0.08 - width / 2 }
    }
}
