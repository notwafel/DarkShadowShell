import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick

// Settings > Appearance > Themes: a whole look in one click (colors, corners, shapes, the bar, widgets, notifications,
// window corners and gaps, motion, the font). rice-theme.
// V9.3.0: every theme has a picture of its own (themes/KEY.jpg), and on it a small desktop with its bar, its corners and its shape.
Item {
    id: page
    property var ctl: Prefs.win
    property var list: ({ current: "", pics: false, themes: [] })
    property string busyKey: ""
    readonly property var now: (list.themes || []).find(t => t.key === list.current) || null
    function pic(t) { return !t ? "" : t.user === true ? (t.wallpaper ? "file://" + t.wallpaper : "") : Qt.resolvedUrl("themes/" + t.key + ".jpg").toString() }
    Process {
        id: listP
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-theme\" list 2>/dev/null"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { page.list = JSON.parse(text) } catch (e) { } } }
    }
    onVisibleChanged: if (visible) { listP.running = true; }
    Process {
        id: run
        property string msg: ""
        stderr: StdioCollector { id: runErr }
        onExited: function(code) {
            page.busyKey = ""
            const why = runErr.text.trim().split("\n").pop()
            if (page.ctl) page.ctl.status = code === 0 ? run.msg : (why !== "" ? I18n.t(why) : I18n.t("That did not work"))
            listP.running = true;
        }
    }
    function theme(args, msg) {
        if (run.running) return
        run.msg = msg
        run.command = ["bash", "-c", "\"$HOME/.local/bin/rice-theme\" \"$@\"", "_"].concat(args)
        run.running = true
    }
    function use(t) {
        busyKey = t.key
        const n = Object.assign({}, list); n.current = t.key; list = n
        // this window follows at once (the rest of the desktop in a moment)
        Prefs.cornerScale = t.corners; Prefs.accentShape = t.shape; Prefs.wavy = t.wavy
        Prefs.motion = t.motion; Prefs.bounce = t.bounce
        if (page.ctl && page.ctl.colorMode !== undefined) page.ctl.colorMode = t.colors
        theme(["apply", t.key], I18n.t("Theme: %1").replace("%1", t.name))
    }
    function saveMine() {
        const n = nameF.text.trim()
        if (n === "") { nameF.forceActiveFocus(); return }
        theme(["save", n], I18n.t("Saved: %1").replace("%1", n))
        nameF.text = ""
    }

    // the picture of a theme with a small desktop of it on top
    component Scene: ClippingRectangle {
        id: sc
        property var t: null
        property real k: width / 300                 // how big everything on it is
        property bool desk: true
        readonly property color bg: t ? t.preview[0] : "#101014"
        readonly property color acc: t ? t.preview[1] : "#c9b68a"
        readonly property color ink: t ? t.preview[2] : "#e8e4dc"
        readonly property bool full: t !== null && (t.bar === "flat" || t.bar === "flow")
        color: bg
        Rectangle { anchors.fill: parent; visible: im.status !== Image.Ready
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.darker(sc.bg, 1.3) } GradientStop { position: 1; color: Qt.rgba(sc.bg.r * 0.6 + sc.acc.r * 0.4, sc.bg.g * 0.6 + sc.acc.g * 0.4, sc.bg.b * 0.6 + sc.acc.b * 0.4, 1) } } }
        Image { id: im; anchors.fill: parent; source: page.pic(sc.t); fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: Math.max(480, Math.round(sc.width / 240) * 360); smooth: true; mipmap: true
            opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 260 } } }
        Item {
            visible: sc.desk && sc.t !== null; anchors.fill: parent
            readonly property color glass: Qt.rgba(sc.bg.r, sc.bg.g, sc.bg.b, sc.t ? Math.max(0.62, sc.t.bar_opacity) : 0.8)
            id: dk
            // the bar, in the theme's style
            Item {
                id: mb
                x: sc.full || (sc.t && sc.t.bar === "notch") ? 0 : 7 * sc.k; y: x > 0 ? 6 * sc.k : 0; width: parent.width - 2 * x; height: 15 * sc.k
                Rectangle { visible: sc.full || (sc.t !== null && sc.t.bar === "floating"); anchors.fill: parent; radius: M3.sq || sc.full ? 0 : height / 2 * Math.min(1, sc.t ? sc.t.corners : 1); color: dk.glass }
                Repeater { model: sc.full || !sc.t || sc.t.bar === "floating" ? [] : [[0, 0.26], [0.38, 0.24], [0.76, 0.24]]
                    delegate: Rectangle { required property var modelData; x: mb.width * modelData[0]; width: mb.width * modelData[1]; height: mb.height; color: dk.glass; radius: M3.sq ? 0 : height / 2
                        topLeftRadius: sc.t && sc.t.bar === "notch" ? 0 : radius; topRightRadius: topLeftRadius } }
                Row { x: 6 * sc.k; anchors.verticalCenter: parent.verticalCenter; spacing: 3 * sc.k
                    Repeater { model: 4; Rectangle { required property int index; width: (index === 0 ? 12 : 5.5) * sc.k; height: 5.5 * sc.k; radius: M3.sq ? 0 : height / 2; color: index === 0 ? sc.acc : Qt.rgba(sc.ink.r, sc.ink.g, sc.ink.b, 0.4) } } }
                Rectangle { anchors.centerIn: parent; width: 26 * sc.k; height: 5.5 * sc.k; radius: M3.sq ? 0 : height / 2; color: sc.ink; opacity: 0.85 }
                Row { anchors.right: parent.right; anchors.rightMargin: 7 * sc.k; anchors.verticalCenter: parent.verticalCenter; spacing: 3 * sc.k
                    Repeater { model: 3; Rectangle { width: 5.5 * sc.k; height: width; radius: M3.sq ? 0 : width / 2; color: Qt.rgba(sc.ink.r, sc.ink.g, sc.ink.b, 0.55) } } }
            }
            // a window with its corners, its border and its font
            Rectangle {
                x: 9 * sc.k; width: Math.min(128 * sc.k, parent.width * 0.46); height: Math.min(78 * sc.k, parent.height * 0.5); y: parent.height - height - 9 * sc.k
                radius: M3.sq || !sc.t ? 0 : Math.min(22, sc.t.rounding * 0.85) * sc.k
                color: Qt.rgba(sc.bg.r, sc.bg.g, sc.bg.b, 0.9)
                border.width: sc.t ? Math.max(1, sc.t.border * 0.7 * sc.k) : 1; border.color: sc.acc
                T { x: 10 * sc.k; y: 7 * sc.k; scaled: false; text: "Aa"; font.family: sc.t ? sc.t.font : Fonts.main; font.pixelSize: 19 * sc.k; font.weight: Font.Bold; color: sc.acc }
                Blob { anchors.right: parent.right; anchors.rightMargin: 9 * sc.k; y: 9 * sc.k; width: 19 * sc.k; height: width; kind: sc.t ? sc.t.shape : "circle"; color: sc.acc }
                Column { x: 10 * sc.k; anchors.bottom: parent.bottom; anchors.bottomMargin: 11 * sc.k; spacing: 5 * sc.k
                    Repeater { model: [0.78, 0.5]; Rectangle { required property var modelData; required property int index; width: 108 * sc.k * modelData; height: 4.5 * sc.k; radius: M3.sq ? 0 : height / 2; color: Qt.rgba(sc.ink.r, sc.ink.g, sc.ink.b, index === 0 ? 0.7 : 0.35) } } }
            }
        }
    }

    PageScroll {
        anchors.fill: parent

        // ---------- the theme you have, big ----------
        Item {
            width: parent.width; height: visible ? Math.max(210, Math.min(330, width * 0.34)) : 0
            visible: page.now !== null
            Scene { id: big; anchors.fill: parent; radius: M3.sq ? 0 : 32 * M3.shapeK; t: page.now; desk: false
                Rectangle { anchors.fill: parent; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.rgba(big.bg.r * 0.5, big.bg.g * 0.5, big.bg.b * 0.5, 0.9) } GradientStop { position: 0.45; color: Qt.rgba(big.bg.r * 0.5, big.bg.g * 0.5, big.bg.b * 0.5, 0.55) } GradientStop { position: 0.8; color: "transparent" } } }
            }
            Column {
                x: 32; anchors.verticalCenter: parent.verticalCenter; width: Math.min(parent.width * 0.48, 460); spacing: 8
                T { text: I18n.t("Your theme"); font.pixelSize: 13; font.weight: Font.DemiBold; color: page.now ? page.now.preview[1] : M3.primary }
                T { kind: "title"; width: parent.width; elide: Text.ElideRight; text: page.now ? page.now.name : ""; font.pixelSize: 38; font.weight: Font.Bold; color: "white" }
                T { kind: "reading"; width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight; text: page.now ? I18n.t(page.now.desc) : ""; font.pixelSize: 14; color: Qt.rgba(1, 1, 1, 0.84) }
                Row { spacing: 8; topPadding: 6
                    Repeater { model: page.now ? page.now.preview : []
                        delegate: Blob { required property var modelData; width: 34; height: 34; kind: page.now ? page.now.shape : "circle"; color: modelData
                            Blob { z: -1; anchors.centerIn: parent; width: 38; height: 38; kind: parent.kind; color: Qt.rgba(1, 1, 1, 0.35) } } }
                }
            }
        }
        ToggleRow { sym: "wallpaper"; label: I18n.t("With its picture as my wallpaper"); desc: I18n.t("Off: a theme changes the colors and the design, and your wallpaper stays"); checked: page.list.pics === true; dflt: false
            onToggled: function(v) { const n = Object.assign({}, page.list); n.pics = v; page.list = n; page.theme(["pics", v ? "on" : "off"], "") } }

        // ---------- the season ----------
        Item {
            width: parent.width; height: 116
            ClippingRectangle {
                anchors.fill: parent; radius: M3.sq ? 0 : 28 * M3.shapeK; color: "#8c0f1c"
                Image { anchors.fill: parent; source: Qt.resolvedUrl("themes/christmas.jpg"); fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 1100; horizontalAlignment: Image.AlignRight }
                Rectangle { anchors.fill: parent; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#e0400810" } GradientStop { position: 0.42; color: "#b05a0c16" } GradientStop { position: 0.75; color: "transparent" } } }
                Snowfall { anchors.fill: parent; running: page.visible && Prefs.moves; speed: Prefs.flow }
                FairyLights { x: -8; y: -3; width: parent.width + 16; bulbs: "classic"; still: !Prefs.moves }
            }
            Column { x: 28; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 8; width: parent.width * 0.55; spacing: 3
                T { kind: "title"; text: I18n.t("Christmas"); font.pixelSize: 24; font.weight: Font.Bold; color: "white" }
                T { width: parent.width; elide: Text.ElideRight; text: Fest.on ? I18n.t("It is on. Lights, snow and colors are a click away") : I18n.t("Lights, snow, red hats and wallpapers for the whole shell"); font.pixelSize: 13; color: Qt.rgba(1, 1, 1, 0.85) } }
            Btn { anchors.right: parent.right; anchors.rightMargin: 22; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 8; primary: true; text: Fest.on ? I18n.t("Set up") : I18n.t("Have a look"); sym: "celebration"; icon: ""; onClicked: if (page.ctl) page.ctl.page = 63 }
        }

        // ---------- all of them ----------
        SectionTitle { text: I18n.t("Themes"); sub: I18n.t("A whole look in one click: colors, corners, the bar, widgets, notifications, windows, motion and the font. Fine-tune any part of it on the other pages.") }
        Grid {
            id: grid
            width: parent.width
            columns: width > 760 ? 3 : 2
            spacing: 14
            Repeater {
                model: page.list.themes || []
                delegate: Item {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property bool on: page.list.current === modelData.key
                    width: (grid.width - (grid.columns - 1) * grid.spacing) / grid.columns
                    height: width * 0.6 + 76
                    scale: cm.pressed ? 0.98 : 1; Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Rectangle {
                        anchors.fill: parent
                        radius: M3.sq ? 0 : M3.rXL
                        color: card.on ? M3.primaryContainer : cm.containsMouse ? M3.cardHi : M3.card
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }
                    Scene { id: mock; x: 7; y: 7; width: parent.width - 14; height: parent.width * 0.6 - 7; radius: M3.sq ? 0 : Math.max(8, M3.rXL - 7); t: card.modelData }
                    Rectangle { visible: card.on; x: 7; y: 7; width: mock.width; height: mock.height; radius: mock.radius; color: "transparent"; border.width: 3; border.color: M3.primary }
                    Column {
                        x: 20; y: mock.y + mock.height + 12
                        width: parent.width - 40
                        spacing: 3
                        Item {
                            width: parent.width; height: 20
                            T { width: parent.width - 70; elide: Text.ElideRight; text: card.modelData.name; font.pixelSize: 15; font.weight: Font.Bold; color: card.on ? M3.inkPrimaryC : M3.ink }
                            Row { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: -4; visible: page.busyKey !== card.modelData.key
                                Repeater { model: card.modelData.preview; Rectangle { required property var modelData; width: 18; height: 18; radius: M3.sq ? 0 : 9; color: modelData; border.width: 2; border.color: card.on ? M3.primaryContainer : M3.card } } }
                            T { visible: page.busyKey === card.modelData.key; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("Applying..."); font.pixelSize: 11; color: M3.primary }
                        }
                        T { kind: "reading"; text: I18n.t(card.modelData.desc); width: parent.width; font.pixelSize: 12; color: card.on ? M3.alpha(M3.inkPrimaryC, 0.8) : M3.inkDim; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap }
                    }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: if (!card.on && page.busyKey === "") { Sfx.play("select"); page.use(card.modelData) } }
                    // the one you have
                    Rectangle { visible: card.on; x: mock.x + mock.width - width - 12; y: mock.y + mock.height - height - 12; width: 34; height: 34; radius: M3.sq ? 0 : 17; color: M3.primary
                        Icon { anchors.centerIn: parent; name: "check"; glyph: ""; size: 20; color: M3.inkPrimary } }
                    // your own theme: a small badge, and a button that takes it away
                    Rectangle {
                        visible: card.modelData.user === true && !card.on
                        x: mock.x + mock.width - width - 12; y: mock.y + mock.height - height - 12; height: 24; width: ub.implicitWidth + 18; radius: M3.sq ? 0 : 12; color: M3.primaryContainer
                        T { id: ub; anchors.centerIn: parent; text: I18n.t("Yours"); font.pixelSize: 11; font.weight: Font.DemiBold; color: M3.inkPrimaryC }
                    }
                    Rectangle {
                        visible: card.modelData.user === true && (cm.containsMouse || dm.containsMouse)
                        anchors.right: parent.right; anchors.top: parent.top; anchors.rightMargin: 18; anchors.topMargin: 38
                        width: 34; height: 34; radius: M3.sq ? 0 : 17
                        color: dm.containsMouse ? M3.errorContainer : M3.surfaceHighest
                        Icon { anchors.centerIn: parent; name: "delete"; glyph: ""; size: 17; color: M3.ink }
                        MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: page.theme(["delete", card.modelData.key], I18n.t("Theme removed")) }
                    }
                }
            }
        }

        // ---------- your own themes ----------
        SectionTitle { text: I18n.t("Your own theme"); sub: I18n.t("Keep how the desktop looks right now under a name: the colors, the wallpaper, corners and shapes, the bar, widgets, notifications, windows, motion and the font. It shows up above with the others.") }
        SettingRow {
            label: I18n.t("Save the look I have now")
            desc: I18n.t("A name, then Enter or Save")
            reserved: 420
            Row {
                anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Field { id: nameF; width: 240; placeholder: I18n.t("My theme"); onAccepted: page.saveMine() }
                Btn { anchors.verticalCenter: parent.verticalCenter; primary: true; text: I18n.t("Save"); sym: "bookmark_add"; icon: ""; onClicked: page.saveMine() }
            }
        }
    }
}
