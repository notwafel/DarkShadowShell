import QtQuick

// V10: something is on its way: a soft shape that turns into the next one, over and over (Material 3's loading indicator, drawn
// our own way). It draws only while `running`.
Item {
    id: wt
    property color color: "#ffffff"
    property color back: "transparent"            // a circle behind it
    property bool running: visible
    implicitWidth: 72; implicitHeight: 72
    // [how many waves, how deep, how pointed]: one after the other
    readonly property var forms: [[9, 0.06], [4, 0.15], [8, 0.11], [2, 0.2], [5, 0.075], [6, 0.14], [3, 0.1]]
    property int step: 0
    property real k: 1                             // 0 the old one .. 1 the new one (a little past it, and back)
    property real spin: 0
    Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * width / 2; color: wt.back; visible: wt.back.a > 0 }
    SequentialAnimation {
        running: wt.running && wt.visible; loops: Animation.Infinite
        ScriptAction { script: { wt.step = (wt.step + 1) % wt.forms.length; turnA.from = wt.spin % 360; turnA.to = turnA.from + 130 } }
        ParallelAnimation {
            NumberAnimation { target: wt; property: "k"; from: 0; to: 1; duration: 620; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial }
            NumberAnimation { id: turnA; target: wt; property: "spin"; duration: 650; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial }
        }
    }
    onKChanged: if (visible) cv.requestPaint()
    onColorChanged: cv.requestPaint()
    Canvas {
        id: cv
        anchors.centerIn: parent; width: parent.width * 0.62; height: width
        rotation: Look.sq ? 0 : wt.spin
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const c = getContext("2d"), n = 90, m = width / 2, a = wt.forms[(wt.step + wt.forms.length - 1) % wt.forms.length], b = wt.forms[wt.step]
            c.reset(); c.fillStyle = wt.color
            if (Look.sq) { c.fillRect(m * 0.4, m * 0.4, m * 1.2, m * 1.2); return }
            c.beginPath()
            for (let i = 0; i <= n; i++) {
                const t = i / n * 2 * Math.PI, ra = 1 - a[1] + a[1] * Math.cos(a[0] * t), rb = 1 - b[1] + b[1] * Math.cos(b[0] * t)
                const r = m * 0.92 * Math.max(0.3, Math.min(1.08, ra + (rb - ra) * wt.k))
                if (i) c.lineTo(m + r * Math.cos(t), m + r * Math.sin(t)); else c.moveTo(m + r, m)
            }
            c.closePath(); c.fill()
        }
    }
}
