import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Effects

// V8.10: the Depth lock screen (Settings > Lock & login > Style). First the face (LockFace.qml): the clock behind the
// person in your wallpaper, the music and the notifications, your name. A key, a click or a swipe up brings the password:
// the picture comes closer and goes soft, your picture and the field rise in its place. Nothing typed for a while: back.
Item {
    id: d
    property var lv: null
    property var pal: null
    readonly property var root: lv ? lv.root : null
    readonly property real k: Math.max(0.6, Math.min(2.4, height / 930))
    readonly property bool sq: LockCtx.sq
    readonly property string scene: lv ? lv.scene : ""
    readonly property bool music: !!lv && lv.v("media", true) !== false && lv.first && lv.player.has

    // the way in: the picture settles, the pen writes the clock, the cards slide in one after the other
    property real t: 0
    readonly property bool started: t > 0.03
    visible: started || !Quickshell.env("RICE_LOCK_SHOT")
    NumberAnimation on t { from: 0; to: 1; duration: 1700; running: face.ready || late.over }
    Timer { id: late; property bool over: false; interval: 1200; running: true; onTriggered: over = true }

    // ---------- the password view ----------
    property bool login: false
    property real q: login ? 1 : 0
    // V9.7.2: the soft copies of the wallpaper (the Frost glass of the cards and digits, the blurred picture of the
    // password view) are only read while something shows them; a plain lock face over the sharp wallpaper reads none
    property bool frostWanted: false
    readonly property bool faceGlass: face.clockGlass
    onQChanged: wantFrost()
    onFaceGlassChanged: wantFrost()
    function wantFrost() { frostWanted = q > 0 || faceGlass || (wl.item !== null && wl.item.glassOn === true) }
    Behavior on q { NumberAnimation { duration: 560; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    readonly property string pass: root ? root.pass : ""
    readonly property string phase: root ? root.phase : "idle"
    function enter() { login = true; back.restart() }
    onPassChanged: { back.restart(); if (pass !== "") { login = true; bump.restart() } }
    onPhaseChanged: { back.restart(); if (phase === "wrong") shakeA.restart() }
    Timer { id: back; interval: 15000; onTriggered: if (d.pass === "" && d.phase !== "checking") d.login = false; else restart() }
    // Enter and the other keys that write nothing bring it too; Esc takes it away again
    function key(k) {
        // Esc: what you typed first, then the view
        if (k === Qt.Key_Escape) { if (!login) return false; if (pass !== "") lv.clearKeys(); else login = false; return true }
        const was = login
        enter()
        return !was && (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)      // it opened the view, nothing more
    }

    // the pointer: a click or a swipe up
    MouseArea {
        id: ma
        anchors.fill: parent; hoverEnabled: true
        property real y0: 0
        onPressed: function(m) { y0 = m.y; if (d.lv) d.lv.activate() }
        onReleased: function(m) { if (!d.login && (y0 - m.y > 40 * d.k || Math.abs(m.y - y0) < 8)) d.enter() }
        onPositionChanged: function(m) { if (width > 0) { face.mx = m.x / width * 2 - 1; face.my = m.y / height * 2 - 1 } }
    }
    // ---------- V9.8.0: a scene in place of the wallpaper and the clock ----------
    Scene {
        id: sc
        anchors.fill: parent
        visible: d.scene !== ""
        style: d.scene !== "" ? d.scene : "atom"; live: visible && d.started; sq: d.sq
        // the first minute as smooth as it gets; then nobody is looking so closely
        fps: Look.eco || still.over ? 30 : 60
        hh: d.lv ? d.lv.hh : "10"; mm: d.lv ? d.lv.mm : "22"; dateText: d.lv && d.lv.v("date", true) !== false ? d.lv.dateText : ""
        font: Fonts.main; num: d.lv ? d.lv.clockFont : Fonts.numbers; shape: Look.shape
        wall: d.scene !== "" && d.lv && d.lv.v("wall", "") !== "" ? "file://" + String(d.lv.v("wall", "")).split("/").map(encodeURIComponent).join("/") : ""
        primary: d.pal ? d.pal.primary : "white"; inkPrimary: d.pal ? d.pal.inkPrimary : "black"; container: d.pal ? d.pal.container : "#333"; inkContainer: d.pal ? d.pal.inkContainer : "white"
        surface: d.pal ? Qt.rgba(d.pal.surface.r, d.pal.surface.g, d.pal.surface.b, 1) : "#111"; dim: d.pal ? d.pal.dim : "gray"
        t: d.t; q: d.q; gone: d.lv ? d.lv.gone : 0; typed: d.pass.length; phase: d.phase
        ax: col.x + col.width / 2; ay: col.y + avaBox.y + avaBox.height / 2; ar: avaBox.width / 2
        hasMusic: d.music; title: d.music ? d.lv.player.title : ""; artist: d.music ? d.lv.player.artist : ""; art: d.music ? d.lv.player.art : ""; playing: d.music && d.lv.player.playing; frac: d.music ? d.lv.player.frac : 0
        words: song.at(0); words2: song.at(1)
        onAct: function(w) { const p = d.lv.player; if (w === "prev") p.prev(); else if (w === "next") p.next(); else p.toggle() }
        items: d.scene === "recap" ? d.news : []
        head: Tr.t("Since you left"); quiet: Tr.t("Nothing new. All quiet."); note: d.away
        soft: Component { Item {
            property string src: ""
            Image { id: sim; anchors.fill: parent; visible: false; source: parent.src; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false; sourceSize.width: 480 }
            MultiEffect { anchors.fill: parent; source: sim; visible: sim.status === Image.Ready; autoPaddingEnabled: false; blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 1.1; saturation: 0.1 }
        } }
    }
    Timer { id: still; property bool over: false; interval: 60000; running: d.scene !== "" && !over; onTriggered: over = true }
    // Stage: the words of the song, when you have them on (Settings; rice-lyrics)
    QtObject {
        id: song
        property var lines: []
        property real pos: d.music ? d.lv.player.pos : 0
        readonly property string want: d.scene === "stage" && d.music ? d.lv.player.artist + "|" + d.lv.player.title : ""
        onWantChanged: { lines = []; ask.restart() }
        readonly property int cur: { let k = -1; for (let i = 0; i < lines.length; i++) { if (lines[i][0] <= pos + 0.6) k = i; else break } return k }
        function at(n) { const i = cur + n; return i >= 0 && i < lines.length ? String(lines[i][1] || "") : "" }
        property Timer ask: Timer { interval: 600; onTriggered: if (song.want !== "") { const p = d.lv.player; song.get.running = false; song.get.command = [Quickshell.env("HOME") + "/.local/bin/rice-lyrics", p.artist, p.title, p.album, String(Math.round(p.length))]; song.get.running = true } }
        property Process get: Process { stdout: StdioCollector { onStreamFinished: { try { song.lines = JSON.parse(text).synced || [] } catch (e) { song.lines = [] } } } }
    }
    // Recap: what happened since the screen was locked. Which apps wrote and how often, never what
    property real batt0: -1
    readonly property real batt: lv && lv.hasBatt ? lv.battPct : -1
    onBattChanged: if (batt0 < 0 && batt >= 0) batt0 = batt
    readonly property string away: {
        if (!lv || !root) return ""
        const m = Math.floor((lv.now.getTime() - root.lockedAt) / 60000)
        return m < 1 ? Tr.t("Locked just now") : m < 60 ? Tr.t("Locked for %1 min").replace("%1", m) : Tr.t("Locked for %1 h %2 min").replace("%1", Math.floor(m / 60)).replace("%2", m % 60)
    }
    readonly property var news: {
        const o = []
        if (!lv) return o
        if (lv.v("notifications", true) !== false) for (const a of lv.napps.slice(0, 3)) o.push({ icon: "bell", img: a.icon ? "file://" + a.icon : "", title: a.app, sub: Tr.t("Notifications"), n: String(a.n) })
        const w = lv.weather.split("  ")
        if (w.length > 1) o.push({ icon: "cloud", title: w[w.length - 1], sub: Tr.t(w[w.length - 2].trim()) })
        if (batt >= 0) { const a = Math.round(batt * 100), b = Math.round(batt0 * 100); o.push({ icon: "battery", title: a + "%", sub: a === b ? Tr.t("Battery") : Tr.t("Battery, it was %1%").replace("%1", b) }) }
        if (music) o.push({ icon: "music", title: lv.player.title, sub: lv.player.artist })
        return o
    }
    LockFace {
        id: face
        bare: d.scene !== ""
        sided: ["atom", "orbit", "horizon"].indexOf(d.scene) >= 0
        anchors.fill: parent
        pal: d.pal
        cfg: d.lv ? d.lv.cfg : ({})
        wall: d.lv ? d.lv.v("wall", "") : ""
        shot: d.lv ? d.lv.v("shot", "") : ""
        cut: d.lv && d.lv.v("depth", true) !== false ? d.lv.v("cut", "") : ""
        hh: d.lv ? d.lv.hh : "10"; mm: d.lv ? d.lv.mm : "22"
        dateText: d.lv ? d.lv.dateText : ""
        weather: d.lv ? d.lv.weather : ""
        player: d.lv && d.lv.first ? d.lv.player : null
        napps: d.lv ? d.lv.napps : []
        user: d.lv ? d.lv.userName : ""
        faceSrc: d.lv && d.lv.v("has_face", false) ? "file://" + Quickshell.env("HOME") + "/.face" : ""
        hasBatt: d.lv ? d.lv.hasBatt : false; battPct: d.lv ? d.lv.battPct : 1
        t: d.t
        q: d.q
        frostWanted: d.frostWanted
        gone: d.lv ? d.lv.gone : 0
        Behavior on mx { SmoothedAnimation { velocity: -1; duration: 500 } }
        Behavior on my { SmoothedAnimation { velocity: -1; duration: 500 } }
        onLogin: d.enter()
        onPower: function(kind) { if (d.lv && !d.lv.isPreview) Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-sys", kind]) }
    }

    // V9.1.7: your widgets, over the picture and under the password. Loaded on its own: should it fail, the lock works without them
    readonly property var cfg: lv ? lv.cfg : ({})
    readonly property bool some: { const w = cfg.widgets || {}; for (const k in w) if (w[k] && w[k].enabled === true) return true; return false }
    Loader {
        id: wl
        anchors.fill: parent
        active: d.some && d.scene === "" && !!d.lv && d.lv.first
        source: active ? "LockWidgets.qml" : ""
        opacity: (1 - d.q) * (1 - (d.lv ? d.lv.gone : 0)); visible: opacity > 0.01
        transform: Translate { y: -50 * d.k * d.q }
        onStatusChanged: if (status === Loader.Error) console.warn("[lock] the widgets did not load; the lock screen goes on without them")
        onLoaded: {
            const o = d.cfg.wlook || {}
            Look.locked = true; Look.widgetAlpha = o.alpha !== undefined ? o.alpha : 1; Look.adapt = o.adapt !== false; Look.blur = o.blur !== false
            item.conf = Qt.binding(function() { return d.cfg.widgets || ({}) }); item.base = Qt.binding(function() { return d.cfg.wbase || [0, 0] })
            item.wall = Qt.binding(function() { return d.lv ? d.lv.v("wall", "") : "" }); item.soft = Qt.binding(function() { return face.frost })
            item.t = Qt.binding(function() { return d.t }); item.live = Qt.binding(function() { return wl.visible })
            d.wantFrost()
        }
    }
    Connections {
        target: wl.item
        function onGlassOnChanged() { d.wantFrost() }
    }
    // the soft picture: a small copy, blurred once, that fades in over the sharp one
    // V9.7.2: only read while the password view is there, not from the moment the lock screen opens
    Image { id: small; anchors.fill: parent; visible: false; source: d.q > 0.01 && d.scene === "" && d.lv && d.lv.v("wall", "") !== "" ? "file://" + d.lv.v("wall", "") : ""
        fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false; sourceSize.width: 480 }
    MultiEffect {
        anchors.fill: parent; source: small; visible: d.q > 0 && small.status === Image.Ready
        blurEnabled: true; blur: 1; blurMax: 64; blurMultiplier: 1.2; brightness: -0.12; saturation: 0.1
        opacity: d.q; scale: 1.06 + 0.05 * d.q
    }
    Rectangle { anchors.fill: parent; color: "black"; opacity: d.scene === "" ? 0.28 * d.q : 0 }

    Item {
        id: lg
        anchors.fill: parent
        visible: d.q > 0
        opacity: (1 - (d.lv ? d.lv.gone : 0))
        scale: 1 + 0.06 * (d.lv ? d.lv.gone : 0)
        function part(a, b) { return Math.max(0, Math.min(1, (d.q - a) / (b - a))) }
        Column {
            id: col
            x: Math.round(parent.width * (d.scene !== "" ? sc.loginX : 0.5) - width / 2)
            y: Math.round((parent.height - height) / 2 - 20 * d.k)
            spacing: Math.round(18 * d.k)
            // the time stays, small
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Math.round(14 * d.k)
                opacity: d.scene !== "" && sc.keeps ? 0 : lg.part(0, 0.7)
                Digits { anchors.verticalCenter: parent.verticalCenter; text: d.lv ? d.lv.hh + d.lv.mm : "1022"; look: d.lv ? (d.lv.v("d_look", "line") === "glass" ? "bubble" : d.lv.v("d_look", "line")) : "line"; size: Math.round(40 * d.k); tall: 1.8; points: 30
                    colA: d.pal ? d.pal.primary : "white"; colB: "white" }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(5 * d.k); height: width; radius: width / 2; color: d.pal ? d.pal.dim : "gray" }
                Text { anchors.verticalCenter: parent.verticalCenter; text: d.lv ? d.lv.dateText : ""; color: "white"; font.family: Fonts.main; font.pixelSize: Math.round(19 * d.k); font.weight: Font.Medium }
            }
            // (room for what a scene draws round your picture)
            readonly property bool hugs: d.scene !== "" && sc.hugs
            Item { width: 1; height: Math.round((col.hugs ? 46 : 14) * d.k) }
            // you, in your shape: it bumps with every key and turns while the password is checked
            Item {
                id: avaBox
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.round(132 * d.k); height: width
                property real b: 0
                SequentialAnimation { id: bump; NumberAnimation { target: ava; property: "b"; to: 1; duration: 60 } NumberAnimation { target: ava; property: "b"; to: 0; duration: 320; easing.type: Easing.OutBack } }
                Item {
                    id: ava
                    property real b: 0
                    anchors.fill: parent
                    scale: (0.7 + 0.3 * lg.part(0.1, 1)) * (1 + 0.045 * b)
                    opacity: lg.part(0.1, 0.8)
                    Blob { id: halo; visible: d.scene === "" || !sc.hugs; anchors.centerIn: parent; width: parent.width * 1.14; height: width; kind: Look.shape
                        color: d.phase === "wrong" ? "#ff8a80" : (d.pal ? d.pal.primary : "white"); opacity: d.phase === "checking" || d.phase === "wrong" || d.phase === "done" ? 1 : 0.35
                        Behavior on opacity { NumberAnimation { duration: 240 } } Behavior on color { ColorAnimation { duration: 220 } }
                        RotationAnimator on rotation { from: 0; to: 360; duration: 2600; loops: Animation.Infinite; running: d.phase === "checking" } }
                    ShapeImage { anchors.fill: parent; kind: Look.shape; source: face.faceSrc; empty: d.pal ? d.pal.container : "#333"; fallbackIcon: "person"; fallbackColor: d.pal ? d.pal.inkContainer : "white" }
                }
            }
            Item { visible: col.hugs; width: 1; height: Math.round(34 * d.k) }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: d.lv ? d.lv.greet : ""; visible: text !== "" && d.lv.v("greeting", true) !== false; color: "white"; opacity: lg.part(0.2, 0.9)
                font.family: Fonts.main; font.pixelSize: Math.round(25 * d.k); font.weight: Font.DemiBold }
            // the field: it starts as a circle and opens to both sides
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.round(400 * d.k); height: Math.round(64 * d.k)
                property real shake: 0
                id: fieldBox
                transform: Translate { x: fieldBox.shake; y: (1 - lg.part(0.2, 1)) * 40 * d.k }
                SequentialAnimation { id: shakeA
                    NumberAnimation { target: fieldBox; property: "shake"; to: -16; duration: 50 }
                    NumberAnimation { target: fieldBox; property: "shake"; to: 13; duration: 70 }
                    NumberAnimation { target: fieldBox; property: "shake"; to: -8; duration: 70 }
                    NumberAnimation { target: fieldBox; property: "shake"; to: 4; duration: 60 }
                    NumberAnimation { target: fieldBox; property: "shake"; to: 0; duration: 60 } }
                Rectangle {
                    id: field
                    anchors.centerIn: parent
                    height: parent.height
                    // done: it closes again into the round button
                    property real open: d.phase === "done" ? 0 : lg.part(0.25, 1)
                    Behavior on open { enabled: d.phase === "done"; NumberAnimation { duration: 260; easing.type: Easing.InCubic } }
                    width: height + (parent.width - height) * open
                    radius: d.sq ? 0 : height / 2
                    opacity: lg.part(0.15, 0.6)
                    clip: true
                    color: d.phase === "wrong" ? Qt.rgba(1, 0.42, 0.42, 0.26) : (d.pal ? Qt.rgba(d.pal.surface.r, d.pal.surface.g, d.pal.surface.b, 0.52) : "#222")
                    Behavior on color { ColorAnimation { duration: 200 } }
                    // what you typed: a different shape for every letter, in a line that stays in the middle
                    Row {
                        id: dots
                        spacing: Math.round(8 * d.k)
                        anchors.verticalCenter: parent.verticalCenter
                        readonly property int most: Math.floor((fieldBox.width - 110 * d.k) / (28 * d.k))
                        x: Math.round((fieldBox.width - go.width - width) / 2)
                        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
                        Repeater {
                            model: Math.max(0, Math.min(d.pass.length, dots.most))
                            delegate: Item {
                                id: dot
                                required property int index
                                width: Math.round(20 * d.k); height: width
                                property real p: 0
                                Component.onCompleted: p = 1
                                Behavior on p { NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 2.2 } }
                                readonly property real bob: d.phase === "checking" ? Math.sin(2 * Math.PI * (field.rip - index * 0.1)) : 0
                                Blob { anchors.fill: parent; kind: ["cookie6", "clover", "verysunny", "pentagon", "heart", "flower", "circle", "puffy"][dot.index % 8]
                                    color: dot.index % 3 === 1 ? "white" : (d.pal ? d.pal.primary : "white"); scale: 0.1 + 0.9 * dot.p; rotation: (1 - dot.p) * -140
                                    transform: Translate { y: -5 * d.k * Math.max(0, dot.bob) } }
                            }
                        }
                    }
                    property real rip: 0
                    NumberAnimation on rip { from: 0; to: 1; duration: 1000; loops: Animation.Infinite; running: d.phase === "checking" }
                    Text { anchors.verticalCenter: parent.verticalCenter; x: Math.round((fieldBox.width - go.width - width) / 2); visible: d.pass === "" && d.phase !== "done"; opacity: lg.part(0.7, 1)
                        text: d.lv ? d.lv.hint() : ""; color: d.pal ? d.pal.dim : "gray"; font.family: Fonts.main; font.pixelSize: Math.round(16 * d.k) }
                    Rectangle {
                        id: go
                        anchors.right: parent.right; anchors.rightMargin: Math.round(7 * d.k); anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(50 * d.k); height: width; radius: d.sq ? 0 : (d.pass !== "" || d.phase === "done" ? width / 2 : Math.round(17 * d.k))
                        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                        color: d.phase === "wrong" ? "#ff8a80" : (d.pass !== "" || d.phase === "done" ? (d.pal ? d.pal.primary : "white") : (d.pal ? d.pal.card : "#333"))
                        Behavior on color { ColorAnimation { duration: 200 } }
                        MIcon { anchors.centerIn: parent; size: Math.round(24 * d.k); name: d.phase === "done" ? "lock_open" : (d.pass !== "" ? "arrow_forward" : "lock"); glyph: ""
                            color: d.pass !== "" || d.phase === "done" || d.phase === "wrong" ? (d.pal ? d.pal.inkPrimary : "black") : (d.pal ? d.pal.fg : "white") }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (d.root) d.root.submit() }
                    }
                }
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; opacity: lg.part(0.7, 1) * (msg ? 1 : 0.6)
                readonly property bool msg: !!d.root && d.root.msg !== "" && d.phase !== "checking"
                text: msg ? d.root.msg : Tr.t("Esc goes back"); color: msg ? "#ff8a80" : "white"; font.family: Fonts.main; font.pixelSize: Math.round(14 * d.k) }
        }
    }
}
