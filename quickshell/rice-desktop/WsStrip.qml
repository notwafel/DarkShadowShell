import QtQuick
import QtQuick.Shapes

// The workspaces of the DarkShadow host (V6.80: its own file, so the island shows them the same way when you switch).
// Styles (Settings > Bar): dots, lines, squares, rings, bubbles, number pills, numbers, letters, Pac-Man;
// Animation: bouncy, smooth or snappy. host: the Bar it belongs to (its settings, colors and workspaces).
Item {
    id: wsm
    property var host: null
    // the bar's colors (its NPal)
    readonly property var gp: host ? host.gpal : null
    // the height it sits in (the bar's, or the island's)
    property real h: host ? host.barH : 38
    // the island shows it without the wheel and clicks
    property bool interactive: true
    // the open one
    property int on: host ? host.focusedId : 1
    property bool shown: true
    readonly property string st: host.wsStyle
    readonly property bool special: st === "numbers" || st === "letters" || st === "pacman"
    readonly property bool dots: st === "dots"
    // V6.60: lines, squares, rings, bubbles (numbers in circles) and number pills
    readonly property bool gen: ["lines", "squares", "rings", "bubbles", "numpills"].indexOf(st) >= 0
    // V6.80: one marker slides from the workspace you leave to the one you open (lines, squares, rings,
    // bubbles), its front edge first and the back edge after it, so it stretches on the
    // way and settles. How it moves is Settings > Bar > Animation. Dots and number pills stretch the
    // active one instead (the row moves with it), on the same animation.
    readonly property bool slide: gen && st !== "numpills"
    readonly property color wMid: host.goo ? gp.inkContainer : Look.mist(0.62)
    readonly property color wFaint: host.goo ? gp.track : Look.mist(0.24)
    // every workspace has the same width, so nothing in the row moves; what moves is one marker that slides
    readonly property real cw: dots ? 16 : ((st === "lines" ? 12 : (st === "bubbles" ? 27 : (st === "numpills" ? 26 : (st === "rings" || st === "squares" ? 20 : 22)))))
    readonly property int count: host.maxWs()
    readonly property int fi: wsm.on - 1
    readonly property bool fiOk: fi >= 0 && fi < count
    width: special ? (own.item ? own.item.width : 0) : wsRow.width; height: wsm.h

    // ---------- the sliding marker ----------
    // its size at rest, per style
    readonly property real mw: st === "lines" ? 4 : (st === "squares" ? 14 : (st === "rings" ? 14 : 22))
    readonly property real mh: st === "lines" ? 22 : (st === "squares" ? 14 : (st === "rings" ? 14 : 22))
    property real lx: 0
    property real rx: 0
    property bool placed: false
    readonly property real tl: Math.max(0, fi) * cw + (cw - mw) / 2
    function place() {
        if (!slide || !fiOk) return
        const to = tl
        if (!placed || host.wsAnim === "none") { mkL.stop(); mkR.stop(); lx = to; rx = to + mw; placed = true; return }
        const right = to > lx
        // the front edge runs, the back edge follows a moment later
        mkL.stop(); mkR.stop()
        mkL.to = to; mkR.to = to + mw
        mkL.duration = right ? host.wsDur * 1.35 : host.wsDur
        mkR.duration = right ? host.wsDur : host.wsDur * 1.35
        mkL.easing.type = right ? Easing.OutCubic : host.wsEase
        mkR.easing.type = right ? host.wsEase : Easing.OutCubic
        mkL.start(); mkR.start()
    }
    onTlChanged: place()
    onSlideChanged: { placed = false; place() }
    Component.onCompleted: place()
    NumberAnimation { id: mkL; target: wsm; property: "lx"; easing.overshoot: 1.6 }
    NumberAnimation { id: mkR; target: wsm; property: "rx"; easing.overshoot: 1.6 }
    Rectangle {
        id: marker
        visible: wsm.slide && wsm.fiOk && wsm.placed
        readonly property real stretch: Math.max(0, Math.min(1, (wsm.rx - wsm.lx - wsm.mw) / wsm.cw))
        x: wsm.lx
        width: Math.max(2, wsm.rx - wsm.lx)
        // a little thinner while it stretches, like a drop of water
        height: wsm.mh * (1 - 0.22 * stretch)
        anchors.verticalCenter: parent.verticalCenter
        radius: Look.sq ? 0 : Look.rk * (wsm.st === "squares" ? 4 : Math.min(width, height) / 2)
        color: host.goo || wsm.gen ? host.wsTint(wsm.on) : Look.veil(0.16)
        Behavior on color { ColorAnimation { duration: 220 } }
    }

    Row {
        id: wsRow
        visible: !wsm.special
        anchors.verticalCenter: parent.verticalCenter
        spacing: wsm.dots ? 7 : (st === "numpills" ? 2 : 0)
        readonly property string st: wsm.st
        Repeater {
            model: wsm.special ? 0 : wsm.count
            delegate: Item {
                id: cell
                readonly property int wid: index + 1
                readonly property bool act: wsm.on === wid
                readonly property bool occ: host.occupied(wid)
                width: (wsm.dots || wsm.st === "numpills") && act ? 40 : wsm.cw; height: wsm.h
                Behavior on width { enabled: wsm.dots || wsm.st === "numpills"; NumberAnimation { duration: host.wsDur; easing.type: host.wsEase; easing.overshoot: 1.4 } }

                // dots: a dot, the active one stretched into a pill
                Rectangle {
                    visible: wsm.dots
                    anchors.centerIn: parent
                    width: parent.width; height: host.goo && act ? 22 : (host.goo ? 10 : 14); radius: Look.sq ? 0 : Look.rk * (height / 2)
                    Behavior on height { NumberAnimation { duration: host.wsDur; easing.type: host.wsEase; easing.overshoot: 1.4 } }
                    color: host.goo ? (act ? host.wsTint(wid) : (occ ? gp.inkContainer : gp.track))
                                   : (act ? host.wsTint(wid) : (occ ? Look.mist(0.62) : Look.mist(0.24)))
                    // Google: the active workspace shows its number
                    Text { anchors.centerIn: parent; visible: host.goo; opacity: act ? 1 : 0; text: String(wid)
                        color: gp.inkPrimary; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Bold
                        Behavior on opacity { NumberAnimation { duration: 200 } } }
                    scale: wm.containsMouse && !act ? 1.18 : 1
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Behavior on scale { ScaleAnimator { duration: 120 } }
                }
                // V6.60: the shapes of the new styles (the active one is the sliding marker; number pills
                // stretch their own)
                Rectangle {
                    id: gw
                    visible: wsm.gen
                    anchors.centerIn: parent
                    readonly property string st: wsm.st
                    readonly property bool own: st === "numpills"
                    width: st === "lines" ? 4 : (st === "squares" ? 13 : (st === "rings" ? 12 : (st === "bubbles" ? 22 : (act ? 34 : 22))))
                    height: st === "lines" ? (occ ? 15 : 10) : (st === "squares" ? 13 : (st === "rings" ? width : 22))
                    radius: Look.sq ? 0 : Look.rk * (st === "squares" ? 4 : Math.min(width, height) / 2)
                    // under the marker the cell's own shape steps aside (it would show at the marker's edges)
                    opacity: act && !own ? 0 : 1
                    color: act && own ? host.wsTint(wid)
                         : (st === "rings" || st === "squares" ? (occ && st === "squares" ? wsm.wMid : "transparent")
                         : (st === "bubbles" || st === "numpills" ? (occ ? Qt.rgba(host.fg.r, host.fg.g, host.fg.b, 0.14) : (st === "bubbles" ? Qt.rgba(host.fg.r, host.fg.g, host.fg.b, 0.05) : "transparent"))
                         : (occ ? wsm.wMid : wsm.wFaint)))
                    border.width: (act && own) || st === "lines" || st === "bubbles" || st === "numpills" ? 0 : (st === "rings" ? (occ ? 3 : 1.5) : (occ ? 0 : 1.5))
                    border.color: occ ? wsm.wMid : wsm.wFaint
                    scale: wm.containsMouse && !act ? 1.15 : 1
                    Behavior on width { NumberAnimation { duration: host.wsDur; easing.type: host.wsEase; easing.overshoot: 1.4 } }
                    Behavior on height { NumberAnimation { duration: host.wsDur; easing.type: host.wsEase; easing.overshoot: 1.4 } }
                    Behavior on opacity { NumberAnimation { duration: Math.round(host.wsDur * 0.6) } }
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Behavior on scale { ScaleAnimator { duration: 120 } }
                }
                Text {
                    anchors.centerIn: parent
                    visible: gw.visible && (gw.st === "bubbles" || gw.st === "numpills")
                    text: String(wid)
                    font.family: Fonts.main; font.pixelSize: 12; font.weight: act ? Font.Bold : Font.Medium
                    color: act ? gp.inkPrimary : (occ ? host.fg : host.dim)
                    Behavior on color { ColorAnimation { duration: host.wsDur } }
                }
                MouseArea { id: wm; anchors.fill: parent; enabled: wsm.interactive; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: host.goWs(wid) }
            }
        }
    }

    // ---------- numbers, letters and Pac-Man (V8.30): files of their own, the same ones Settings shows ----------
    readonly property var occs: { const l = []; for (let i = 1; i <= count; i++) l.push(host.occupied(i)); return l }
    property int over: -1
    Component { id: cNum; WsNumbers { shape: Look.shape } }
    Component { id: cLet; WsLetters { } }
    Component { id: cPac; WsPac { } }
    Loader {
        id: own
        active: wsm.special
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: wsm.st === "numbers" ? cNum : (wsm.st === "letters" ? cLet : cPac)
        function bind(k, f) { item[k] = Qt.binding(f) }
        onLoaded: {
            bind("n", function() { return wsm.count }); bind("act", function() { return wsm.fi }); bind("occ", function() { return wsm.occs }); bind("hover", function() { return wsm.over })
            bind("u", function() { return Math.max(16, Math.min(32, Math.round(wsm.h * 0.74))) })
            bind("acc", function() { return host.wsTint(wsm.on) }); bind("ink", function() { return wsm.gp ? wsm.gp.inkPrimary : "black" })
            bind("fg", function() { return host.goo ? wsm.gp.fg : host.fg }); bind("dim", function() { return host.goo ? wsm.gp.dim : host.dim })
            bind("cont", function() { return host.goo ? wsm.gp.container : Qt.rgba(0.27, 0.27, 0.28, 1) })
            bind("sq", function() { return Look.sq }); bind("rk", function() { return Look.rk }); bind("family", function() { return Fonts.numbers })
            bind("dur", function() { return host.wsDur }); bind("ease", function() { return host.wsEase })
        }
    }
    MouseArea {
        visible: wsm.special; enabled: wsm.interactive && wsm.special; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        function at(x) { const it = own.item; return it ? Math.max(0, Math.min(wsm.count - 1, Math.floor((x - (it.pad || 0)) / it.cw))) : -1 }
        onPositionChanged: function(m) { wsm.over = at(m.x) }
        onExited: wsm.over = -1
        onClicked: function(m) { host.goWs(at(m.x) + 1) }
    }
    // the wheel over the workspaces: one workspace per notch; a touchpad swipe: one workspace per swipe
    // (it sends dozens of small events: each of them went one workspace further)
    WheelHandler { id: wsWheel; enabled: wsm.interactive; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real sum: 0
        property bool done: false
        property Timer rest: Timer { interval: 260; onTriggered: { wsWheel.sum = 0; wsWheel.done = false } }
        onWheel: function(e) {
            // a mouse wheel: one step per full notch (high-resolution wheels send small parts of one)
            if (e.pixelDelta.y === 0) { rest.restart(); sum += e.angleDelta.y; if (Math.abs(sum) >= 120) { host.goWs(sum > 0 ? "e-1" : "e+1"); sum = 0 } return }
            rest.restart()
            if (done) return
            sum += e.pixelDelta.y
            if (Math.abs(sum) >= 40) { host.goWs(sum > 0 ? "e-1" : "e+1"); done = true }
        } }
}
