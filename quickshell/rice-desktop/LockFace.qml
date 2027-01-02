import Quickshell
import QtQuick
import QtQuick.Effects

// V8.10: the face of the Depth lock screen: your wallpaper, a big drawn clock that stands behind the person (or tree, or
// mountain) in it, the music and the apps with notifications at one side, your name and the power button at the bottom.
// The lock screen shows it (LockDepth.qml), and Edit mode shows the same thing as a live picture you can change.
Item {
    id: f
    property var cfg: ({})
    property var pal: null
    property string wall: ""
    property string shot: ""                  // the screen as it was (it fades into the wallpaper)
    property string cut: ""                   // "" = no depth
    property string hh: "10"
    property string mm: "22"
    property string dateText: ""
    property string weather: ""               // "Clear  4°C"
    property var player: null
    property var napps: []
    property string user: ""
    property string faceSrc: ""
    property bool hasBatt: false
    property real battPct: 1
    property real t: 1                        // in: 0..1
    property real q: 0                        // the password view: 0 not there .. 1
    property real gone: 0                     // out: 0..1
    property real mx: 0                       // the pointer, -1..1: the clock moves a little against it
    property real my: 0
    property bool edit: false                 // in Edit mode: nothing here takes the pointer
    // V9.8.0: a scene (Scene.qml) draws the picture and the time: only you and the power button stand here, and the side when there is room
    property bool bare: false
    property bool sided: true
    signal login()
    signal power(string kind)

    function v(k, d) { return cfg && cfg[k] !== undefined ? cfg[k] : d }
    function ease(x) { return 1 - Math.pow(1 - Math.max(0, Math.min(1, x)), 4) }
    function part(a, b) { return ease((t - a) / (b - a)) }
    readonly property real k: Math.max(0.3, Math.min(2.6, height / 1000))
    readonly property bool sq: Look.sq
    // for Edit mode: where the parts are
    readonly property bool ready: f.bare || f.wall === "" || wallImg.status === Image.Ready || wallImg.status === Image.Error
    readonly property alias clockItem: clockBox
    readonly property alias sideItem: side
    readonly property alias userItem: pill
    // the glass of the widgets (LockWidgets.qml)
    readonly property Item frost: frostImg.status === Image.Ready && !Look.flat ? frostSoft : null
    // V9.7.2: the small soft copy of the wallpaper is read only while something shows it (Frost cards, Glass digits);
    // a plain lock face over the sharp wallpaper reads none of it
    property bool frostWanted: false
    readonly property bool clockGlass: v("d_look", "line") === "glass"
    clip: true
    component Copy: Digits { layer.enabled: true; text: digits.text; look: digits.look; stack: digits.stack; size: digits.size; tall: digits.tall; draw: digits.draw }

    // ---------- the wallpaper ----------
    Rectangle { visible: !f.bare; anchors.fill: parent; color: f.pal ? Qt.darker(f.pal.container, 1.7) : "#0b0c0e" }
    Image {
        id: wallImg
        anchors.fill: parent
        source: !f.bare && f.wall !== "" && f.v("background", "wallpaper") !== "color" ? "file://" + f.wall : ""
        fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: f.edit
        sourceSize.width: Math.round(f.width * (Screen.devicePixelRatio || 1))
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220 } }
        scale: 1.07 - 0.07 * f.part(0, 1) + 0.05 * f.q + 0.03 * f.gone
    }
    // V8.20: the picture again, small and soft: the glass of the cards is cut out of it (Frost.qml)
    // V9.7.2: only read while something shows the glass; the edit preview shows the lock face whole (edit: true)
    Image { id: frostImg; visible: false; width: 480; height: Math.round(480 * f.height / Math.max(1, f.width)); source: f.edit || f.frostWanted ? (f.bare && f.wall !== "" ? "file://" + f.wall : wallImg.source) : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: f.edit; sourceSize.width: 480 }
    MultiEffect { id: frostSoft; visible: false; width: frostImg.width; height: frostImg.height; source: frostImg; autoPaddingEnabled: false; blurEnabled: true; blurMax: 32; blur: 0.85; saturation: 0.25; layer.enabled: true }
    component Glass: Frost { soft: frostSoft; ready: frostImg.status === Image.Ready; whole: f.width; tint: f.pal ? f.pal.surface : "#222222"; visible: f.edit || f.frostWanted }
    // a little darker, more so at the top and the bottom, where the words are
    Rectangle { visible: !f.bare; anchors.fill: parent; color: "black"; opacity: f.v("d_dim", 0.08) }
    Rectangle { visible: !f.bare; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: parent.height * 0.4
        gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.42) } } }

    // ---------- the clock ----------
    // where it goes: the place you gave it, or one where the person covers only a little of it
    readonly property var spot: {
        const x = f.v("d_x", -1), y = f.v("d_y", -1)
        if (x >= 0 && y >= 0) return { x: x, y: y, f: 1 }
        if (f.cut === "") return { x: 0.5, y: 0.32, f: 1 }
        return Depth.place(base.implicitWidth / Math.max(1, width), base.implicitHeight / Math.max(1, height), base.boxes, width, height)
    }
    // the clock at the size you asked for (it is only measured); it gets smaller when it would not fit beside the person
    Digits { id: base; visible: false; live: false; points: 2; text: f.hh + f.mm; look: digits.look; stack: digits.stack; size: Math.round(f.height * f.v("d_size", 0.32)); tall: digits.tall }
    Item {
        id: clockBox
        visible: !f.bare
        width: digits.implicitWidth; height: digits.implicitHeight
        x: Math.round(Math.max(0, Math.min(f.width - width, f.spot.x * f.width - width / 2)) - f.mx * 9 * f.k)
        y: Math.round(Math.max(0, Math.min(f.height - height, f.spot.y * f.height - height / 2)) - f.my * 6 * f.k)
        opacity: (1 - f.q) * (1 - f.gone)
        scale: 1 - 0.12 * f.q
        transform: Translate { y: -60 * f.k * f.q }
        Digits {
            id: digits
            text: f.hh + f.mm
            readonly property bool glass: f.v("d_look", "line") === "glass"
            visible: !glass
            look: glass ? "bubble" : f.v("d_look", "line"); stack: f.v("d_stack", false) === true
            size: Math.round(base.size * f.spot.f); tall: f.v("d_tall", 2)
            colA: f.v("d_color", "accent") === "white" ? "#ffffff" : (f.pal ? f.pal.primary : "#ffffff")
            colB: f.v("d_color", "accent") === "full" ? (f.pal ? f.pal.primary : "#ffffff") : "#ffffff"
            draw: Math.min(f.part(0.18, 0.95), 1 - f.gone)
            layer.enabled: true
            layer.effect: MultiEffect { autoPaddingEnabled: true; shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.32; shadowBlur: 1; blurMax: 40; shadowVerticalOffset: 5 * f.k; shadowHorizontalOffset: 0 }
        }
        // V9.1.5: the Glass digits: the soft copy of the wallpaper cut out in their shape, a breath of your color, a light rim
        Loader {
            active: digits.glass && (f.edit || f.frostWanted); anchors.fill: parent
            sourceComponent: Item {
                id: gl
                readonly property real s: frostSoft.width / Math.max(1, f.width)
                ShaderEffectSource { id: under; anchors.fill: parent; visible: false; sourceItem: frostSoft; sourceRect: Qt.rect(clockBox.x * gl.s, clockBox.y * gl.s, Math.max(1, gl.width * gl.s), Math.max(1, gl.height * gl.s)) }
                // (outside the picture, not invisible: lines that are being drawn do not reach the layer of an invisible item)
                Copy { id: gA; x: -4 * f.width; colA: "white"; colB: "white" }
                Copy { id: gB; x: -4 * f.width; inset: Math.max(1.4, 2.2 * f.k) }
                MultiEffect { visible: frostImg.status === Image.Ready; anchors.fill: parent; source: under; brightness: 0.1; saturation: 0.2; maskEnabled: true; maskSource: gA; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                Digits { text: digits.text; look: digits.look; stack: digits.stack; size: digits.size; tall: digits.tall; draw: digits.draw; colA: digits.colA; colB: digits.colB; opacity: 0.26; layer.enabled: true }
                MultiEffect { anchors.fill: parent; source: gA; maskEnabled: true; maskSource: gB; maskInverted: true; maskThresholdMin: 0.5; maskSpreadAtMin: 1; opacity: 0.8 }
            }
        }
    }
    // the person in front of it. It comes from a little closer than the wallpaper, and steps out first
    Image {
        anchors.fill: parent
        visible: f.cut !== "" && wallImg.source.toString() !== ""
        source: visible ? "file://" + f.cut : ""
        fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: f.edit
        sourceSize.width: Math.round(f.width * (Screen.devicePixelRatio || 1))
        opacity: status === Image.Ready ? 1 - f.q : 0
        scale: 1.1 - 0.1 * f.part(0, 1) + 0.09 * f.q + 0.06 * f.gone
    }
    // the screen as it was a moment ago goes away over it
    Image {
        anchors.fill: parent
        visible: f.shot !== "" && opacity > 0
        source: f.shot !== "" ? "file://" + f.shot : ""
        fillMode: Image.PreserveAspectCrop; cache: false
        opacity: 1 - f.part(0.02, 0.5)
        scale: 1 - 0.04 * f.part(0, 0.6)
    }

    // ---------- the day and the weather, over the clock ----------
    readonly property var wparts: weather.split("  ")
    readonly property string temp: wparts.length > 1 ? wparts[wparts.length - 1] : ""
    Row {
        id: day
        visible: !f.bare && f.v("date", true) !== false
        spacing: Math.round(12 * f.k)
        x: Math.round(Math.max(24 * f.k, Math.min(f.width - width - 24 * f.k, clockBox.x + (clockBox.width - width) / 2)))
        y: clockBox.y > height + 34 * f.k ? clockBox.y - height - Math.round(22 * f.k) : clockBox.y + clockBox.height + Math.round(20 * f.k)
        opacity: f.part(0.35, 0.9) * (1 - f.q) * (1 - f.gone)
        transform: Translate { y: (1 - f.part(0.35, 0.9)) * 18 * f.k - 60 * f.k * f.q }
        layer.enabled: true
        layer.effect: MultiEffect { autoPaddingEnabled: true; shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.55; shadowBlur: 0.7; shadowVerticalOffset: 1; shadowHorizontalOffset: 0 }
        Text { text: f.dateText; color: "#ffffff"; font.family: Fonts.main; font.pixelSize: Math.max(8, Math.round(23 * f.k)); font.weight: Font.Medium }
        Rectangle { visible: f.temp !== ""; anchors.verticalCenter: parent.verticalCenter; width: Math.round(5 * f.k); height: width; radius: width / 2; color: f.pal ? f.pal.primary : "white" }
        Text { visible: f.temp !== ""; text: f.temp; color: "#ffffff"; font.family: Fonts.main; font.pixelSize: Math.max(8, Math.round(23 * f.k)); font.weight: Font.Medium }
    }

    // ---------- the side: who wrote, and the music ----------
    readonly property bool atRight: v("d_side", "left") === "right"
    Column {
        id: side
        visible: !f.bare || f.sided
        width: Math.round(372 * f.k)
        spacing: Math.round(10 * f.k)
        x: f.atRight ? f.width - width - Math.round(36 * f.k) : Math.round(36 * f.k)
        y: f.height - height - Math.round(36 * f.k)
        opacity: (1 - f.q) * (1 - f.gone)
        readonly property int dir: f.atRight ? 1 : -1
        transform: Translate { x: side.dir * 90 * f.k * f.q }
        Behavior on y { enabled: f.t >= 1 && !f.edit; NumberAnimation { duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        // one row for each app: its icon, its name and how many (never what they say)
        Repeater {
            model: f.v("notifications", true) !== false ? f.napps.slice(0, 4) : []
            delegate: Rectangle {
                id: nr
                required property var modelData
                required property int index
                width: side.width; height: Math.round(46 * f.k)
                radius: f.sq ? 0 : Look.rk * height / 2
                color: "transparent"
                Glass { r: nr.radius; a: 0.54; px: side.x + nr.x + side.dir * (90 * f.q + (1 - nr.p) * 70) * f.k; py: side.y + nr.y }
                readonly property real p: f.part(0.42 + index * 0.05, 0.95 + index * 0.012)
                opacity: p
                transform: Translate { x: side.dir * (1 - nr.p) * 70 * f.k }
                Rectangle { id: nic; x: Math.round(7 * f.k); anchors.verticalCenter: parent.verticalCenter; width: Math.round(32 * f.k); height: width; radius: f.sq ? 0 : Look.rk * width / 2; color: f.pal ? f.pal.container : "#333"
                    Image { id: nim; anchors.centerIn: parent; width: Math.round(20 * f.k); height: width; sourceSize.width: 48; sourceSize.height: 48; asynchronous: true
                        source: nr.modelData.icon ? "file://" + nr.modelData.icon : "" }
                    MIcon { anchors.centerIn: parent; visible: nim.status !== Image.Ready; size: Math.round(17 * f.k); name: "notifications"; glyph: ""; color: f.pal ? f.pal.inkContainer : "white" } }
                Text { anchors.left: nic.right; anchors.leftMargin: Math.round(11 * f.k); anchors.right: nn.left; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight; text: nr.modelData.app; color: f.pal ? f.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: Math.max(7, Math.round(14.5 * f.k)); font.weight: Font.Medium }
                Rectangle { id: nn; anchors.right: parent.right; anchors.rightMargin: Math.round(11 * f.k); anchors.verticalCenter: parent.verticalCenter
                    height: Math.round(24 * f.k); width: Math.max(height, nnt.implicitWidth + Math.round(14 * f.k)); radius: f.sq ? 0 : Look.rk * height / 2; color: f.pal ? f.pal.primary : "white"
                    Text { id: nnt; anchors.centerIn: parent; text: nr.modelData.n; color: f.pal ? f.pal.inkPrimary : "black"; font.family: Fonts.numbers; font.pixelSize: Math.max(7, Math.round(12.5 * f.k)); font.weight: Font.Bold } }
            }
        }
        // the music: the cover runs out into the card
        Rectangle {
            id: mc
            visible: f.v("media", true) !== false && !!f.player && f.player.has
            width: side.width; height: Math.round(138 * f.k)
            radius: f.sq ? 0 : Look.rk * Math.round(30 * f.k)
            color: "transparent"
            Glass { r: mc.radius; a: 0.6; px: side.x + mc.x + side.dir * (90 * f.q + (1 - mc.p) * 90) * f.k; py: side.y + mc.y }
            readonly property real p: f.part(0.36, 0.92)
            opacity: p
            transform: [Translate { x: side.dir * (1 - mc.p) * 90 * f.k }, Scale { origin.x: f.atRight ? mc.width : 0; origin.y: mc.height / 2; xScale: 0.86 + 0.14 * mc.p }]
            Item {
                id: artBox
                width: Math.round(parent.height * 1.25); height: parent.height
                visible: false; layer.enabled: true
                Image { anchors.fill: parent; source: f.player && f.player.art ? f.player.art : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 400 }
            }
            Rectangle { id: artMask; width: artBox.width; height: artBox.height; visible: false; layer.enabled: true
                topLeftRadius: mc.radius; bottomLeftRadius: mc.radius
                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "white" } GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.8) } GradientStop { position: 1; color: "transparent" } } }
            MultiEffect { source: artBox; width: artBox.width; height: artBox.height; maskEnabled: true; maskSource: artMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1; visible: !!f.player && f.player.art !== "" }
            Column {
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: Math.round((f.player && f.player.art ? 122 : 22) * f.k); rightMargin: Math.round(20 * f.k); topMargin: Math.round(16 * f.k) }
                spacing: Math.round(1 * f.k)
                Text { width: parent.width; elide: Text.ElideRight; text: f.player ? f.player.title : ""; color: f.pal ? f.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: Math.max(7, Math.round(16.5 * f.k)); font.weight: Font.DemiBold }
                Text { width: parent.width; elide: Text.ElideRight; text: f.player ? f.player.artist : ""; color: f.pal ? f.pal.dim : "white"; font.family: Fonts.main; font.pixelSize: Math.max(7, Math.round(13 * f.k)) }
                WavyLine { width: parent.width; height: Math.round(18 * f.k); value: f.player ? f.player.frac : 0; moving: !!f.player && f.player.playing && !f.edit; seekable: !f.edit; thick: Math.max(1.5, 3.5 * f.k)
                    color: f.pal ? f.pal.primary : "white"; track: f.pal ? f.pal.track : "gray"; onMoved: function(v) { f.player.seekTo(v) } }
                Item {
                    width: parent.width; height: Math.round(40 * f.k)
                    Row { anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right; spacing: Math.round(8 * f.k)
                        Btn { icon: "skip_previous"; anchors.verticalCenter: parent.verticalCenter; onHit: f.player.prev() }
                        Item { width: Math.round(52 * f.k); height: Math.round(36 * f.k)
                            Rectangle { anchors.fill: parent; color: f.pal ? f.pal.primary : "white"; radius: f.sq ? 0 : Look.rk * (f.player && f.player.playing ? Math.round(12 * f.k) : height / 2)
                                Behavior on radius { NumberAnimation { duration: 300; easing.type: Easing.OutBack } } }
                            MIcon { anchors.centerIn: parent; size: Math.round(20 * f.k); name: f.player && f.player.playing ? "pause" : "play_arrow"; glyph: ""; color: f.pal ? f.pal.inkPrimary : "black" }
                            MouseArea { anchors.fill: parent; enabled: !f.edit; cursorShape: Qt.PointingHandCursor; onClicked: f.player.toggle() } }
                        Btn { icon: "skip_next"; anchors.verticalCenter: parent.verticalCenter; onHit: f.player.next() } }
                }
            }
        }
    }

    // ---------- you, and the power button ----------
    property bool powerOpen: false
    property string armed: ""
    Timer { id: disarm; interval: 6000; onTriggered: { f.armed = ""; f.powerOpen = false } }
    function pw(kind) {
        if (kind !== "suspend" && armed !== kind) { armed = kind; disarm.restart(); return }
        armed = ""; powerOpen = false
        f.power(kind)
    }
    Rectangle {
        id: pill
        height: Math.round(58 * f.k); radius: f.sq ? 0 : Look.rk * height / 2
        width: urow.implicitWidth + Math.round(18 * f.k)
        x: Math.round((f.width - width) / 2)
        y: f.height - height - Math.round(56 * f.k)
        clip: true
        color: "transparent"
        Glass { r: pill.radius; a: 0.56; px: pill.x; py: pill.y + (1 - pill.p) * 70 * f.k - 40 * f.k * f.q }
        readonly property real p: f.part(0.4, 1)
        opacity: p * (1 - f.q) * (1 - f.gone)
        transform: Translate { y: (1 - pill.p) * 70 * f.k - 40 * f.k * f.q }
        Behavior on width { enabled: !f.edit; NumberAnimation { duration: 380; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        MouseArea { anchors.fill: parent; enabled: !f.edit; cursorShape: Qt.PointingHandCursor; onClicked: f.login() }
        Row {
            id: urow
            anchors.verticalCenter: parent.verticalCenter; x: Math.round(9 * f.k)
            spacing: Math.round(12 * f.k)
            ShapeImage { visible: f.v("avatar", true) !== false; anchors.verticalCenter: parent.verticalCenter; width: Math.round(42 * f.k); height: width; kind: Look.shape; source: f.faceSrc
                empty: f.pal ? f.pal.container : "#333"; fallbackIcon: "person"; fallbackColor: f.pal ? f.pal.inkContainer : "white" }
            Text { anchors.verticalCenter: parent.verticalCenter; text: f.user; color: f.pal ? f.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: Math.max(8, Math.round(17 * f.k)); font.weight: Font.DemiBold }
            Row { visible: f.hasBatt; anchors.verticalCenter: parent.verticalCenter; spacing: Math.round(5 * f.k)
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(4 * f.k); height: width; radius: width / 2; color: f.pal ? f.pal.dim : "gray" }
                Text { anchors.verticalCenter: parent.verticalCenter; text: Math.round(f.battPct * 100) + "%"; color: f.battPct <= 0.15 ? "#ff8a80" : (f.pal ? f.pal.dim : "gray"); font.family: Fonts.main; font.pixelSize: Math.max(8, Math.round(14 * f.k)); font.weight: Font.Medium } }
            Row {
                visible: f.v("power", true) !== false
                anchors.verticalCenter: parent.verticalCenter; spacing: Math.round(6 * f.k)
                Repeater {
                    model: f.powerOpen ? [["suspend", "bedtime"], ["reboot", "restart_alt"], ["poweroff", "power_settings_new"]] : [["", "power_settings_new"]]
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool red: modelData[0] === "poweroff"
                        readonly property bool hot: modelData[0] !== "" && f.armed === modelData[0]
                        width: hot ? hotT.implicitWidth + Math.round(50 * f.k) : Math.round(42 * f.k); height: Math.round(42 * f.k); radius: f.sq ? 0 : Look.rk * height / 2
                        Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
                        color: hot ? (red ? "#ff8a80" : f.pal.primary) : (red ? Qt.rgba(1, 0.45, 0.42, pm.containsMouse ? 0.34 : 0.2) : (f.pal ? (pm.containsMouse ? f.pal.cardHi : f.pal.card) : "#333"))
                        Behavior on color { ColorAnimation { duration: 160 } }
                        property real pop: 0
                        Component.onCompleted: pop = 1
                        Behavior on pop { NumberAnimation { duration: 340; easing.type: Easing.OutBack } }
                        scale: 0.5 + 0.5 * pop
                        MIcon { x: hot ? Math.round(12 * f.k) : (parent.width - width) / 2; anchors.verticalCenter: parent.verticalCenter; size: Math.round(20 * f.k); name: modelData[1]; glyph: ""
                            color: hot ? (red ? "#3b0a0a" : f.pal.inkPrimary) : (red ? "#ffb4ab" : (f.pal ? f.pal.fg : "white")) }
                        Text { id: hotT; visible: hot; x: Math.round(38 * f.k); anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Sure?"); color: red ? "#3b0a0a" : f.pal.inkPrimary; font.family: Fonts.main; font.pixelSize: Math.max(8, Math.round(13 * f.k)); font.weight: Font.DemiBold }
                        MouseArea { id: pm; anchors.fill: parent; enabled: !f.edit; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { if (modelData[0] === "") { f.powerOpen = true; disarm.restart() } else f.pw(modelData[0]) } }
                    }
                }
            }
        }
    }
    Text {
        anchors.horizontalCenter: pill.horizontalCenter; y: pill.y + pill.height + Math.round(14 * f.k)
        text: Tr.t("Start typing or swipe up"); color: "#ffffff"
        opacity: 0.62 * f.part(0.6, 1) * (1 - f.q) * (1 - f.gone)
        font.family: Fonts.main; font.pixelSize: Math.max(7, Math.round(13 * f.k))
    }

    component Btn: Item {
        id: b
        property string icon: ""
        signal hit()
        width: Math.round(36 * f.k); height: width
        Rectangle { anchors.fill: parent; radius: f.sq ? 0 : Look.rk * width / 2; color: "#ffffff"; opacity: bm.containsMouse ? 0.12 : 0; Behavior on opacity { NumberAnimation { duration: 140 } } }
        MIcon { anchors.centerIn: parent; size: Math.round(21 * f.k); name: b.icon; glyph: ""; color: f.pal ? f.pal.fg : "white" }
        MouseArea { id: bm; anchors.fill: parent; enabled: !f.edit; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.hit() }
    }
}
