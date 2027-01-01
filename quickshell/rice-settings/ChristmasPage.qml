import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick

// Settings > Appearance > Christmas (V9.3.0; rice-season): one switch for all of it, and what belongs to it. The picture on top is
// the desktop it makes: the wallpaper, the lights, the snow, and every change below shows there at once.
Item {
    id: page
    property var ctl: Prefs.win
    readonly property string home: Quickshell.env("HOME")
    property bool nyOn: true
    Process { running: true; command: [page.home + "/.local/bin/rice-moments", "state"]; stdout: StdioCollector { onStreamFinished: { try { page.nyOn = JSON.parse(text).newyear !== false } catch (e) { } } } }
    // what is set (rice-season gives the defaults too); clicks show at once
    property var c: ({ on: false, lights: "twinkle", bulbs: "classic", snow: "light", caps: true, hats: true, launcher: true, settings: true, lock: true, dress: true, auto_off: true, colors: "christmas", wall: "christmas-village", until: "" })
    Process { id: stP; running: true; command: [page.home + "/.local/bin/rice-season", "state"]; stdout: StdioCollector { onStreamFinished: { try { page.c = JSON.parse(text) } catch (e) { } } } }
    Connections { target: Fest; function onCChanged() { if (!stP.running && !setP.running) stP.running = true } }
    property var todo: []
    Process { id: setP; onExited: { if (page.todo.length) page.next(); else stP.running = true } }
    function next() { const a = todo[0]; todo = todo.slice(1); setP.command = [home + "/.local/bin/rice-season"].concat(a); setP.running = true }
    function ask(a) { todo = todo.concat([a]); if (!setP.running) next() }
    function put(k, v) { const n = Object.assign({}, c); n[k] = v; c = n; ask(["set", k, v === true ? "on" : v === false ? "off" : v]) }
    function turn(on, dress) {
        const n = Object.assign({}, c)
        n.on = on
        if (on) n.dress = dress
        c = n
        Sfx.play("click")
        ask(on ? ["on", dress ? "full" : "effects"] : ["off"])
        if (ctl) ctl.status = on ? I18n.t("Merry Christmas!") : I18n.t("Everything is as it was")
    }

    FocusScope {
        id: seasonChoice
        parent: page.Window.window ? page.Window.window.contentItem : page
        anchors.fill: parent
        z: 110
        visible: opened || reveal > 0.001
        property bool opened: false
        property real reveal: opened ? 1 : 0
        Behavior on reveal {
            NumberAnimation {
                duration: M3.d(seasonChoice.opened ? 320 : 180)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: seasonChoice.opened ? M3.emph : [0.3, 0, 0.8, 0.15, 1, 1]
            }
        }
        property Item previousFocus: null
        function open() {
            previousFocus = Window.window ? Window.window.activeFocusItem : null
            opened = true
            effectsOnly.forceActiveFocus()
        }
        function close() {
            opened = false
            if (previousFocus) previousFocus.forceActiveFocus()
            previousFocus = null
        }
        Keys.onEscapePressed: close()
        Connections {
            target: page
            function onVisibleChanged() { if (!page.visible && seasonChoice.opened) seasonChoice.close() }
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: function(event) { event.accepted = true } }
        component ChoiceButton: Btn {
            id: button
            border.width: activeFocus ? 2 : 0
            border.color: primary ? M3.inkPrimary : M3.primary
            Accessible.role: Accessible.Button
            Accessible.name: text
            Accessible.onPressAction: clicked()
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            Keys.onSpacePressed: clicked()
        }
        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: 0.42 * seasonChoice.reveal
        }
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(440, parent.width - 40)
            height: choices.implicitHeight + 48
            radius: M3.sq ? 0 : 28 * M3.shapeK
            color: M3.surfaceHigh
            border.width: M3.sq ? 1 : 0
            border.color: M3.outlineVariant
            opacity: seasonChoice.reveal
            scale: 0.96 + 0.04 * seasonChoice.reveal
            transform: Translate { y: 18 * (1 - seasonChoice.reveal) }
            Column {
                id: choices
                x: 24; y: 24; width: parent.width - 48
                enabled: seasonChoice.opened
                spacing: 12
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 48; height: 48
                    radius: M3.sq ? 0 : 18 * M3.shapeK
                    color: M3.primaryContainer
                    Icon { anchors.centerIn: parent; name: "celebration"; glyph: ""; size: 24; color: M3.inkPrimaryC }
                }
                T {
                    width: parent.width; kind: "title"; font.pixelSize: 24
                    horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                    text: I18n.t("Christmas on your desktop")
                }
                T {
                    width: parent.width; wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter; color: M3.inkDim
                    text: I18n.t("Choose whether to change your wallpaper, colors and shape as well.")
                }
                Column {
                    width: parent.width; spacing: 6
                    ChoiceButton {
                        id: effectsOnly
                        width: parent.width
                        sym: "ac_unit"
                        text: I18n.t("Christmas effects only")
                        variant: "tonal"
                        KeyNavigation.tab: fullTheme
                        onClicked: { seasonChoice.close(); page.turn(true, false) }
                    }
                    ChoiceButton {
                        id: fullTheme
                        width: parent.width
                        sym: "wallpaper"
                        text: I18n.t("Effects and Christmas theme")
                        primary: true
                        KeyNavigation.tab: cancel
                        onClicked: { seasonChoice.close(); page.turn(true, true) }
                    }
                }
                ChoiceButton {
                    id: cancel
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: I18n.t("Cancel")
                    variant: "text"
                    KeyNavigation.tab: effectsOnly
                    onClicked: seasonChoice.close()
                }
            }
        }
    }
    readonly property bool holdPage: setP.running                 // (it may still be painting: the page stays until it is done)
    function pic(n) { return "file://" + (wallsAt !== "" ? wallsAt : home + "/Pictures/Wallpapers") + "/" + n + ".jpg" }
    property string wallsAt: ""
    Process { running: true; command: ["bash", "-c", "p=$(\"$HOME/.local/bin/rice-theme\" picture christmas-village.jpg) && dirname \"$p\""]; stdout: StdioCollector { onStreamFinished: page.wallsAt = text.trim() } }

    readonly property var walls: [["christmas-village", "Village"], ["christmas-shapes", "Shapes"], ["christmas-baubles", "Baubles"], ["christmas-snow", "Snow"]]
    readonly property var tones: [["christmas", "Red", "#ff8a80", "#8c1d18"], ["forest", "Pine", "#8fd694", "#1f5a2c"], ["gold", "Gold", "#f1c45c", "#5f4400"], ["arctic", "Ice", "#9fd3e3", "#1c4d5b"]]
    component Pick: Rectangle {
        property bool on: false
        radius: M3.sq ? 0 : 24; color: "transparent"; border.width: on ? 3 : 0; border.color: M3.primary
        Rectangle { visible: parent.on; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10; width: 28; height: 28; radius: M3.sq ? 0 : 14; color: M3.primary
            Icon { anchors.centerIn: parent; name: "check"; glyph: ""; size: 17; color: M3.inkPrimary } }
    }

    PageScroll {
        anchors.fill: parent

        // ---------- the picture of it, and the switch ----------
        Item {
            width: parent.width; height: Math.max(250, Math.min(360, width * 0.42))
            ClippingRectangle {
                id: show
                anchors.fill: parent; radius: M3.sq ? 0 : 32 * M3.shapeK; color: M3.primaryContainer
                Image { id: sceneA; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 1280; source: page.wallsAt !== "" ? page.pic(page.c.wall) : ""
                    opacity: status === Image.Ready ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 320 } } }
                Rectangle { anchors.fill: parent; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.rgba(0.05, 0.02, 0.05, 0.82) } GradientStop { position: 0.5; color: Qt.rgba(0.05, 0.02, 0.05, 0.42) } GradientStop { position: 0.85; color: "transparent" } } }
                Snowfall { anchors.fill: parent; visible: page.c.snow !== "off"; thick: page.c.snow === "full"; running: page.visible && Prefs.moves; speed: Prefs.flow }
                FairyLights { visible: page.c.lights !== "off"; x: -10; y: -3; width: parent.width + 20; bulbs: page.c.bulbs; still: page.c.lights === "still" }
            }
            Image { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 22; anchors.bottomMargin: -6; height: parent.height * 0.62; width: height * 0.66
                visible: parent.width > 720; source: Fest.art(page.c.wall === "christmas-village" ? "gift.png" : "snowman.png"); fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true
                transformOrigin: Item.Bottom; rotation: 0
                SequentialAnimation on rotation { running: page.visible && page.c.on && Prefs.moves; loops: Animation.Infinite; NumberAnimation { to: 3.5; duration: 1900; easing.type: Easing.InOutSine } NumberAnimation { to: -3.5; duration: 1900; easing.type: Easing.InOutSine } } }
            Column {
                x: 34; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 8; width: Math.min(parent.width - 68, 460); spacing: 8
                T { kind: "title"; width: parent.width; wrapMode: Text.WordWrap; text: page.c.on ? I18n.t("Merry Christmas!") : I18n.t("Christmas on your desktop"); color: "white"; font.pixelSize: 34; font.weight: Font.Bold }
                T { kind: "reading"; width: parent.width; wrapMode: Text.WordWrap; color: Qt.rgba(1, 1, 1, 0.86); font.pixelSize: 14
                    text: page.c.on ? I18n.t("When you turn it off, your colors, your wallpaper and your shape come back.") : I18n.t("Lights on the bar, falling snow, snow on the cards, red hats, and colors and a wallpaper to go with it.") }
                Item { width: 1; height: 4 }
                Rectangle {
                    id: big
                    width: bigR.implicitWidth + 52; height: 52; radius: M3.sq ? 0 : (bm.pressed ? 16 : 26)
                    color: page.c.on ? Qt.rgba(1, 1, 1, bm.containsMouse ? 0.3 : 0.2) : (bm.containsMouse ? "#ffffff" : "#fff3e0")
                    Behavior on radius { NumberAnimation { duration: 180 } }
                    Behavior on color { ColorAnimation { duration: 160 } }
                    Row { id: bigR; anchors.centerIn: parent; spacing: 10
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: page.c.on ? "undo" : "celebration"; glyph: ""; size: 21; color: page.c.on ? "white" : "#8c1d18" }
                        T { anchors.verticalCenter: parent.verticalCenter; text: page.c.on ? I18n.t("Take it down") : I18n.t("Turn it on"); font.pixelSize: 16; font.weight: Font.DemiBold; color: page.c.on ? "white" : "#8c1d18" } }
                    MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: !stP.running && !setP.running; onClicked: page.c.on ? page.turn(false) : seasonChoice.open() }
                }
            }
        }

        ToggleRow { sym: "event_available"; label: I18n.t("Takes itself down after the 6th of January"); desc: I18n.t("Then everything is as it was before"); checked: page.c.auto_off; dflt: true; onToggled: function(v) { page.put("auto_off", v) } }

        // ---------- V9.6.1: New Year's Eve (Moments.qml in the desktop shell; it does not need the Christmas switch) ----------
        SectionTitle { text: I18n.t("New Year's Eve"); sym: "celebration"; sub: I18n.t("Without the switch above too. A game or a film on the whole screen is left alone.") }
        ToggleRow { sym: "timer"; label: I18n.t("Count down to midnight"); desc: I18n.t("The last hour on the island, the last ten seconds big, then fireworks"); checked: page.nyOn; dflt: true
            onToggled: function(v) { page.nyOn = v; Quickshell.execDetached([page.home + "/.local/bin/rice-moments", "set", "newyear", v ? "on" : "off"]) } }
        Btn { text: I18n.t("See it now"); sym: "play_arrow"; icon: "\uf04b"; onClicked: { Quickshell.execDetached([page.home + "/.local/bin/rice-moments", "try", "newyear"]); if (page.ctl) page.ctl.status = I18n.t("Thirteen seconds to go") } }

        // ---------- colors and wallpaper ----------
        SectionTitle { text: I18n.t("Colors and wallpaper"); sym: "palette"; sub: I18n.t("Yours are kept, and they come back.") }
        ToggleRow { sym: "wallpaper"; lit: page.c.dress; label: I18n.t("Christmas colors and a wallpaper"); desc: I18n.t("Off: only the lights, the snow and the hats, on your own look"); checked: page.c.dress; dflt: true; onToggled: function(v) { page.put("dress", v) } }
        Row {
            id: wr
            width: parent.width; spacing: 12
            opacity: page.c.dress ? 1 : 0.45; enabled: page.c.dress
            Repeater {
                model: page.walls
                delegate: Item {
                    id: wt
                    required property var modelData
                    readonly property bool on: page.c.wall === modelData[0]
                    width: (wr.width - 36) / 4; height: width * 0.6 + 30
                    scale: wm.pressed ? 0.97 : 1; Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    RoundImage { width: parent.width; height: parent.width * 0.6; cornerRadius: 24; res: 520; source: page.wallsAt !== "" ? page.pic(wt.modelData[0]) : "" }
                    Pick { width: parent.width; height: parent.width * 0.6; on: wt.on }
                    T { y: parent.height - 22; anchors.horizontalCenter: parent.horizontalCenter; text: I18n.t(wt.modelData[1]); font.pixelSize: 13; font.weight: wt.on ? Font.Bold : Font.Medium; color: wt.on ? M3.ink : M3.inkDim }
                    MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); page.put("wall", wt.modelData[0]) } }
                }
            }
        }
        Row {
            id: tr
            width: parent.width; spacing: 12
            opacity: page.c.dress ? 1 : 0.45; enabled: page.c.dress
            Repeater {
                model: page.tones
                delegate: Rectangle {
                    id: tn
                    required property var modelData
                    readonly property bool on: page.c.colors === modelData[0]
                    width: (tr.width - 36) / 4; height: 60; radius: M3.sq ? 0 : (on ? 30 : 20)
                    Behavior on radius { NumberAnimation { duration: M3.d(300); easing.type: M3.springy; easing.overshoot: 1.6 * Prefs.bounce } }
                    color: on ? modelData[3] : (tm.containsMouse ? M3.cardHi : M3.card); Behavior on color { ColorAnimation { duration: 180 } }
                    Blob { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; kind: "cookie6"; color: tn.modelData[2]; rotation: tn.on ? 60 : 0; Behavior on rotation { NumberAnimation { duration: 620; easing.type: Easing.OutBack } }
                        Icon { visible: tn.on; anchors.centerIn: parent; rotation: -parent.rotation; name: "check"; glyph: ""; size: 17; color: tn.modelData[3] } }
                    T { x: 60; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 72; elide: Text.ElideRight; text: I18n.t(tn.modelData[1]); font.pixelSize: 14; font.weight: Font.DemiBold; color: tn.on ? "white" : M3.ink }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); page.put("colors", tn.modelData[0]) } }
                }
            }
        }

        // ---------- lights ----------
        SectionTitle { text: I18n.t("Lights"); sym: "wb_incandescent"; sub: I18n.t("On the bar, along the launcher and on top of this window") }
        SegRow { sym: "flare"; label: I18n.t("The lights"); options: [{ label: I18n.t("They twinkle"), value: "twinkle" }, { label: I18n.t("They shine"), value: "still" }, { label: I18n.t("Off"), value: "off" }]; current: page.c.lights; dflt: "twinkle"
            onChosen: function(v) { page.put("lights", v) } }
        Grid {
            id: bg
            width: parent.width; columns: 2; spacing: 12
            visible: page.c.lights !== "off"
            Repeater {
                model: [["classic", "Many colors"], ["gold", "Warm white"], ["ice", "Ice"], ["candy", "Red and white"]]
                delegate: Rectangle {
                    id: bt
                    required property var modelData
                    readonly property bool on: page.c.bulbs === modelData[0]
                    width: (bg.width - 12) / 2; height: 86; radius: M3.sq ? 0 : 24; clip: true
                    color: M3.light ? "#2a2d35" : (bbm.containsMouse ? M3.cardHi : M3.card); border.width: on ? 3 : 0; border.color: M3.primary
                    FairyLights { x: 14; y: 10; width: parent.width - 28; bulbs: bt.modelData[0]; still: page.c.lights === "still" }
                    T { x: 20; y: 56; text: I18n.t(bt.modelData[1]); font.pixelSize: 13; font.weight: bt.on ? Font.Bold : Font.Medium; color: M3.light ? "white" : M3.ink }
                    MouseArea { id: bbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); page.put("bulbs", bt.modelData[0]) } }
                }
            }
        }

        // ---------- snow ----------
        SectionTitle { text: I18n.t("Snow"); sym: "ac_unit"; sub: I18n.t("It falls on the empty desktop and rests while windows cover it") }
        SegRow { sym: "weather_snowy"; label: I18n.t("Falling snow"); options: [{ label: I18n.t("Off"), value: "off" }, { label: I18n.t("A little"), value: "light" }, { label: I18n.t("A lot"), value: "full" }]; current: page.c.snow; dflt: "light"
            onChosen: function(v) { page.put("snow", v) } }
        ToggleRow { sym: "web_asset"; label: I18n.t("Snow on your windows"); desc: I18n.t("It gathers on their top edge. Sweep it off with the mouse, or drag the window away and it falls down"); checked: page.c.pile_win === true; dflt: false; onToggled: function(v) { page.put("pile_win", v) } }
        ToggleRow { sym: "widgets"; label: I18n.t("Snow on your widgets"); desc: I18n.t("The same on the music player, the calendar and the other cards, not on the clock"); checked: page.c.pile_wid === true; dflt: false; onToggled: function(v) { page.put("pile_wid", v) } }
        ToggleRow { sym: "battery_saver"; label: I18n.t("Rest on battery"); desc: I18n.t("No falling snow and no twinkling until the charger is in. Off: it goes on, a little lighter"); checked: page.c.rest_batt === true; dflt: false; onToggled: function(v) { page.put("rest_batt", v) } }
        ToggleRow { sym: "landscape"; label: I18n.t("Fresh snow on the cards"); desc: I18n.t("On the bar, the dock, notifications and the control center"); checked: page.c.caps; dflt: true; onToggled: function(v) { page.put("caps", v) } }

        // ---------- where ----------
        SectionTitle { text: I18n.t("Where"); sym: "select_all" }
        ToggleRow { sym: "apps"; label: I18n.t("In the launcher"); checked: page.c.launcher; dflt: true; onToggled: function(v) { page.put("launcher", v) } }
        ToggleRow { sym: "settings"; label: I18n.t("In Settings"); checked: page.c.settings; dflt: true; onToggled: function(v) { page.put("settings", v) } }
        ToggleRow { sym: "lock"; label: I18n.t("On the lock screen"); checked: page.c.lock; dflt: true; onToggled: function(v) { page.put("lock", v) } }
        ToggleRow { sym: "face"; label: I18n.t("Red hats"); desc: I18n.t("On the logo of the bar, the search and your picture"); checked: page.c.hats; dflt: true; onToggled: function(v) { page.put("hats", v) } }

    }
}
