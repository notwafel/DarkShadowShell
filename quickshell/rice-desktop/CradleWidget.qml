import QtQuick

// Desktop widget "Newton's cradle" (V9.6.1): five balls. The one that falls stops, and the one on the other side leaves with its speed;
// they click with the seconds. Take one, or two or three from a side, and let go: they swing wide and calm down again.
Item {
    id: cr
    property var pal: null
    property real bg: 1
    property bool running: true
    readonly property int count: 5
    readonly property real d: 38                 // a ball
    readonly property real len: 128              // the strings
    readonly property real y0: 34
    readonly property real calm: 17              // degrees: how far they swing by themselves
    property real wide: calm                     // ... and now
    property int many: 1                         // how many swing together
    // 0: the left ones are all the way out; half way round: the right ones are
    property real ph: 0
    // a hand on them: from which side, how many, how far (degrees)
    property bool held: false
    property bool west: true
    property int took: 1
    property real pull: 0
    property int hits: 0                         // you hear the first few after you let go
    readonly property real swing: Math.cos(ph)
    function angle(i) {
        if (held) return west ? (i < took ? pull : 0) : (i >= count - took ? -pull : 0)
        if (swing > 0) return i < many ? wide * swing : 0
        return i >= count - many ? wide * swing : 0
    }
    property real lastT: 0
    function step(s) {
        const was = swing
        ph = (ph + Math.PI * s) % (2 * Math.PI)
        // wide ones calm down in some twenty seconds, and they come back into step with the clock (a click on every second)
        if (wide > calm) wide = Math.max(calm, wide - (0.35 + (wide - calm) * 0.055) * s)
        const sec = Date.now() % 2000 / 2000 * 2 * Math.PI + Math.PI / 2
        let e = (sec - ph) % (2 * Math.PI); if (e > Math.PI) e -= 2 * Math.PI; if (e < -Math.PI) e += 2 * Math.PI
        ph += e * Math.min(1, s * (wide > calm + 1 ? 0 : 0.5))
        if ((was > 0) !== (swing > 0) && hits > 0) { hits--; Sfx.play("click") }
    }
    function letGo() {
        held = false; many = took; wide = Math.max(4, pull); ph = west ? 0 : Math.PI; hits = pull > calm ? 6 : 0; lastT = Date.now()
    }
    onRunningChanged: { if (!running) { held = false; hits = 0 } lastT = Date.now() }
    Timer { interval: Look.eco ? 50 : Look.fps > 0 ? Math.max(16, Math.round(1000 / Look.fps)) : 16; repeat: true; running: cr.running && !cr.held && !Look.covered
        onTriggered: { const n = Date.now(); cr.step(Math.max(0, Math.min(0.12, (n - cr.lastT) / 1000))); cr.lastT = n } }

    readonly property color main: pal ? pal.primary : "#a8c7fa"
    readonly property color wood: pal ? Qt.alpha(pal.fg, 0.78) : "white"
    Card { anchors.fill: parent; k: cr.bg; pal: cr.pal }
    readonly property real x0: (width - (count - 1) * d) / 2       // the first string
    // the frame
    Rectangle { x: 34; y: cr.y0 - 8; width: parent.width - 68; height: 8; radius: Look.sq ? 0 : Look.rk * 4; color: cr.wood }
    Repeater { model: 2; Rectangle { required property int index; x: index === 0 ? 34 : cr.width - 42; y: cr.y0 - 8; width: 8; height: cr.height - y - 30; radius: Look.sq ? 0 : Look.rk * 4; color: cr.wood } }
    Rectangle { x: 22; y: parent.height - 34; width: parent.width - 44; height: 12; radius: Look.sq ? 0 : Look.rk * 6; color: cr.wood }
    // where they are, on the board
    Repeater { model: cr.count
        Rectangle { required property int index
            readonly property real a: cr.angle(index) * Math.PI / 180
            readonly property real up: 1 - Math.cos(a)
            width: cr.d * (0.86 - 0.9 * up); height: 4; radius: 2; y: cr.height - 31; x: cr.x0 + index * cr.d - Math.sin(a) * cr.len - width / 2; color: "black"; opacity: 0.26 - 0.5 * up; visible: opacity > 0.02 } }
    Repeater {
        model: cr.count
        delegate: Item {
            id: one
            required property int index
            x: cr.x0 + index * cr.d; y: cr.y0
            width: 0; height: 0
            rotation: cr.angle(index); transformOrigin: Item.TopLeft
            Rectangle { x: -0.75; width: 1.5; height: cr.len - cr.d / 2 + 2; color: cr.wood; opacity: 0.75; antialiasing: true }
            Rectangle {
                x: -cr.d / 2 + 0.5; y: cr.len - cr.d / 2; width: cr.d - 1; height: width; radius: width / 2; antialiasing: true
                rotation: -one.rotation
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.lighter(cr.main, 1.35) }
                    GradientStop { position: 0.45; color: cr.main }
                    GradientStop { position: 1; color: Qt.darker(cr.main, 2.3) } }
                // light on it, and the light of the board from below
                Rectangle { x: parent.width * 0.2; y: parent.height * 0.12; width: parent.width * 0.42; height: parent.height * 0.26; radius: height / 2; rotation: -24; color: "white"; opacity: 0.62; antialiasing: true }
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.84; width: parent.width * 0.4; height: parent.height * 0.07; radius: height / 2; color: "white"; opacity: 0.2 }
            }
        }
    }
    MouseArea {
        anchors.fill: parent; hoverEnabled: true; enabled: cr.running
        property int from: 0
        function ball(mx, my) { for (let i = 0; i < cr.count; i++) { const a = cr.angle(i) * Math.PI / 180, x = cr.x0 + i * cr.d - Math.sin(a) * cr.len, y = cr.y0 + Math.cos(a) * cr.len; if (Math.hypot(mx - x, my - y) < cr.d * 0.72) return i } return -1 }
        function to(mx, my) { return Math.atan2(cr.x0 + from * cr.d - mx, Math.max(1, my - cr.y0)) * 180 / Math.PI }     // left is more than 0
        cursorShape: cr.held ? Qt.ClosedHandCursor : over >= 0 ? Qt.OpenHandCursor : Qt.ArrowCursor
        property int over: -1
        onPressed: function(m) { const b = ball(m.x, m.y); if (b < 0) { m.accepted = false; return } from = b; cr.west = b <= 2; cr.took = cr.west ? b + 1 : cr.count - b; cr.pull = Math.max(0, cr.west ? to(m.x, m.y) : -to(m.x, m.y)); cr.held = true }
        onPositionChanged: function(m) {
            if (!cr.held) { over = ball(m.x, m.y); return }
            let v = to(m.x, m.y)
            // the middle one goes with the side you take it to
            if (from === 2) { cr.west = v >= 0; cr.took = 3 }
            v = cr.west ? v : -v
            cr.pull = Math.max(0, Math.min(42, v))
        }
        onReleased: if (cr.held) cr.letGo()
        onCanceled: if (cr.held) cr.letGo()
        onExited: over = -1
    }
}
