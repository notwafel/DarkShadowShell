import QtQuick
import Quickshell

// V8.10: one tile of the control center (CcGrid.qml) in the size it was given: w x h cells.
Item {
    id: t
    property var cc: null
    property string k: ""
    property var def: ["", "", [1, 1], [1, 1], [1, 1]]
    property int w: 1
    property int h: 1
    property bool live: true
    readonly property bool slider: k === "volume" || k === "bright" || k === "mic"
    readonly property bool up: slider && height > width          // it stands
    readonly property bool sinkM: cc.sink && cc.sink.audio ? cc.sink.audio.muted : false
    readonly property bool srcM: cc.source && cc.source.audio ? cc.source.audio.muted : false
    readonly property real val: k === "volume" ? Vol.of(cc.sink) : (k === "bright" ? Math.max(0, cc.bright) / 100 : (cc.source && cc.source.audio ? cc.source.audio.volume : 0))
    readonly property bool off: k === "volume" ? sinkM : (k === "mic" ? srcM : false)
    function put(v) {
        v = Math.max(0, Math.min(1, v))
        if (k === "volume") Vol.set(cc.sink, v)
        else if (k === "bright") { Bright.put(v * 100) }
        else if (cc.source && cc.source.audio) { cc.source.audio.muted = false; cc.source.audio.volume = v }
    }
    readonly property bool on: {
        switch (k) {
        case "wifi": return cc.sv.wifi === true
        case "bluetooth": return cc.sv.bluetooth === true
        case "dnd": return cc.nf && cc.nf.shellMode ? cc.nf.dnd : cc.sv.dnd === true
        case "nightlight": case "awake": case "airplane": case "vpn": return cc.sv[k] === true
        case "record": return cc.recording
        case "tone": return Look.light
        case "mode": return ModeSvc.on !== ""
        case "profile": return cc.sv.profile === "performance"
        }
        return false
    }
    readonly property string icon: {
        switch (k) {
        case "volume": return sinkM ? "volume_off" : (val < 0.4 ? "volume_down" : "volume_up")
        case "mic": return srcM ? "mic_off" : "mic"
        case "wifi": return on ? "wifi" : "wifi_off"
        case "bluetooth": return on ? (cc.btDev !== "" ? "bluetooth_connected" : "bluetooth") : "bluetooth_disabled"
        case "tone": return on ? "light_mode" : "dark_mode"
        case "mode": return ModeSvc.cur ? ModeSvc.cur.icon : def[1]
        case "record": return on ? "stop_circle" : def[1]
        case "profile": return cc.sv.profile === "performance" ? "bolt" : (cc.sv.profile === "power-saver" ? "eco" : "balance")
        case "battery": return cc.charging ? "battery_charging_full" : (cc.battPct < 20 ? "battery_1_bar" : cc.battPct < 50 ? "battery_3_bar" : cc.battPct < 85 ? "battery_5_bar" : "battery_full")
        }
        return def[1]
    }
    readonly property string label: {
        switch (k) {
        case "wifi": return on && cc.ssid !== "" ? cc.ssid : "Wi-Fi"
        case "bluetooth": return on && cc.btDev !== "" ? cc.btDev : "Bluetooth"
        case "record": return on ? cc.recTime : Tr.t("Record")
        case "vpn": return on && cc.sv.vpn_name ? cc.sv.vpn_name : "VPN"
        case "battery": return cc.battPct + "%"
        case "mode": return ModeSvc.cur ? ModeSvc.nameOf(ModeSvc.cur) : Tr.t("Modes")
        case "weather": return cc.wx ? cc.wx.temp + "°" : Tr.t("Weather")
        }
        return Tr.t(def[0])
    }
    readonly property string sub: {
        switch (k) {
        case "wifi": return on ? (cc.ssid !== "" ? Tr.t("Connected") : Tr.t("On")) : Tr.t("Off")
        case "bluetooth": return on ? (cc.btDev !== "" ? Tr.t("Connected") : Tr.t("On")) : Tr.t("Off")
        case "profile": return cc.sv.profile === "performance" ? Tr.t("Performance") : (cc.sv.profile === "power-saver" ? Tr.t("Power saver") : Tr.t("Balanced"))
        case "battery": return cc.charging ? Tr.t("Charging") : Tr.t("On battery")
        case "weather": return cc.wx ? Tr.wx(cc.wx.cond) : ""
        case "mode": return ModeSvc.cur ? Tr.t("Mode is on") : Tr.t("Pick one")
        case "vpn": return on ? Tr.t("Connected") : (cc.sv.have && cc.sv.have.vpn === false ? Tr.t("Add one") : Tr.t("Off"))
        case "dnd": case "nightlight": case "awake": case "airplane": case "tone": return on ? Tr.t("On") : Tr.t("Off")
        }
        return ""
    }
    readonly property bool more: k === "wifi" || k === "bluetooth" || k === "vpn"
    function go() {
        // no VPN yet: the page where you add one
        if (k === "vpn" && !(cc.sv.have && cc.sv.have.vpn === true)) { Sfx.play("click"); goMore(); return }
        switch (k) {
        case "wifi": case "bluetooth": case "dnd": case "nightlight": case "awake": case "airplane": case "vpn": Sfx.play(on ? "switch-off" : "switch-on"); cc.flip(k); return
        }
        Sfx.play("click")
        switch (k) {
        case "record": cc.bin(["rice-hotcorner", "record", cc.recording ? "stop" : "full"]); if (cc.recording) cc.recording = false; else cc.hide(); break
        case "tone": cc.bin(["rice-tone", "toggle"]); break
        case "mode": cc.hide(); cc.bin(["rice-modes", "open"]); break
        case "shot": cc.hide(); cc.shotSoon(); break
        case "profile": cc.nextProfile(); break
        case "battery": cc.hide(); cc.bin(["rice-battery", "menu", String(Math.round(cc.sw - 230))]); break
        case "terminal": cc.hide(); cc.bin(["rice-term"]); break
        case "files": cc.hide(); cc.bin(["rice-app", "files"]); break
        case "picker": cc.hide(); cc.sh("sleep 0.4; hyprpicker -a >/dev/null 2>&1 &"); break
        case "wallpaper": cc.hide(); cc.bin(["rice-dashboard", "wallpaper"]); break
        case "lock": cc.hide(); cc.bin(["rice-lock", "now"]); break
        case "weather": cc.hide(); cc.sh("echo \"$(date +%s%N) weather " + Math.round(cc.sw - 230) + "\" > \"$HOME/.cache/rice/barpop-open\""); break
        }
    }
    function goMore() {
        cc.hide()
        if (k === "vpn") { cc.sh("echo \"$(date +%s%N) wifi " + Math.round(cc.sw - 300) + " 2\" > \"$HOME/.cache/rice/barpop-open\""); return }
        cc.bin([k === "wifi" ? "rice-wifi" : "rice-bluetooth", String(Math.round(cc.sw - 300))])
    }

    readonly property color ink: on ? cc.inkPrimary : cc.fg
    readonly property color ink2: on ? Qt.rgba(cc.inkPrimary.r, cc.inkPrimary.g, cc.inkPrimary.b, 0.72) : cc.dim

    // ---------- a switch or a button ----------
    Rectangle {
        id: face
        anchors.fill: parent
        visible: !t.slider && t.k !== "media"
        // on: the corners close in; pressed: more
        radius: Look.sq ? 0 : (ma.pressed ? 16 : (t.on ? 24 : Math.min(35, Math.min(width, height) / 2)))
        color: t.on ? t.cc.primary : (ma.containsMouse ? t.cc.cardHi : t.cc.card)
        scale: ma.pressed ? 0.96 : 1
        Behavior on radius { NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 1.8 } }
        Behavior on color { ColorAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 130 } }
        // V10: wide enough: every mode is a shape you can start right here
        Row {
            id: modeRow
            visible: t.k === "mode" && t.w > 3 && t.h === 1; z: 2
            anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 6
            Repeater {
                model: modeRow.visible ? ModeSvc.list.slice(0, Math.floor((t.width - 190) / 50)) : []
                delegate: Item {
                    id: mo
                    required property var modelData
                    readonly property bool lit: modelData.key === ModeSvc.on
                    width: 44; height: 44
                    Blob { anchors.fill: parent; kind: mo.modelData.shape; color: mo.lit ? t.cc.inkPrimary : t.cc.container }
                    MIcon { anchors.centerIn: parent; size: 20; name: mo.modelData.icon; glyph: ""; color: mo.lit ? t.cc.primary : t.cc.inkContainer }
                    MouseArea { anchors.fill: parent; enabled: t.live; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play(mo.lit ? "switch-off" : "switch-on"); ModeSvc.flip(mo.modelData.key) } }
                }
            }
        }
        MouseArea { id: ma; anchors.fill: parent; enabled: t.live; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: t.go() }
        // 1 x 1: the icon over its name
        Column {
            visible: t.w === 1 && t.h === 1
            anchors.centerIn: parent; spacing: 3
            MIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 21; name: t.icon; glyph: ""; color: t.ink }
            Text { anchors.horizontalCenter: parent.horizontalCenter; width: t.width - 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: t.label; color: t.ink; font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.Medium }
        }
        // wide: the icon in a circle, the name and a line beside it
        Item {
            visible: t.w > 1 && t.h === 1
            anchors.fill: parent
            Rectangle { id: ic; x: 13; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44; radius: Look.sq ? 0 : (t.on ? 15 : 22); color: t.on ? Qt.rgba(t.cc.inkPrimary.r, t.cc.inkPrimary.g, t.cc.inkPrimary.b, 0.14) : t.cc.container
                Behavior on radius { NumberAnimation { duration: 280; easing.type: Easing.OutBack } }
                MIcon { anchors.centerIn: parent; size: 21; name: t.icon; glyph: ""; color: t.on ? t.cc.inkPrimary : t.cc.inkContainer } }
            Column { x: 69; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - (t.more ? 34 : 12)
                Text { width: parent.width; elide: Text.ElideRight; text: t.label; color: t.ink; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
                Text { visible: text !== ""; width: parent.width; elide: Text.ElideRight; text: t.sub; color: t.ink2; font.family: Fonts.main; font.pixelSize: 11 } }
        }
        // tall: the icon at the top, the name at the bottom
        Item {
            visible: t.h > 1
            anchors.fill: parent; anchors.margins: 13
            Blob { width: 44; height: 44; x: t.w === 1 ? (parent.width - width) / 2 : 0; kind: t.on ? Look.shape : "circle"; color: t.on ? Qt.rgba(t.cc.inkPrimary.r, t.cc.inkPrimary.g, t.cc.inkPrimary.b, 0.14) : t.cc.container
                MIcon { anchors.centerIn: parent; size: 22; name: t.icon; glyph: ""; color: t.on ? t.cc.inkPrimary : t.cc.inkContainer } }
            Column { anchors.bottom: parent.bottom; width: parent.width; spacing: 1
                Text { width: parent.width; horizontalAlignment: t.w === 1 ? Text.AlignHCenter : Text.AlignLeft; elide: Text.ElideRight; text: t.label; color: t.ink; font.family: Fonts.main; font.pixelSize: t.w === 1 ? 12 : 16; font.weight: Font.DemiBold }
                Text { visible: text !== ""; width: parent.width; horizontalAlignment: t.w === 1 ? Text.AlignHCenter : Text.AlignLeft; elide: Text.ElideRight; text: t.sub; color: t.ink2; font.family: Fonts.main; font.pixelSize: t.w === 1 ? 10 : 12 } }
        }
        Item {
            visible: t.more && t.w > 1
            anchors.right: parent.right; y: 0; width: 38; height: Math.min(70, parent.height)
            MIcon { anchors.centerIn: parent; size: 19; name: "chevron_right"; glyph: ""; color: t.ink2 }
            MouseArea { anchors.fill: parent; enabled: t.live; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); t.goMore() } }
        }
    }

    // ---------- a slider: lying, or standing when it is taller than wide ----------
    Rectangle {
        id: sl
        visible: t.slider
        anchors.fill: parent; clip: true
        radius: Look.sq ? 0 : (sm.pressed ? 22 : Math.min(35, Math.min(width, height) / 2))
        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
        color: sm.containsMouse ? t.cc.cardHi : t.cc.card
        Behavior on color { ColorAnimation { duration: 160 } }
        readonly property real least: Math.min(width, height)
        Rectangle {
            readonly property real len: t.up ? sl.height : sl.width
            readonly property real part: sl.least * 0.8 + (len - sl.least * 0.8) * t.val
            width: t.up ? parent.width : part; height: t.up ? part : parent.height
            anchors.bottom: parent.bottom
            radius: Look.sq ? 0 : Math.min(parent.radius, 24); color: t.off ? t.cc.cardHi : t.cc.primary
            Behavior on width { enabled: !sm.pressed; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on height { enabled: !sm.pressed; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }
        MIcon { x: t.up ? (parent.width - width) / 2 : 22; y: t.up ? parent.height - height - 18 : (parent.height - height) / 2; size: 22; name: t.icon; glyph: ""; color: t.off ? t.cc.fg : t.cc.inkPrimary }
        Text { visible: !t.up && t.w > 2; x: 58; anchors.verticalCenter: parent.verticalCenter; text: Tr.t(t.def[0]); color: t.off || t.val < 0.45 ? t.cc.fg : t.cc.inkPrimary; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
        Text { visible: t.up || t.w > 1
            x: t.up ? (parent.width - width) / 2 : parent.width - width - 20; y: t.up ? parent.height - height - 47 : (parent.height - height) / 2
            text: Math.round(t.val * 100); color: !t.off && (t.up || t.val > 0.9) ? t.cc.inkPrimary : t.cc.fg; font.family: Fonts.numbers; font.pixelSize: 14; font.weight: Font.Bold }
        MouseArea {
            id: sm; anchors.fill: parent; enabled: t.live; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; preventStealing: true
            property real a: 0
            property real v0: 0
            property bool moved: false
            readonly property real len: (t.up ? sl.height : sl.width) - sl.least * 0.8
            // it follows the pointer from where it is; a click without moving on the icon turns the sound off and on
            onPressed: function(m) { a = t.up ? m.y : m.x; v0 = t.val; moved = false }
            onPositionChanged: function(m) { if (!pressed) return; const d = t.up ? a - m.y : m.x - a; if (!moved && Math.abs(d) < 4) return; moved = true; t.put(v0 + d / len) }
            onClicked: function(m) {
                if (moved) return
                const icon = t.up ? m.y > height - 54 : m.x < 54
                if (icon && t.k === "volume") { if (t.cc.sink && t.cc.sink.audio) t.cc.sink.audio.muted = !t.cc.sink.audio.muted }
                else if (icon && t.k === "mic") t.cc.bin(["rice-volume", "mic"])
                else t.put(((t.up ? height - m.y : m.x) - sl.least * 0.8) / len)
            }
            onWheel: function(e) { t.put(t.val + Look.notches(e) * 0.05) }
        }
    }

    // ---------- the music ----------
    Rectangle {
        id: md
        visible: t.k === "media"
        anchors.fill: parent; radius: Look.sq ? 0 : 30; color: t.cc.card; clip: true
        readonly property bool tall: t.h > 1
        readonly property real cs: tall ? height - 24 : 48
        Instantiator { model: md.visible && t.cc.open ? 1 : 0; delegate: QtObject { Component.onCompleted: Player.hold(); Component.onDestruction: Player.release() } }
        Item {
            id: cv
            x: 12; anchors.verticalCenter: parent.verticalCenter; width: md.cs; height: md.cs
            WavyArc { anchors.fill: parent; value: Player.frac; moving: Player.playing && t.cc.open; thick: md.tall ? 4 : 2.5; color: t.cc.primary; track: Look.veil(0.12) }
            ShapeImage { anchors.centerIn: parent; width: parent.width * 0.77; height: width; kind: Look.shape; source: Player.art; empty: t.cc.container; fallbackColor: t.cc.inkContainer
                SlowSpin { turn: 360; period: 26000; running: t.cc.open && Player.playing } }
        }
        Column {
            x: cv.x + cv.width + 14; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 16; spacing: 3
            Text { width: parent.width - (md.tall ? 0 : 46); elide: Text.ElideRight; text: Player.title; color: t.cc.fg; font.family: Fonts.main; font.pixelSize: md.tall ? 16 : 14; font.weight: Font.DemiBold }
            Text { width: parent.width - (md.tall ? 0 : 46); visible: text !== ""; elide: Text.ElideRight; text: Player.artist; color: t.cc.dim; font.family: Fonts.main; font.pixelSize: 12 }
            WavyLine { visible: md.tall; width: parent.width; height: 20; value: Player.frac; moving: Player.playing && t.cc.open; seekable: t.live; color: t.cc.primary; track: Look.veil(0.12); onMoved: function(v) { Player.seekTo(v) } }
            Row {
                visible: md.tall; spacing: 6; topPadding: 2
                Repeater {
                    model: [["skip_previous", 0], ["play", 1], ["skip_next", 2]]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool big: modelData[1] === 1
                        width: big ? 72 : 44; height: 38; radius: Look.sq ? 0 : (pm.pressed ? 11 : (big && Player.playing ? 14 : 19)); color: big ? t.cc.primary : (pm.containsMouse ? t.cc.cardHi : Look.veil(0.06))
                        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                        MIcon { anchors.centerIn: parent; size: parent.big ? 22 : 18; name: parent.big ? (Player.playing ? "pause" : "play_arrow") : modelData[0]; glyph: ""; color: parent.big ? t.cc.inkPrimary : t.cc.fg }
                        MouseArea { id: pm; anchors.fill: parent; enabled: t.live; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { if (modelData[1] === 1) Player.toggle(); else if (modelData[1] === 0) Player.prev(); else Player.next() } }
                    }
                }
            }
        }
        Rectangle { visible: !md.tall; anchors.right: parent.right; anchors.rightMargin: 13; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44; radius: Look.sq ? 0 : (Player.playing ? 15 : 22); color: t.cc.primary
            Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
            MIcon { anchors.centerIn: parent; size: 21; name: Player.playing ? "pause" : "play_arrow"; glyph: ""; color: t.cc.inkPrimary }
            MouseArea { anchors.fill: parent; enabled: t.live; cursorShape: Qt.PointingHandCursor; onClicked: Player.toggle() } }
    }
}
