import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import "Skins.js" as Skins

// Settings > Appearance > Styles (V10; it was Themes): what the whole shell is made of. Every tile is drawn live, with your own
// wallpaper behind it. Material is your own look; every other style gives it back when you return. rice-theme
Item {
    id: page
    property var ctl: Prefs.win
    property var list: ({ current: "", wall: false, styles: [], themes: [] })
    property string busyKey: ""
    readonly property string cur: busyKey !== "" ? busyKey : Prefs.skin
    Process {
        id: listP
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-theme\" list 2>/dev/null"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { page.list = JSON.parse(text) } catch (e) { } } }
    }
    Process {
        running: true
        command: ["bash", "-c", "f=$(cat \"$HOME/.cache/hyprquickpaper-current\" 2>/dev/null); case \"${f,,}\" in *.jpg|*.jpeg|*.png|*.webp) [ -f \"$f\" ] && echo \"$f\";; *) ls \"$HOME\"/.cache/rice/wall-still.* 2>/dev/null | head -1;; esac"]
        stdout: StdioCollector { onStreamFinished: Prefs.wall = text.trim() }
    }
    onVisibleChanged: if (visible) listP.running = true
    Process {
        id: run
        property string msg: ""
        stderr: StdioCollector { id: runErr }
        onExited: function(code) {
            page.busyKey = ""
            const why = runErr.text.trim().split("\n").pop()
            if (page.ctl) page.ctl.status = code === 0 ? run.msg : (why !== "" ? I18n.t(why) : I18n.t("That did not work"))
            listP.running = true
        }
    }
    function tool(args, msg) {
        if (run.running) return
        run.msg = msg
        run.command = ["bash", "-c", "\"$HOME/.local/bin/rice-theme\" \"$@\"", "_"].concat(args)
        run.running = true
    }
    function use(s) { busyKey = s.key; Sfx.play("select"); tool(["apply", s.key], I18n.t("Style: %1").replace("%1", I18n.t(s.name))) }
    function saveMine() {
        const n = nameF.text.trim()
        if (n === "") { nameF.forceActiveFocus(); return }
        tool(["save", n], I18n.t("Saved: %1").replace("%1", n))
        nameF.text = ""
    }

    // a piece of it: a plate in the material of the style
    component Plate: Item {
        id: pl
        property var of: null
        property real r: 20 * pl.of.k
        default property alias inside: body.data
        Skin { z: -2; visible: false; look: pl.of.s.key }
        Rectangle { anchors.fill: parent; radius: pl.r; color: Qt.alpha(pl.of.base, pl.of.glass ? 0.14 : pl.of.s.key === "aero" ? 0.66 : pl.of.s.key === "dynamic" ? 0.74 : pl.of.pal ? 0.96 : 0.9); border.width: 0 }
        Skin { look: pl.of.s.key; day: pl.of.day; pal: pl.of.pal; r: pl.r; spot: ({ x: pl.x / pl.of.width, y: pl.y / pl.of.height, w: pl.width / pl.of.width, h: pl.height / pl.of.height, a: pl.of.width / pl.of.height }); tint: pl.of.day ? "#40ffffff" : "#2a0c0e14" }
        Item { id: body; anchors.fill: parent }
    }
    // a small desktop made of a style: your wallpaper, a bar, a clock and a player
    component Scene: ClippingRectangle {
        id: sc
        property var s: ({ key: "material", tone: "", shape: "", font: "" })
        readonly property real k: width / 400
        readonly property bool day: s.tone === "light" || ((s.tone === "" || s.tone === "wall") && M3.light)
        readonly property var pal: Skins.of(s.key, day, M3.seed)
        readonly property bool sq: Skins.square(s.key)
        readonly property bool glass: s.key === "liquid"
        readonly property color base: glass ? Qt.alpha(day ? "#ffffff" : "#0c0e14", 0.001) : pal ? pal.card : day ? M3.hsl(M3.hue, 0.3, 0.93) : M3.hsl(M3.hue, 0.2, 0.15)
        readonly property color fg: glass ? (day ? "#10131c" : "#ffffff") : pal ? pal.fg : day ? "#1b1b1f" : "#f0f0f4"
        readonly property color key: pal ? pal.key : M3.hsl(M3.hue, M3.mono ? 0.1 : 0.7, day && !glass ? 0.38 : 0.78)
        readonly property color onKey: pal ? pal.ink : day && !glass ? "#ffffff" : "#15151a"
        readonly property string face: s.font || Fonts.main
        function rr(n) { return sq ? 0 : M3.rk * n * k * (s.key === "fluid" || glass ? 1.25 : s.key === "luxe" ? 0.6 : 1) }
        color: M3.surfaceHighest
        Image { anchors.fill: parent; source: Prefs.wall !== "" ? "file://" + Prefs.wall.split("/").map(encodeURIComponent).join("/") : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 960 }
        Plate { of: sc; x: 12 * sc.k; y: 12 * sc.k; width: parent.width - 2 * x; height: 26 * sc.k; r: sc.rr(13)
            Row { x: 10 * sc.k; anchors.verticalCenter: parent.verticalCenter; spacing: 5 * sc.k
                Repeater { model: 4; Rectangle { required property int index; width: (index === 0 ? 20 : 9) * sc.k; height: 9 * sc.k; radius: sc.sq ? 0 : height / 2; color: index === 0 ? sc.key : Qt.alpha(sc.fg, 0.4) } } }
            T { scaled: false; anchors.centerIn: parent; text: "12:45"; font.family: sc.face; font.pixelSize: 13 * sc.k; font.weight: Font.Bold; color: sc.fg }
            Row { anchors.right: parent.right; anchors.rightMargin: 11 * sc.k; anchors.verticalCenter: parent.verticalCenter; spacing: 8 * sc.k
                Repeater { model: ["wifi", "volume_up", "notifications"]; Icon { required property var modelData; name: modelData; glyph: ""; size: 13 * sc.k; color: sc.fg } } }
        }
        Plate { of: sc; x: 20 * sc.k; y: 56 * sc.k; width: 150 * sc.k; height: parent.height - y - 20 * sc.k; r: sc.rr(26)
            T { scaled: false; x: 16 * sc.k; y: 12 * sc.k; text: "12"; font.family: sc.face; font.pixelSize: 58 * sc.k; font.weight: Font.Bold; lineHeight: 0.8; color: sc.fg }
            T { scaled: false; x: 16 * sc.k; y: 62 * sc.k; text: "45"; font.family: sc.face; font.pixelSize: 58 * sc.k; font.weight: Font.Bold; lineHeight: 0.8; color: sc.key }
            Blob { anchors.right: parent.right; anchors.rightMargin: 14 * sc.k; y: 18 * sc.k; width: 26 * sc.k; height: width; kind: sc.s.shape || Prefs.accentShape; color: sc.key }
        }
        Plate { of: sc; x: 184 * sc.k; y: 56 * sc.k; width: parent.width - x - 20 * sc.k; height: (parent.height - 56 * sc.k - 20 * sc.k - 12 * sc.k) * 0.62; r: sc.rr(26)
            Blob { id: cov; x: 13 * sc.k; anchors.verticalCenter: parent.verticalCenter; width: parent.height - 30 * sc.k; height: width; kind: sc.sq ? "square" : sc.s.shape || Prefs.accentShape; color: sc.pal ? sc.pal.soft : Qt.alpha(sc.key, 0.3)
                Icon { anchors.centerIn: parent; name: "music_note"; glyph: ""; size: parent.width * 0.42; color: sc.pal ? sc.pal.inkSoft : sc.fg } }
            Column { x: cov.x + cov.width + 12 * sc.k; anchors.verticalCenter: parent.verticalCenter; spacing: 7 * sc.k; width: parent.width - x - 14 * sc.k
                T { scaled: false; width: parent.width; elide: Text.ElideRight; text: "Nocturne"; font.family: sc.face; font.pixelSize: 14 * sc.k; font.weight: Font.Bold; color: sc.fg }
                Rectangle { width: parent.width; height: 4 * sc.k; radius: sc.sq ? 0 : height / 2; color: Qt.alpha(sc.fg, 0.2); Rectangle { width: parent.width * 0.44; height: parent.height; radius: parent.radius; color: sc.key } }
                Rectangle { width: 40 * sc.k; height: 22 * sc.k; radius: sc.sq ? 0 : height / 2; color: sc.key; Icon { anchors.centerIn: parent; name: "play_arrow"; glyph: ""; size: 15 * sc.k; color: sc.onKey } }
            }
        }
        Plate { of: sc; x: 184 * sc.k; y: parent.height - height - 20 * sc.k; width: parent.width - x - 20 * sc.k; height: (parent.height - 56 * sc.k - 20 * sc.k - 12 * sc.k) * 0.38; r: sc.rr(22)
            Row { anchors.centerIn: parent; spacing: 9 * sc.k
                Repeater { model: ["light_mode", "cloud", "bolt", "favorite"]; Rectangle { required property var modelData; required property int index; width: 30 * sc.k; height: width; radius: sc.sq ? 0 : width / 2; color: index === 0 ? sc.key : sc.pal ? sc.pal.cardHi : Qt.alpha(sc.fg, 0.14)
                    Icon { anchors.centerIn: parent; name: modelData; glyph: ""; size: 15 * sc.k; color: index === 0 ? sc.onKey : sc.fg } } } }
        }
    }

    PageScroll {
        anchors.fill: parent

        SectionTitle { text: I18n.t("Styles"); sub: I18n.t("What everything is made of: the bar, the panels, the widgets, notifications, the lock screen and the apps. Your bar, your widgets and your wallpaper stay where they are.") }
        Grid {
            id: grid
            width: parent.width; columns: width > 1180 ? 3 : 2; spacing: 16
            Repeater {
                model: page.list.styles || []
                delegate: Item {
                    id: card
                    required property var modelData
                    readonly property bool on: page.cur === modelData.key
                    width: (grid.width - (grid.columns - 1) * grid.spacing) / grid.columns
                    height: mock.height + 82
                    scale: cm.pressed ? 0.985 : 1; Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * M3.rXL; color: card.on ? M3.primaryContainer : cm.containsMouse ? M3.cardHi : M3.card; border.width: M3.edge; border.color: M3.edgeLine; Behavior on color { ColorAnimation { duration: 180 } } }
                    Scene { id: mock; x: 8; y: 8; width: parent.width - 16; height: width * 0.56; radius: M3.sq ? 0 : M3.rk * Math.max(8, M3.rXL - 8); s: card.modelData }
                    Rectangle { visible: card.on; x: 8; y: 8; width: mock.width; height: mock.height; radius: mock.radius; color: "transparent"; border.width: 3; border.color: M3.primary }
                    Column {
                        x: 22; y: mock.y + mock.height + 12; width: parent.width - 44 - (card.on ? 46 : 0); spacing: 3
                        T { width: parent.width; elide: Text.ElideRight; text: I18n.t(card.modelData.name); font.pixelSize: 17; font.weight: Font.Bold; color: card.on ? M3.inkPrimaryC : M3.ink }
                        T { kind: "reading"; width: parent.width; text: page.busyKey === card.modelData.key ? I18n.t("Applying...") : I18n.t(card.modelData.desc); font.pixelSize: 13; color: card.on ? M3.alpha(M3.inkPrimaryC, 0.8) : M3.inkDim; elide: Text.ElideRight }
                    }
                    Blob { visible: card.on; anchors.right: parent.right; anchors.rightMargin: 20; y: mock.y + mock.height + 18; width: 36; height: 36; kind: Prefs.accentShape; color: M3.primary
                        Icon { anchors.centerIn: parent; name: "check"; glyph: ""; size: 20; color: M3.inkPrimary } }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (!card.on && page.busyKey === "") page.use(card.modelData) }
                }
            }
        }
        ToggleRow { visible: Skins.of(Prefs.skin, false) !== null && Prefs.skin !== "dynamic"; height: visible ? implicitHeight_ : 0; readonly property real implicitHeight_: cardHeight - squeeze
            sym: "wallpaper"; label: I18n.t("In the colors of my wallpaper"); desc: I18n.t("Off: the style brings colors of its own"); checked: Prefs.skinWall
            onToggled: function(v) { Prefs.skinWall = v; page.tool(["colors", v ? "wall" : "own"], "") } }

        // ---------- the season ----------
        Item {
            width: parent.width; height: 116
            ClippingRectangle {
                anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * 28 * M3.shapeK; color: "#8c0f1c"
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

        // ---------- your own looks ----------
        SectionTitle { text: I18n.t("Your own looks"); sub: I18n.t("Keep how the desktop looks right now under a name: the style, the colors, the wallpaper, corners and shapes, the bar, widgets, notifications and the font.") }
        SettingRow {
            label: I18n.t("Save the look I have now")
            desc: I18n.t("A name, then Enter or Save")
            reserved: 420
            Row {
                anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Field { id: nameF; width: 240; placeholder: I18n.t("My look"); onAccepted: page.saveMine() }
                Btn { anchors.verticalCenter: parent.verticalCenter; primary: true; text: I18n.t("Save"); sym: "bookmark_add"; icon: ""; onClicked: page.saveMine() }
            }
        }
        Repeater {
            model: page.list.themes || []
            delegate: SettingRow {
                id: mine
                required property var modelData
                label: modelData.name; desc: page.list.current === modelData.key ? I18n.t("In use") : ""; cardHeight: 64
                lit: page.list.current === modelData.key; sym: "style"; reserved: 200
                Row { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    Btn { text: I18n.t("Use"); icon: ""; onClicked: page.tool(["apply", mine.modelData.key], I18n.t("Style: %1").replace("%1", mine.modelData.name)) }
                    Btn { sym: "delete"; icon: ""; text: ""; onClicked: page.tool(["delete", mine.modelData.key], I18n.t("Look removed")) } }
            }
        }
    }
}
