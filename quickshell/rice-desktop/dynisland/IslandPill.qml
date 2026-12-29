import QtQuick
import qs

Rectangle {
    id: bg
    required property var isl
    readonly property real idleWidth: idleRow.implicitWidth
    readonly property real recordWidth: recRow.implicitWidth
    readonly property real workspaceWidth: wsStrip.width
    anchors.fill: parent
    HoverHandler { id: pointer }
    readonly property alias hovering: pointer.hovered
    // Draw the island and its card edge to edge so their translucent surfaces never overlap.
    visible: !isl.ghost
    radius: Look.sq ? 0 : (height / 2)
    readonly property real oL: isl.bar && !isl.flatRest ? isl.bar.outOf(isl, false) : radius
    readonly property real oR: isl.bar && !isl.flatRest ? isl.bar.outOf(isl, true) : radius
    topLeftRadius: isl.down ? radius : oL; topRightRadius: isl.down ? radius : oR
    bottomLeftRadius: isl.down ? oL : radius; bottomRightRadius: isl.down ? oR : radius
    // inside the notch or a pill with modules it has no color of its own (no darker band)
    color: isl.flatRest ? Qt.rgba(isl.fill.r, isl.fill.g, isl.fill.b, 0) : isl.fill
    clip: true
    // the whole island: left click the month, right click the system, the wheel the volume;
    // it works whatever the island shows (the recording's buttons and the volume line sit on top of it)
    MouseArea {
        anchors.fill: parent; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
        // (V9.1.7: the cards that pour out of the bar in every style; before, the Flow bar alone had them)
        onClicked: function(m) { Sfx.play("click"); isl.bar.popAt(isl, m.button === Qt.RightButton ? "system" : isl.clickKind) }
        onWheel: function(e) { Vol.nudge(isl.bar.sink, Look.notches(e) * 0.04) }
    }

    Rectangle {
        anchors.top: parent.top; anchors.right: parent.right
        anchors.topMargin: 7; anchors.rightMargin: 9
        width: 5; height: 5; radius: width / 2
        color: isl.pal ? isl.pal.primary : "white"
        opacity: isl.noteDot ? 0.9 : 0
        visible: opacity > 0
        z: 8
        Behavior on opacity { NumberAnimation { duration: 180 } }
    }

    // ---------- idle: the time ----------
    IslandFace {
        isl: bg.isl
        name: "idle"; keepMeasured: true; width: isl.rest; height: isl.bh
        Row {
            id: idleRow
            // on whole pixels, so the time is sharp and sits straight in the middle
            x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2)
            spacing: 9
            ShapeImage { visible: Player.playing; width: 22; height: 22; anchors.verticalCenter: parent.verticalCenter
                kind: Look.shape; source: Player.art; empty: isl.pal ? isl.pal.container : "#333"; fallbackColor: isl.pal ? isl.pal.inkContainer : "#ccc"
            }
            // the date (as the bar's Date module) and the time in a pill in your key color
            Text { visible: isl.showDate; anchors.verticalCenter: parent.verticalCenter
                text: isl.bar ? Tr.loc.dayName(isl.bar.now.getDay(), Locale.ShortFormat) + ", " + isl.bar.two(isl.bar.now.getDate()) + "/" + isl.bar.two(isl.bar.now.getMonth() + 1) : ""
                color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
            Rectangle { visible: isl.showDate; anchors.verticalCenter: parent.verticalCenter
                width: tp.implicitWidth + 18; height: isl.bh - 14; radius: Look.sq ? 0 : (height / 2); color: isl.pal ? isl.pal.primary : "#8f8"
                Text { id: tp; anchors.centerIn: parent; text: isl.bar ? isl.bar.timeText : ""; color: isl.pal ? isl.pal.inkPrimary : "black"
                    font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.DemiBold } }
            Text { visible: !isl.showDate; anchors.verticalCenter: parent.verticalCenter; text: isl.bar ? isl.bar.timeText : ""
                color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
            Row {
                visible: isl.cfg.island_weather !== false && isl.wTemp !== ""
                anchors.verticalCenter: parent.verticalCenter; spacing: 4
                // a solid weather glyph (Nerd Font), fully in your key color
                Text { anchors.verticalCenter: parent.verticalCenter; text: isl.wGlyph(isl.wCond); font.family: Fonts.icons; font.pixelSize: 15
                    color: isl.pal ? isl.pal.primary : "white" }
                Text { anchors.verticalCenter: parent.verticalCenter; text: isl.wTemp.replace(/[CF]$/, ""); color: isl.pal ? isl.pal.dim : "#aaa"
                    font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
            }
            PlaybackMark { color: isl.pal ? isl.pal.primary : "white"; visible: Player.playing; anchors.verticalCenter: parent.verticalCenter; h: 14 }
            // V9.6.1: the last hour of the year
            Rectangle { visible: Moments.soon; anchors.verticalCenter: parent.verticalCenter; width: nyR.implicitWidth + 18; height: isl.bh - 14; radius: Look.sq ? 0 : height / 2; color: isl.pal ? isl.pal.container : "#333"
                Row { id: nyR; anchors.centerIn: parent; spacing: 5
                    MIcon { anchors.verticalCenter: parent.verticalCenter; size: 14; filled: true; name: "celebration"; glyph: String.fromCodePoint(0xF0590); color: isl.pal ? isl.pal.inkContainer : "white" }
                    Text { anchors.verticalCenter: parent.verticalCenter; width: Math.ceil(nyM.advanceWidth); text: Moments.clock; color: isl.pal ? isl.pal.inkContainer : "white"; font: nyM.font }
                    TextMetrics { id: nyM; text: "00:00"; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.Bold } } }
        }
    }

    // ---------- rec: the screen is being recorded ----------
    IslandFace {
        isl: bg.isl
        name: "rec"; width: Math.max(isl.rest, recRow.implicitWidth + 30); height: isl.bh
        Row {
            id: recRow
            anchors.centerIn: parent
            spacing: 12
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; radius: Look.sq ? 0 : (6); color: "#ff5a5a"
                SequentialAnimation on opacity { running: isl.pillMode === "rec"; loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 700 } NumberAnimation { to: 1; duration: 700 } } }
            Text { anchors.verticalCenter: parent.verticalCenter; text: isl.bar ? isl.bar.recTime : ""
                color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.numbers; font.pixelSize: 14; font.weight: Font.Medium }
            Item { width: 24; height: 24; anchors.verticalCenter: parent.verticalCenter
                MIcon { anchors.centerIn: parent; size: 17; name: isl.micMuted ? "mic_off" : "mic"
                    glyph: String.fromCodePoint(isl.micMuted ? 0xF036D : 0xF036C); color: isl.micMuted ? Look.bad : (isl.pal ? isl.pal.fg : "white") }
                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                    onClicked: isl.bar.run("\"$HOME/.local/bin/rice-volume\" mic") } }
            Item { width: 24; height: 24; anchors.verticalCenter: parent.verticalCenter
                Rectangle { anchors.centerIn: parent; width: 13; height: 13; radius: Look.sq ? 0 : (4); color: "transparent"; border.width: 2; border.color: Look.bad }
                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                    // V6.80: the stop button stopped nothing since V6.56: recOn became the shared state (BarSvc), read-only
                    // on the bar, so setting it threw before the stop ran. The command goes first now
                    onClicked: { isl.bar.run("\"$HOME/.local/bin/rice-hotcorner\" record stop"); BarSvc.recOn = false } } }
        }
    }

    // ---------- volume / microphone ----------
    IslandFace {
        isl: bg.isl
        name: isl.mode === "mic" ? "mic" : "volume"; width: Math.min(isl.levelW, isl.width); height: isl.bh
        Row {
            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 16
            spacing: 10
            Item { width: isl.bh - 10; height: width; anchors.verticalCenter: parent.verticalCenter
                Blob { anchors.fill: parent; kind: Look.shape; color: isl.pal ? isl.pal.primary : "white" }
                MIcon { anchors.centerIn: parent; size: 16; filled: true; color: isl.pal ? isl.pal.inkPrimary : "black"
                    name: isl.mode === "mic" ? (isl.micMuted ? "mic_off" : "mic") : (isl.muted ? "volume_off" : (isl.vol < 0.5 ? "volume_down" : "volume_up"))
                    glyph: "" } }
            IslandLevel {
                readonly property bool mic: isl.mode === "mic"
                visible: !mic || !isl.micMuted
                width: Math.max(0, parent.width - isl.bh - 48); height: 18; anchors.verticalCenter: parent.verticalCenter
                value: mic ? isl.micPercent / 100 : isl.muted ? 0 : isl.volumePercent / 100; seekable: true
                color: isl.pal ? isl.pal.primary : "white"; track: isl.pal ? isl.pal.track : "#444"
                onMoved: function(v) { if (mic) { isl.setMic(v) } else { Vol.set(isl.bar.sink, v); isl.show("volume", 1600) } }
            }
            Text { visible: isl.mode === "mic" && isl.micMuted; width: Math.max(0, parent.width - isl.bh - 48); anchors.verticalCenter: parent.verticalCenter
                text: Tr.t("Microphone off"); color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
            Text { width: 30; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; visible: isl.mode !== "mic" || !isl.micMuted
                text: isl.mode === "mic" ? isl.micPercent : isl.muted ? "0" : isl.volumePercent; color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.Medium }
        }
    }

    // ---------- V8.20: the brightness: a sun whose rays grow with it, and the same wavy level ----------
    IslandFace {
        isl: bg.isl
        id: brFace
        name: "bright"; width: Math.min(isl.levelW, isl.width); height: isl.bh
        readonly property real v: Math.max(0, Bright.pct) / 100
        readonly property real shown: v
        Row {
            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 16
            spacing: 10
            Item { width: isl.bh - 10; height: width; anchors.verticalCenter: parent.verticalCenter
                Blob { anchors.fill: parent; kind: Look.shape; color: isl.pal ? isl.pal.primary : "white" }
                SunMark { anchors.centerIn: parent; width: Math.round(parent.width * 0.68); height: width; v: brFace.shown; color: isl.pal ? isl.pal.inkPrimary : "black" } }
            IslandLevel {
                width: Math.max(0, parent.width - isl.bh - 48); height: 18; anchors.verticalCenter: parent.verticalCenter
                value: brFace.shown; seekable: true
                color: isl.pal ? isl.pal.primary : "white"; track: isl.pal ? isl.pal.track : "#444"
                onMoved: function(v) { Bright.put(v * 100); isl.show("bright", 1600) }
            }
            Text { width: 30; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight
                text: Math.max(0, Bright.pct); color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.Medium }
        }
    }

    // ---------- the charger: plugged in or out ----------
    // plugged in: the bolt pops in with two rings spreading from it, a glow sweeps through the island,
    // the bar fills up to the battery level and the number counts up. Unplugged: the bolt drops out, the
    // battery icon falls in with a small bounce, the bar shows what is left.
    IslandFace {
        isl: bg.isl
        id: chgFace
        name: "charge"; width: 340; height: isl.bh
        readonly property bool on: isl.plugged
        readonly property color green: isl.pal ? isl.pal.primary : "#9be08f"       // (V9.1.3: your wallpaper's color)
        readonly property color tone: on ? green : (isl.bar && isl.bar.battPct <= 15 ? Look.bad : (isl.pal ? isl.pal.primary : "white"))
        property real fillV: 0          // the bar, 0..1
        property real shown: 0          // the number
        property real pop: 1            // the icon's size
        property real ring: 1           // 0..1: the rings spreading
        property real sweep: 1          // 0..1: the glow going through
        onActChanged: if (act) { chgAnim.stop(); chgAnim.start() }
        readonly property real pct: isl.bar ? isl.bar.battPct : 0
        onPctChanged: if (!chgAnim.running) { fillV = pct / 100; shown = pct }
        ParallelAnimation {
            id: chgAnim
            SequentialAnimation {
                PropertyAction { target: chgFace; property: "pop"; value: 0.2 }
                PauseAnimation { duration: 120 }
                NumberAnimation { target: chgFace; property: "pop"; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 3 }
            }
            SequentialAnimation {
                PropertyAction { target: chgFace; property: "ring"; value: 0 }
                PauseAnimation { duration: 160 }
                NumberAnimation { target: chgFace; property: "ring"; to: 1; duration: 1100; easing.type: Easing.OutCubic }
            }
            SequentialAnimation {
                PropertyAction { target: chgFace; property: "sweep"; value: 0 }
                PauseAnimation { duration: 220 }
                NumberAnimation { target: chgFace; property: "sweep"; to: 1; duration: 1300; easing.type: Easing.InOutQuad }
            }
            SequentialAnimation {
                PropertyAction { target: chgFace; property: "fillV"; value: chgFace.on ? 0 : chgFace.pct / 100 }
                PropertyAction { target: chgFace; property: "shown"; value: chgFace.on ? 0 : chgFace.pct }
                PauseAnimation { duration: 200 }
                ParallelAnimation {
                    NumberAnimation { target: chgFace; property: "fillV"; to: chgFace.pct / 100; duration: 1200; easing.type: Easing.OutCubic }
                    NumberAnimation { target: chgFace; property: "shown"; to: chgFace.pct; duration: 1200; easing.type: Easing.OutCubic }
                }
            }
        }
        // the glow that goes through once: drawn as a round, soft-ended pill (a Rectangle with a gradient
        // ignores its radius and showed square ends), then only moved
        Canvas {
            id: glow
            visible: chgFace.on && chgFace.sweep > 0 && chgFace.sweep < 1
            width: 110; height: parent.height - 12; y: 6
            x: 8 + (parent.width - 16 - width) * chgFace.sweep
            opacity: Math.sin(Math.PI * chgFace.sweep) * 0.8
            onPaint: {
                const c = getContext("2d"); c.reset()
                const w = width, h = height, r = h / 2
                c.beginPath(); c.moveTo(r, 0); c.lineTo(w - r, 0); c.arc(w - r, r, r, -Math.PI / 2, Math.PI / 2)
                c.lineTo(r, h); c.arc(r, r, r, Math.PI / 2, Math.PI * 1.5); c.closePath(); c.clip()
                const g = c.createLinearGradient(0, 0, w, 0)
                g.addColorStop(0, "rgba(155,224,143,0)"); g.addColorStop(0.5, "rgba(155,224,143,0.85)"); g.addColorStop(1, "rgba(155,224,143,0)")
                c.fillStyle = g; c.fillRect(0, 0, w, h)
            }
            Component.onCompleted: requestPaint()
        }
        Row {
            anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 16
            spacing: 10
            Item { width: isl.bh - 10; height: width; anchors.verticalCenter: parent.verticalCenter
                // two rings spreading out of the icon
                Repeater {
                    model: 2
                    delegate: Rectangle {
                        required property int index
                        readonly property real r: Math.max(0, Math.min(1, chgFace.ring * 1.25 - index * 0.25))
                        visible: chgFace.on && r > 0 && r < 1
                        anchors.centerIn: parent
                        width: parent.width * (1 + 0.32 * r); height: width; radius: Look.sq ? 0 : (width / 2)
                        color: "transparent"; border.width: 2; border.color: chgFace.green
                        opacity: (1 - r) * 0.9
                    }
                }
                Blob { anchors.fill: parent; kind: Look.shape; scale: 0.85 + 0.15 * chgFace.pop
                    color: chgFace.on ? chgFace.green : (isl.pal ? isl.pal.container : "#333")
                    Behavior on color { ColorAnimation { duration: 300 } } }
                MIcon { anchors.centerIn: parent; size: 16; filled: true; glyph: ""
                    name: chgFace.on ? "bolt" : (chgFace.pct <= 15 ? "battery_alert" : "battery_full")
                    scale: chgFace.pop; rotation: (1 - chgFace.pop) * (chgFace.on ? -40 : 25)
                    color: chgFace.on ? "#0f2a0c" : (isl.pal ? isl.pal.inkContainer : "white") }
            }
            Column {
                width: parent.width - isl.bh - 66; anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Text { text: chgFace.on ? (chgFace.pct >= 99 ? Tr.t("Fully charged") : Tr.t("Charging")) : Tr.t("On battery")
                    color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium }
                Rectangle {
                    width: parent.width; height: 5; radius: Look.sq ? 0 : (2.5)
                    color: isl.pal ? isl.pal.track : "#444"
                    Rectangle {
                        width: Math.max(height, parent.width * chgFace.fillV); height: parent.height; radius: Look.sq ? 0 : (2.5); clip: true
                        color: chgFace.tone
                        Behavior on color { ColorAnimation { duration: 300 } }
                        // a light that runs along the bar while it charges
                        Rectangle {
                            visible: chgFace.on && chgFace.act
                            width: 16; height: parent.height; radius: Look.sq ? 0 : (height / 2)
                            property real k: 0
                            x: (parent.width - width) * k
                            color: "white"
                            opacity: Math.sin(Math.PI * k) * 0.55
                            NumberAnimation on k { from: 0; to: 1; duration: 1100; loops: Animation.Infinite; running: chgFace.on && chgFace.act }
                        }
                    }
                }
            }
            Text { width: 40; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight
                text: Math.round(chgFace.shown) + "%"; color: chgFace.on ? chgFace.green : (isl.pal ? isl.pal.fg : "white")
                font.family: Fonts.numbers; font.pixelSize: 14; font.weight: Font.DemiBold }
        }
    }

    // ---------- workspace ----------
    IslandFace {
        isl: bg.isl
        name: "ws"; width: isl.tw; height: isl.bh
        Row {
            id: wsRow
            anchors.centerIn: parent
            spacing: 7
            Text { visible: implicitWidth + wsStrip.width + 34 <= isl.rest; anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Workspace"); color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium; rightPadding: 4 }
            // V6.80: the bar's own workspaces (WsStrip.qml): every style and the Animation of Settings > Bar
            // (it showed only dots or numbers for the newer styles, and its own fixed movement)
            Loader {
                id: wsStrip
                anchors.verticalCenter: parent.verticalCenter
                active: isl.bar !== null && isl.bar !== undefined
                sourceComponent: WsStrip { host: isl.bar; h: isl.bh; interactive: false }
            }
        }
    }

}
