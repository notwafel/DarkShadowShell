import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Shapes

// V10, the "Dynamic" lock screen: what plays at the left (the cover in a cookie with the song as a ring round it, its name, the buttons),
// the hours over the minutes at the right, and one quiet row along the bottom: the weather, the network and the keyboard on one side,
// the power buttons, you and the password on the other. Nothing plays: a greeting, your picture and the battery as the ring.
Item {
    id: gl
    property var lv: null
    property var pal: null
    readonly property var root: lv ? lv.root : null
    readonly property real gone: lv ? lv.gone : 0
    function stg(i) { return lv ? lv.stg(i) : 1 }
    readonly property real k: Math.max(0.6, Math.min(1.5, Math.min(height / 1080, width / 1700)))
    readonly property bool wide: width >= 1000 && width > height
    readonly property bool first: lv ? lv.first : true
    readonly property color acc: pal ? pal.primary : "#9ec9bd"
    readonly property color ink: pal ? pal.inkPrimary : "#10201c"
    readonly property color fg: pal ? pal.fg : "white"
    readonly property color dim: pal ? pal.dim : "#aaa"
    readonly property color cont: pal ? pal.container : "#2c3a36"
    readonly property color inkCont: pal ? pal.inkContainer : "#d0e8e0"
    readonly property color surf: pal ? Qt.alpha(pal.surface, 0.62) : Qt.rgba(0.1, 0.1, 0.11, 0.7)
    readonly property var pl: lv ? lv.player : null
    readonly property bool music: !!lv && lv.v("media", true) !== false && first && !!pl && pl.has
    readonly property real r: LockCtx.sq ? 0 : LockCtx.rk * 1
    function shown(n) { return !!lv && lv.v(n, true) !== false }
    function px(n) { return Math.round(n * k) }
    // V10.01: your widgets stand where you put them, and everything here keeps clear of them: each part goes to the nearest free
    // place. A part that finds none stays where it belongs.
    property var taken: []
    function free(x, y, w, h, l) { const m = px(14); for (const r of l) if (x < r.x + r.w + m && x + w > r.x - m && y < r.y + r.h + m && y + h > r.y - m) return false; return true }
    function near(x0, y0, w, h, l, box) {
        if (taken.length === 0 || free(x0, y0, w, h, l)) return { x: x0, y: y0, w: w, h: h }
        const st = Math.max(8, px(24)); let b = null, bd = 1e9
        for (let y = y0 - Math.floor((y0 - box.y) / st) * st; y + h <= box.y + box.h; y += st)
            for (let x = x0 - Math.floor((x0 - box.x) / st) * st; x + w <= box.x + box.w; x += st) {
                // (sideways costs less than up and down: the rows stay rows)
                const d = Math.abs(x - x0) + 2.2 * Math.abs(y - y0); if (d < bd && free(x, y, w, h, l)) { bd = d; b = { x: x, y: y, w: w, h: h } } }
        return b || { x: x0, y: y0, w: w, h: h }
    }
    readonly property var spots: {
        const W = width, H = height, e = px(40), all = { x: e, y: e, w: W - 2 * e, h: H - 2 * e }
        const rw = px(330) + (shown("avatar") ? px(56) + px(12) : 0) + (shown("power") ? 3 * px(48) + 2 * px(10) + px(20) + px(12) : 0)
        const row = near(W - px(70) - rw, H - px(62) - px(60), rw, px(60), taken, all), l = taken.concat([row])
        const facts = near(px(60), Math.round(row.y + row.h / 2 - px(20)), Math.max(px(120), info.width), px(40), l, all); l.push(facts)
        const cw = px(290), time = near(W - px(150) - cw, Math.round(H * 0.46 - clock.height / 2), cw, clock.height, l, all); l.push(time)
        const dw = px(390), tw = first ? px(64) + px(300) : 0, disc = first ? near(px(115), Math.round(H * 0.46 - dw / 2), dw + tw, dw, l, all) : null
        // the words reach as far as nothing stands in their way
        let to = W - px(40)
        if (disc) for (const r of l) if (r.x >= disc.x + dw + px(64) && r.y < disc.y + dw && r.y + r.h > disc.y) to = Math.min(to, r.x - px(60))
        return { row: row, facts: facts, time: time, disc: disc, to: to }
    }

    // the color of your wallpaper over it, darker towards the bottom, where the small words are
    Rectangle { anchors.fill: parent; opacity: gl.stg(0) * (1 - gl.gone)
        gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(gl.pal ? gl.pal.surface : "black", 0.3) } GradientStop { position: 0.55; color: Qt.alpha(gl.pal ? gl.pal.surface : "black", 0.38) } GradientStop { position: 1; color: Qt.alpha(gl.pal ? gl.pal.surface : "black", 0.66) } } }

    // ---------- at the left: the song, or you ----------
    Item {
        id: disc
        width: gl.px(390); height: width
        x: gl.wide ? (gl.spots.disc ? gl.spots.disc.x : gl.px(115)) : Math.round((gl.width - width) / 2)
        y: gl.wide ? (gl.spots.disc ? gl.spots.disc.y : Math.round(gl.height * 0.46 - height / 2)) : Math.round(gl.height * 0.1)
        visible: gl.first
        opacity: gl.stg(1) * (1 - gl.gone)
        scale: 0.86 + 0.14 * gl.stg(1)
        transform: Translate { x: -(1 - gl.stg(1)) * 70 - gl.gone * 110 }
        readonly property real val: gl.music ? gl.pl.frac : gl.lv && gl.lv.hasBatt ? gl.lv.battPct : 0
        property real sv: val
        Behavior on sv { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
        Shape {
            anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeWidth: gl.px(7); strokeColor: Qt.alpha(gl.fg, 0.14); fillColor: "transparent"
                PathAngleArc { centerX: disc.width / 2; centerY: disc.height / 2; radiusX: disc.width / 2 - gl.px(5); radiusY: radiusX; startAngle: 0; sweepAngle: 360 } }
            ShapePath { strokeWidth: gl.px(8); strokeColor: gl.acc; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: disc.width / 2; centerY: disc.height / 2; radiusX: disc.width / 2 - gl.px(5); radiusY: radiusX; startAngle: -90; sweepAngle: Math.max(0.5, 360 * Math.max(0, Math.min(1, disc.sv))) } }
        }
        ShapeImage {
            id: cover
            anchors.centerIn: parent; width: parent.width - gl.px(46); height: width
            kind: "cookie"; source: gl.music ? gl.pl.art : gl.lv && gl.lv.v("has_face", false) ? "file://" + Quickshell.env("HOME") + "/.face" : ""
            empty: gl.cont; fallbackIcon: gl.music ? "music_note" : "person"; fallbackColor: gl.inkCont
        }
    }
    Column {
        id: words
        x: gl.wide ? disc.x + (gl.first ? disc.width + gl.px(64) : 0) : 32
        width: gl.wide ? Math.max(200, gl.spots.to - x) : gl.width - 64
        y: gl.wide ? Math.round(disc.y + disc.height / 2 - height / 2) : disc.y + disc.height + gl.px(30)
        spacing: gl.px(6)
        visible: gl.first
        opacity: gl.stg(2) * (1 - gl.gone)
        transform: Translate { x: (1 - gl.stg(2)) * 50 - gl.gone * 60 }
        Text { text: gl.music ? (Tr.t("Now playing") + (gl.pl.p && gl.pl.p.identity ? "  ·  " + gl.pl.p.identity : "")).toUpperCase() : gl.lv ? gl.lv.dateText.toUpperCase() : ""
            width: parent.width; elide: Text.ElideRight; color: gl.acc; font.family: Fonts.main; font.pixelSize: gl.px(15); font.weight: Font.Bold; font.letterSpacing: gl.px(2) }
        Text { width: parent.width; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap
            text: gl.music ? gl.pl.title : gl.shown("greeting") && gl.lv && gl.lv.greet !== "" ? gl.lv.greet : gl.lv ? gl.lv.userName : ""
            color: gl.fg; font.family: Fonts.main; font.pixelSize: gl.px(text.length > 26 ? 48 : 68); font.weight: Font.DemiBold }
        Text { visible: text !== ""; width: parent.width; elide: Text.ElideRight
            text: gl.music ? gl.pl.artist : gl.lv && gl.lv.hasBatt ? Tr.t("Battery") + "  " + Math.round(gl.lv.battPct * 100) + "%" : ""
            color: gl.fg; opacity: 0.8; font.family: Fonts.main; font.pixelSize: gl.px(24); font.weight: Font.Medium }
        Text { visible: gl.music && gl.pl.length > 0; text: gl.music ? gl.pl.clock(gl.pl.pos) + "  /  " + gl.pl.clock(gl.pl.length) : ""; color: gl.dim; font.family: Fonts.numbers; font.pixelSize: gl.px(15) }
        Item { width: 1; height: gl.px(14) }
        Row {
            visible: gl.music; spacing: gl.px(18)
            Round { anchors.verticalCenter: parent.verticalCenter; icon: "skip_previous"; onHit: gl.pl.prev() }
            Item { width: gl.px(104); height: width; anchors.verticalCenter: parent.verticalCenter
                Blob { anchors.fill: parent; kind: gl.music && gl.pl.playing ? "cookie" : "circle"; color: gl.acc; scale: ppm.pressed ? 0.9 : ppm.containsMouse ? 1.05 : 1
                    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                    RotationAnimator on rotation { from: 0; to: 360; duration: 24000; loops: Animation.Infinite; running: gl.visible && gl.music && gl.pl.playing } }
                MIcon { anchors.centerIn: parent; size: gl.px(40); filled: true; name: gl.music && gl.pl.playing ? "pause" : "play_arrow"; glyph: ""; color: gl.ink }
                MouseArea { id: ppm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: gl.pl.toggle() } }
            Round { anchors.verticalCenter: parent.verticalCenter; icon: "skip_next"; onHit: gl.pl.next() }
        }
        Item { visible: nrow.visible; width: 1; height: gl.px(10) }
        // who wrote while you were away: the apps, never what they say
        Row {
            id: nrow
            readonly property int total: gl.lv ? (parseInt(gl.lv.notifs) || 0) : 0
            visible: gl.shown("notifications") && total > 0; spacing: gl.px(8)
            Repeater { model: gl.lv ? gl.lv.napps.slice(0, 5) : []
                delegate: Item { required property var modelData; width: gl.px(42); height: width
                    Rectangle { anchors.fill: parent; radius: width / 2 * gl.r; color: gl.surf }
                    Image { id: aic; anchors.centerIn: parent; width: gl.px(24); height: width; source: modelData.icon ? "file://" + modelData.icon : ""; sourceSize.width: 48; sourceSize.height: 48; asynchronous: true }
                    Text { visible: aic.status !== Image.Ready; anchors.centerIn: parent; text: String(modelData.app || "?").charAt(0).toUpperCase(); color: gl.fg; font.family: Fonts.main; font.pixelSize: gl.px(17); font.weight: Font.Bold } } }
            Text { anchors.verticalCenter: parent.verticalCenter; text: nrow.total + (nrow.total === 1 ? Tr.t(" notification") : Tr.t(" notifications")); color: gl.fg; opacity: 0.85; font.family: Fonts.main; font.pixelSize: gl.px(15); font.weight: Font.Medium }
        }
    }

    // ---------- at the right: the time ----------
    Item {
        id: clock
        readonly property real dp: gl.px(190)
        width: Math.max(h1.width, m1.width); height: h1.height + m1.height + day.height
        x: gl.wide ? Math.round(gl.spots.time.x + gl.spots.time.w - width) : Math.round((gl.width - width) / 2)
        y: gl.wide ? gl.spots.time.y : Math.round(gl.height * 0.6)
        opacity: gl.stg(2) * (1 - gl.gone)
        transform: Translate { x: (1 - gl.stg(2)) * 70 + gl.gone * 110 }
        Row { id: h1; anchors.horizontalCenter: parent.horizontalCenter
            Repeater { model: gl.lv ? gl.lv.hh.length : 0; Roll { required property int index; text: gl.lv.hh.charAt(index); color: gl.fg; idx: index } } }
        Row { id: m1; anchors.horizontalCenter: parent.horizontalCenter; y: h1.height
            Repeater { model: 2; Roll { required property int index; text: gl.lv ? gl.lv.mm.charAt(index) : ""; color: gl.acc; idx: 2 + index } } }
        Text { visible: !!gl.lv && !gl.lv.h24; anchors.left: m1.right; anchors.leftMargin: gl.px(10); anchors.bottom: m1.bottom; anchors.bottomMargin: gl.px(26); text: gl.lv && gl.lv.now.getHours() < 12 ? "AM" : "PM"; color: gl.dim; font.family: Fonts.main; font.pixelSize: gl.px(30); font.weight: Font.Medium }
        Text { id: day; anchors.horizontalCenter: parent.horizontalCenter; y: m1.y + m1.height + gl.px(6); visible: gl.shown("date"); text: gl.lv ? gl.lv.dateText : ""; color: gl.fg; font.family: Fonts.main; font.pixelSize: gl.px(22); font.weight: Font.DemiBold }
    }

    // ---------- along the bottom ----------
    property string net: ""
    property string lay: ""
    Process { running: true; command: ["bash", "-c", "n=$(nmcli -t -f TYPE,STATE,CONNECTION dev 2>/dev/null | grep ':connected:' | grep -v '^loopback\\|^bridge\\|^tun' | head -1); echo \"${n%%:*}|${n##*:}\"; \"$HOME/.local/bin/rice-wm\" kbd 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { const l = text.split("\n"); gl.net = (l[0] || "").trim(); try { gl.lay = String(JSON.parse(l[1] || "{}").active || "") } catch (e) { } } } }
    Row {
        id: info
        x: gl.spots.facts.x; y: Math.round(gl.spots.facts.y + (gl.spots.facts.h - height) / 2)
        spacing: gl.px(26); visible: gl.wide
        opacity: gl.stg(4) * (1 - gl.gone)
        transform: Translate { y: (1 - gl.stg(4)) * 30 }
        Word { visible: gl.lv && gl.lv.v("weather", false) === true && gl.lv.weather !== ""; glyph: gl.lv ? gl.lv.wGlyph(gl.lv.weather) : ""; text: gl.lv ? gl.lv.weather : "" }
        Word { readonly property var p: gl.net.split("|"); visible: p.length > 1 && p[0] !== ""; icon: p[0] === "wifi" ? "wifi" : "lan"; text: p[0] === "ethernet" ? Tr.t("Cable") : p.length > 1 ? p[1] : "" }
        Word { visible: gl.lay !== ""; icon: "keyboard"; text: gl.lay.slice(0, 2).toUpperCase() }
        Word { visible: gl.music && !!gl.lv && gl.lv.hasBatt; icon: "battery_full"; text: gl.lv ? Math.round(gl.lv.battPct * 100) + "%" : "" }
    }
    Row {
        id: you
        x: gl.wide ? gl.spots.row.x + gl.spots.row.w - width : Math.round((gl.width - width) / 2); y: gl.wide ? Math.round(gl.spots.row.y + (gl.spots.row.h - height) / 2) : gl.height - gl.px(62) - height
        spacing: gl.px(12)
        opacity: gl.stg(4) * (1 - gl.gone)
        transform: Translate { y: (1 - gl.stg(4)) * 40 + gl.gone * 60 }
        Row {
            id: pwr
            visible: gl.shown("power") && gl.wide
            anchors.verticalCenter: parent.verticalCenter; spacing: gl.px(10); rightPadding: gl.px(20)
            property string armed: ""
            Timer { id: disarm; interval: 3000; onTriggered: pwr.armed = "" }
            function act(k, cmd) {
                if (k !== "suspend" && armed !== k) { armed = k; disarm.restart(); return }
                armed = ""
                if (gl.lv && !gl.lv.isPreview) Quickshell.execDetached(["bash", "-c", cmd])
            }
            PBtn { k: "suspend"; icon: "bedtime"; label: Tr.t("Sleep"); onHit: pwr.act(k, "\"$HOME/.local/bin/rice-sys\" suspend") }
            PBtn { k: "reboot"; icon: "restart_alt"; label: Tr.t("Restart"); onHit: pwr.act(k, "\"$HOME/.local/bin/rice-sys\" reboot") }
            PBtn { k: "poweroff"; icon: "power_settings_new"; label: Tr.t("Shut down"); red: true; onHit: pwr.act(k, "\"$HOME/.local/bin/rice-sys\" poweroff") }
        }
        ShapeImage {
            visible: gl.shown("avatar"); width: gl.px(56); height: width; anchors.verticalCenter: parent.verticalCenter; kind: Look.shape
            source: gl.lv && gl.lv.v("has_face", false) ? "file://" + Quickshell.env("HOME") + "/.face" : ""
            empty: gl.cont; fallbackIcon: "person"; fallbackColor: gl.inkCont
        }
        // the password: a pill, and what you type comes in as shapes
        Rectangle {
            id: pass
            readonly property bool wrong: !!gl.root && gl.root.phase === "wrong"
            readonly property bool checking: !!gl.root && gl.root.phase === "checking"
            readonly property bool done: !!gl.root && gl.root.phase === "done"
            readonly property bool typed: !!gl.root && gl.root.pass !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: gl.px(330); height: gl.px(60); radius: height / 2 * gl.r
            color: wrong ? Qt.rgba(1, 0.42, 0.42, 0.24) : gl.surf
            Behavior on color { ColorAnimation { duration: 200 } }
            border.width: 2; border.color: wrong ? "#ff8a80" : typed ? gl.acc : Qt.alpha(gl.fg, 0.1)
            Behavior on border.color { ColorAnimation { duration: 200 } }
            property real shake: 0
            transform: Translate { x: pass.shake }
            SequentialAnimation { id: shakeA
                NumberAnimation { target: pass; property: "shake"; to: -16; duration: 45 } NumberAnimation { target: pass; property: "shake"; to: 14; duration: 65 }
                NumberAnimation { target: pass; property: "shake"; to: -9; duration: 65 } NumberAnimation { target: pass; property: "shake"; to: 5; duration: 55 } NumberAnimation { target: pass; property: "shake"; to: 0; duration: 55 } }
            onWrongChanged: if (wrong) shakeA.restart()
            MIcon { id: lk; x: gl.px(20); anchors.verticalCenter: parent.verticalCenter; size: gl.px(22); filled: true; name: pass.done ? "lock_open" : "lock"; glyph: ""; color: pass.wrong ? "#ffb4ab" : pass.typed ? gl.acc : gl.dim }
            property real ripple: 0
            NumberAnimation on ripple { from: 0; to: 1; duration: 1000; loops: Animation.Infinite; running: pass.checking }
            Row {
                anchors.left: lk.right; anchors.leftMargin: gl.px(12); anchors.verticalCenter: parent.verticalCenter; spacing: gl.px(6)
                Repeater {
                    model: gl.root ? Math.max(0, Math.min(gl.root.pass.length, Math.floor((pass.width - gl.px(130)) / gl.px(20)))) : 0
                    delegate: Item {
                        id: dot
                        required property int index
                        width: gl.px(14); height: width
                        property real p: 0
                        Component.onCompleted: popA.start()
                        NumberAnimation { id: popA; target: dot; property: "p"; from: 0; to: 1; duration: 420; easing.type: Easing.OutBack }
                        readonly property real bob: pass.checking ? Math.sin(2 * Math.PI * (pass.ripple - dot.index * 0.1)) : 0
                        Blob { anchors.fill: parent; kind: ["cookie", "circle", "flower", "circle"][dot.index % 4]; color: pass.wrong ? "#ff8a80" : gl.fg; scale: dot.p; transform: Translate { y: -4 * Math.max(0, dot.bob) } }
                    }
                }
            }
            Text { anchors.left: lk.right; anchors.leftMargin: gl.px(12); anchors.verticalCenter: parent.verticalCenter; width: pass.width - gl.px(120); elide: Text.ElideRight
                visible: !pass.typed; text: pass.wrong && gl.root && gl.root.msg !== "" ? gl.root.msg : (gl.lv ? gl.lv.hint() : "")
                color: pass.wrong || (gl.lv && gl.lv.fpState === "wrong") ? "#ffb4ab" : gl.dim; font.family: Fonts.main; font.pixelSize: gl.px(16); font.weight: Font.Medium }
            Item { anchors.right: parent.right; anchors.rightMargin: gl.px(8); anchors.verticalCenter: parent.verticalCenter; width: gl.px(44); height: width
                Rectangle { anchors.fill: parent; radius: width / 2 * gl.r; color: pass.typed ? gl.acc : Qt.alpha(gl.fg, 0.12); scale: gm.pressed ? 0.9 : 1; Behavior on scale { NumberAnimation { duration: 120 } } Behavior on color { ColorAnimation { duration: 200 } } }
                MIcon { anchors.centerIn: parent; size: gl.px(22); name: gl.lv && gl.lv.fpShown && !pass.typed ? "fingerprint" : pass.checking ? "progress_activity" : "arrow_forward"; glyph: ""; color: pass.typed ? gl.ink : gl.dim
                    RotationAnimator on rotation { from: 0; to: 360; duration: 900; loops: Animation.Infinite; running: pass.checking } }
                MouseArea { id: gm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (gl.root && pass.typed) gl.root.submit() } }
        }
    }

    // ---------- parts ----------
    component Word: Row {
        property string icon: ""
        property string glyph: ""
        property string text: ""
        spacing: gl.px(8)
        MIcon { visible: parent.icon !== ""; anchors.verticalCenter: parent.verticalCenter; size: gl.px(20); name: parent.icon; glyph: ""; color: gl.acc }
        Text { visible: parent.glyph !== ""; anchors.verticalCenter: parent.verticalCenter; text: parent.glyph; color: gl.acc; font.family: Fonts.icons; font.pixelSize: gl.px(20) }
        Text { anchors.verticalCenter: parent.verticalCenter; text: parent.text; color: gl.fg; font.family: Fonts.main; font.pixelSize: gl.px(16); font.weight: Font.DemiBold }
    }
    component Round: Item {
        id: rb
        property string icon: ""
        signal hit()
        width: gl.px(70); height: width
        Rectangle { anchors.fill: parent; radius: (rbm.pressed ? 0.3 : 0.5) * width * gl.r; color: Qt.alpha(gl.pal ? gl.pal.surface : "#111", rbm.containsMouse ? 0.9 : 0.6); Behavior on radius { NumberAnimation { duration: 200 } } Behavior on color { ColorAnimation { duration: 150 } } }
        MIcon { anchors.centerIn: parent; size: gl.px(30); filled: true; name: rb.icon; glyph: ""; color: gl.fg }
        MouseArea { id: rbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rb.hit() }
    }
    component PBtn: Item {
        id: pb
        property string k: ""
        property string icon: ""
        property string label: ""
        property bool red: false
        signal hit()
        readonly property bool armed: pwr.armed === k
        width: armed ? lab.implicitWidth + gl.px(58) : gl.px(48); height: gl.px(48)
        Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        Rectangle { anchors.fill: parent; radius: (pbm.pressed ? 0.3 : 0.5) * height * gl.r; color: pb.red ? Qt.rgba(1, 0.5, 0.45, pb.armed ? 0.9 : pbm.containsMouse ? 0.5 : 0.3) : pb.armed ? gl.acc : Qt.alpha(gl.pal ? gl.pal.surface : "#111", pbm.containsMouse ? 0.9 : 0.6)
            Behavior on radius { NumberAnimation { duration: 180 } } Behavior on color { ColorAnimation { duration: 150 } } }
        Row { anchors.centerIn: parent; spacing: gl.px(8)
            MIcon { anchors.verticalCenter: parent.verticalCenter; size: gl.px(21); name: pb.icon; glyph: ""; color: pb.red ? (pb.armed ? "#3b0a0a" : "#ffdad6") : pb.armed ? gl.ink : gl.fg }
            Text { id: lab; visible: pb.armed; anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Again: ") + pb.label.toLowerCase(); color: pb.red ? "#3b0a0a" : gl.ink; font.family: Fonts.main; font.pixelSize: gl.px(14); font.weight: Font.DemiBold } }
        MouseArea { id: pbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pb.hit() }
    }
    // one digit: when it changes the old one rolls up and away and the new one comes from below
    component Roll: Item {
        id: ro
        property string text: ""
        property color color: "white"
        property int idx: 0
        property string cur: ""
        property string old: ""
        property real p: 1
        width: Math.max(1, nowT.implicitWidth); height: Math.round(clock.dp * 0.9); clip: true
        onTextChanged: { if (cur === "") { cur = text; return } if (text === cur) return; old = cur; cur = text; rollA.restart() }
        Component.onCompleted: cur = text
        NumberAnimation { id: rollA; target: ro; property: "p"; from: 0; to: 1; duration: 700; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph }
        Text { id: nowT; height: ro.height; verticalAlignment: Text.AlignVCenter; text: ro.cur; color: ro.color; font.family: gl.lv ? gl.lv.clockFont : Fonts.numbers; font.pixelSize: clock.dp; font.weight: Font.DemiBold; y: (1 - ro.p) * ro.height * 0.9; opacity: ro.p }
        Text { visible: ro.p < 1; height: ro.height; verticalAlignment: Text.AlignVCenter; text: ro.old; color: ro.color; font: nowT.font; y: -ro.p * ro.height * 0.9; opacity: 1 - ro.p }
    }
}
