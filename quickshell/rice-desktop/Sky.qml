import QtQuick

// What moves over your wallpaper: shooting stars, rain, a storm, snow, petals, fireflies, fireworks (Settings > Wallpaper), and the stars
// behind Settings. One picture that the graphics card works out from the time (sky.frag): no pictures in memory and nothing
// for the processor to do. It is only made while it is on, and only runs while somebody can see it.
Item {
    id: sk
    property string kind: "stars"
    property real amount: 0.6                 // 0 .. 1
    property bool running: true
    property real flow: 1                     // how fast the time goes
    property bool light: false                // on battery: about 22 pictures a second
    property color glow: "#a8c7fa"            // your theme's color
    property bool low: false                  // stars: also low on the picture (over a wallpaper they fade above the ground)
    property real fall: 1                     // stars: the shooting ones
    property real dpr: 1
    property real renderScale: 1
    property real near: 1                     // less: a piece of the picture, larger (small previews)
    // the time starts again before the numbers get too big to be exact; it is dark for a moment then
    property real t: 40 + Math.random() * 300
    readonly property real end: 1500
    function step(s) { t = t > end ? 20 : t + Math.min(0.07, s) * flow }
    readonly property bool going: running && visible && width > 0
    // no more than about 70 pictures a second, however fast the screen is
    property real wait: 0
    FrameAnimation { running: sk.going && !sk.light; onTriggered: { sk.wait += Math.min(0.1, frameTime); if (sk.wait >= 0.013) { const s = sk.wait; sk.wait = 0; sk.step(s) } } }
    Timer { interval: 45; repeat: true; running: sk.going && sk.light; onTriggered: sk.step(0.045) }

    // what is in the air now (sky.frag: a0 .. a5). Each lane sends one after another, with a pause of its own
    readonly property bool shots: kind === "stars" || kind === "fireworks"
    function h(n) { const v = Math.sin(n * 127.1 + 11.7) * 43758.5453; return v - Math.floor(v) }
    readonly property var air: {
        const out = [], fw = kind === "fireworks", most = fw ? 6 : 4
        if (shots) for (let i = 0; i < (fw ? 2 : 3) + Math.round(amount * 5) && out.length < most; i++) {
            const every = fw ? 3.0 + 1.4 * h(i + 5.3) : 4.5 + 6 * h(i + 3.1), c = t / every + h(i * 7.3), n = Math.floor(c), k = (c - n) * every
            const r2 = h(n * 7.1 + i * 29.3)
            // (burnt out: until the next one the lane is empty)
            if (k <= (fw ? 3.4 : r2 > 0.78 ? 2.9 : 1.4)) out.push(Qt.vector4d(h(n * 13.7 + i * 5.1), h(n * 3.9 + i * 17.7), r2, k))
        }
        while (out.length < 6) out.push(Qt.vector4d(0, 0, 0, -1))
        return out
    }

    // drawn no larger than this many lines (a 4K screen has four times the pixels, and nobody sees it in rain); the glowing
    // ones are soft anyway: at half the size
    readonly property real lines: Math.max(1, Math.round(Math.min(height * dpr * renderScale * (kind === "fireflies" ? 0.5 : 1), kind === "fireflies" ? 640 : 1440)))
    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("sky.frag.qsb")
        opacity: Math.min(1, Math.max(0, (sk.t - 20) / 1.2), Math.max(0, (sk.end - sk.t) / 1.2))
        layer.enabled: sk.lines < Math.round(sk.height * sk.dpr)
        layer.smooth: true
        layer.textureSize: Qt.size(Math.max(1, Math.round(sk.lines * asp)), sk.lines)
        property real t: sk.t
        property real style: ({ stars: 0, rain: 1, storm: 2, snow: 3, petals: 4, fireflies: 5, fireworks: 6 })[sk.kind] || 0
        property real asp: sk.width / Math.max(1, sk.height)
        property real px: sk.near / sk.lines
        property real amount: sk.amount
        property real low: sk.low ? 1 : 0
        property point look: Qt.point(0, 0)
        property color glow: sk.glow
        property real fall: sk.fall
        property real near: sk.near
        property vector4d a0: sk.air[0]
        property vector4d a1: sk.air[1]
        property vector4d a2: sk.air[2]
        property vector4d a3: sk.air[3]
        property vector4d a4: sk.air[4]
        property vector4d a5: sk.air[5]
    }
}
