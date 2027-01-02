import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick

// V10: the quick panel: what opens under the pill that is Wi-Fi and volume in one (Settings > Bar > Modules: Quick panel). The
// brightness and the volume as two fat sliders, the network and Desktop mode as two wide buttons, and a grid of small ones: the pencil
// lets you pick which (~/.config/rice/quick.json). The arrow beside the power button opens what it can do, in the same panel.
Item {
    id: qk
    property var bp: null
    implicitHeight: col.implicitHeight
    readonly property string today: { const d = new Date(); return Tr.day(d.getDay()) + ", " + d.getDate() + " " + Tr.month(d.getMonth(), true) }
    readonly property string home: Quickshell.env("HOME")

    // ---------- what it shows ----------
    property var sv: ({})
    Process { id: svP; command: [qk.home + "/.local/bin/rice-services", "state"]; running: true
        stdout: StdioCollector { onStreamFinished: { try { qk.sv = JSON.parse(text) } catch (e) { } } } }
    Timer { interval: 4000; running: qk.bp.open; repeat: true; onTriggered: qk.look() }
    Timer { id: soon; interval: 900; onTriggered: qk.look() }
    function look() { if (!svP.running) svP.running = true; Bright.read() }
    Component.onCompleted: { WifiSvc.users++; Bright.read() }
    Component.onDestruction: WifiSvc.users = Math.max(0, WifiSvc.users - 1)
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool mic: !!source && !source.isSink
    readonly property bool micOn: mic && !!source.audio && !source.audio.muted
    PwObjectTracker { objects: [qk.sink, qk.source] }
    readonly property real vol: Vol.of(sink)
    readonly property bool muted: !!sink && !!sink.audio && sink.audio.muted

    function bin(a) { Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/" + a[0] + "\" \"${@}\"", "_"].concat(a.slice(1))) }
    function sh(c) { Quickshell.execDetached(["bash", "-c", c]) }
    function flip(k) {
        const n = Object.assign({}, sv); n[k] = !sv[k]; sv = n
        if (k === "dnd") { bin(["rice-cc", "dnd", "toggle"]); BarSvc.refreshSoon() } else bin(["rice-services", "set", k, n[k] ? "on" : "off"])
        if (k === "bluetooth") BarSvc.refreshSoon()
        soon.restart()
    }

    // ---------- the small ones ----------
    // [name, sign, a switch: it has a state]
    readonly property var all: ({
        dnd: ["Do Not Disturb", "do_not_disturb_on", true], bluetooth: ["Bluetooth", "bluetooth", true], awake: ["Keep awake", "coffee", true], mic: ["Microphone", "mic", true],
        shot: ["Screenshot", "screenshot_region"], picker: ["Color picker", "colorize"], clip: ["Clipboard", "content_paste"], spaces: ["All windows", "overview_key"],
        record: ["Record", "radio_button_checked"], airplane: ["Airplane", "airplanemode_active", true], vpn: ["VPN", "vpn_key", true], tone: ["Light mode", "light_mode", true],
        terminal: ["Terminal", "terminal"], files: ["Files", "folder"], wallpaper: ["Wallpaper", "wallpaper"], lock: ["Lock", "lock"]
    })
    readonly property var stock: ["dnd", "bluetooth", "awake", "mic", "shot", "picker", "clip", "spaces"]
    property var mine: stock
    property bool edit: false
    FileView { id: file; path: qk.home + "/.config/rice/quick.json"; printErrors: false
        onLoaded: { try { const l = JSON.parse(text()).tiles; if (Array.isArray(l)) qk.mine = l.filter(function(k) { return !!qk.all[k] }) } catch (e) { } } }
    function pick(k) {
        mine = mine.indexOf(k) >= 0 ? mine.filter(function(x) { return x !== k }) : mine.concat([k])
        file.setText(JSON.stringify({ tiles: mine }) + "\n")
    }
    function isOn(k) { return k === "mic" ? micOn : k === "tone" ? Look.light : k === "bluetooth" && sv.bluetooth === undefined ? BarSvc.state.bluetooth === true : sv[k] === true }
    function go(k) {
        if (edit) { Sfx.play("click"); pick(k); return }
        Sfx.play(all[k][2] ? (isOn(k) ? "switch-off" : "switch-on") : "click")
        switch (k) {
        case "mic": if (mic && source.audio) source.audio.muted = !source.audio.muted; return
        case "dnd": case "bluetooth": case "awake": case "airplane": flip(k); return
        case "vpn": if (sv.have && sv.have.vpn === true) flip(k); else open("wifi", 2); return
        case "tone": bin(["rice-tone", "toggle"]); return
        }
        bp.close()
        switch (k) {
        case "shot": sh("sleep 0.45; \"$HOME/.local/bin/rice-hotcorner\" shot region"); break
        case "picker": sh("sleep 0.45; hyprpicker -a >/dev/null 2>&1"); break
        case "clip": bin(["rice-clip"]); break
        case "spaces": sh("sleep 0.35; \"$HOME/.local/bin/rice-taskview\" overview"); break
        case "record": bin(["rice-hotcorner", "record", BarSvc.recOn ? "stop" : "full"]); break
        case "terminal": bin(["rice-term"]); break
        case "files": bin(["rice-app", "files"]); break
        case "wallpaper": bin(["rice-dashboard", "wallpaper"]); break
        case "lock": bin(["rice-lock", "now"]); break
        }
    }
    // another card, in this one's place
    function open(kind, tab) { Sfx.play("click"); const p = bp.pop; if (tab !== undefined) p.setTab(kind, tab); p.toggle(kind, p.ax) }

    // ---------- power ----------
    property bool powers: false
    property string armed: ""
    Timer { id: calm; interval: 3000; onTriggered: qk.armed = "" }
    readonly property string b: "\"$HOME/.local/bin/"
    readonly property var ends: [["lock", Tr.t("Lock"), "lock", b + "rice-power\" lock", false], ["suspend", Tr.t("Sleep"), "bedtime", b + "rice-power\" lock; sleep 0.6; " + b + "rice-sys\" suspend", false],
        ["logout", Tr.t("Log out"), "logout", b + "logout\"", true], ["reboot", Tr.t("Restart"), "restart_alt", b + "rice-sys\" reboot", true], ["poweroff", Tr.t("Shut down"), "power_settings_new", b + "rice-sys\" poweroff", true]]
    function end(e) {
        if (e[4] && armed !== e[0]) { armed = e[0]; calm.restart(); Sfx.play("click"); return }
        armed = ""; Sfx.play("select"); bp.close(); sh("sleep 0.3; " + e[3])
    }

    component Round: Rectangle {
        id: rd
        property string icon: ""
        property bool on: false
        signal hit()
        width: 42; height: 42; radius: Look.sq ? 0 : (on ? 14 : 21); color: on ? qk.bp.acc : rm.containsMouse ? qk.bp.cont : qk.bp.chip
        scale: rm.pressed ? 0.92 : 1
        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 150 } } Behavior on scale { NumberAnimation { duration: 140 } }
        MIcon { anchors.centerIn: parent; size: 20; name: rd.icon; glyph: ""; color: rd.on ? qk.bp.ink : qk.bp.fg }
        MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rd.hit() }
    }
    // a square beside a slider
    component Side: Rectangle {
        id: sd
        property string icon: ""
        property bool on: false
        signal hit()
        width: 52; height: 52; radius: Look.sq ? 0 : (sm.pressed ? 12 : on ? 16 : 22); color: on ? qk.bp.acc : sm.containsMouse ? qk.bp.cont : qk.bp.chip
        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 150 } }
        MIcon { anchors.centerIn: parent; size: 21; name: sd.icon; glyph: ""; color: sd.on ? qk.bp.ink : qk.bp.fg }
        MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sd.hit() }
    }
    // a wide one: the sign switches it, the rest opens its page
    component Wide: Rectangle {
        id: wd
        property string icon: ""
        property string name: ""
        property string sub: ""
        property bool on: false
        signal flipped()
        signal hit()
        width: (qk.width - 8) / 2; height: 60; radius: Look.sq ? 0 : (wm.pressed ? 18 : on ? 22 : 30); color: on ? qk.bp.cont : wm.containsMouse ? Qt.lighter(qk.bp.chip, 1.2) : qk.bp.chip
        Behavior on radius { NumberAnimation { duration: 280; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 180 } }
        MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: wd.hit() }
        Rectangle { x: 9; anchors.verticalCenter: parent.verticalCenter; width: 42; height: 42; radius: Look.sq ? 0 : (wd.on ? 15 : 21); color: wd.on ? qk.bp.acc : qk.bp.cont
            Behavior on radius { NumberAnimation { duration: 300; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 180 } }
            MIcon { anchors.centerIn: parent; size: 21; name: wd.icon; glyph: ""; color: wd.on ? qk.bp.ink : qk.bp.fg }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play(wd.on ? "switch-off" : "switch-on"); wd.flipped() } } }
        Column { x: 61; width: parent.width - x - 12; anchors.verticalCenter: parent.verticalCenter
            Text { width: parent.width; elide: Text.ElideRight; text: wd.name; color: wd.on ? qk.bp.inkCont : qk.bp.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
            Text { width: parent.width; elide: Text.ElideRight; text: wd.sub; color: wd.on ? qk.bp.inkCont : qk.bp.dim; opacity: wd.on ? 0.75 : 1; font.family: Fonts.main; font.pixelSize: 11 } }
    }

    Column {
        id: col
        width: parent.width
        spacing: 8
        // ---------- the head ----------
        Item {
            width: parent.width; height: 44
            Text { id: hi; x: 6; anchors.verticalCenter: parent.verticalCenter; text: qk.edit ? Tr.t("Your buttons") : qk.powers ? Tr.t("See you soon") : today; color: qk.bp.fg
                width: parent.width - 190; elide: Text.ElideRight; font.family: Fonts.main; font.pixelSize: 15; font.weight: Font.Bold }
            Row {
                anchors.right: parent.right; spacing: 6
                Round { icon: qk.edit ? "check" : "edit"; on: qk.edit; onHit: { Sfx.play("click"); qk.edit = !qk.edit } }
                Round { icon: "settings"; onHit: { Sfx.play("click"); qk.bp.close(); qk.bin(["rice-settings"]) } }
                Rectangle {
                    id: pw
                    width: 68; height: 42; radius: Look.sq ? 0 : (qk.powers ? 14 : 21); color: qk.powers ? qk.bp.acc : pm.containsMouse ? qk.bp.cont : qk.bp.chip
                    Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 150 } }
                    MIcon { x: 14; anchors.verticalCenter: parent.verticalCenter; size: 20; name: "power_settings_new"; glyph: ""; color: qk.powers ? qk.bp.ink : Look.bad }
                    MIcon { x: 38; anchors.verticalCenter: parent.verticalCenter; size: 19; name: "keyboard_arrow_down"; glyph: ""; color: qk.powers ? qk.bp.ink : qk.bp.fg; rotation: qk.powers ? 180 : 0
                        Behavior on rotation { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } } }
                    MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); qk.armed = ""; qk.powers = !qk.powers } }
                }
            }
        }
        // ---------- what the power button can do ----------
        Item {
            id: ends
            width: parent.width; clip: true
            property real k: qk.powers ? 1 : 0
            Behavior on k { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
            height: 66 * k; visible: k > 0.01
            Row {
                spacing: 8; y: (ends.k - 1) * 22; opacity: ends.k
                Repeater {
                    model: qk.ends
                    delegate: Rectangle {
                        id: en
                        required property var modelData
                        readonly property bool hot: qk.armed === modelData[0]
                        width: (qk.width - 32) / 5; height: 66; radius: Look.sq ? 0 : (hot ? 16 : em.pressed ? 16 : em.containsMouse ? 30 : 22); color: hot ? Look.bad : em.containsMouse ? qk.bp.cont : qk.bp.chip
                        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 150 } }
                        MIcon { anchors.horizontalCenter: parent.horizontalCenter; y: 12; size: 21; name: en.modelData[2]; glyph: ""; color: en.hot ? "#1b1b1b" : en.modelData[0] === "poweroff" ? Look.bad : qk.bp.fg }
                        Text { y: 39; width: parent.width - 6; x: 3; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: en.hot ? Tr.t("Sure?") : en.modelData[1]; color: en.hot ? "#1b1b1b" : qk.bp.fg; font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.Medium }
                        MouseArea { id: em; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: qk.end(en.modelData) }
                    }
                }
            }
        }
        // ---------- the sliders ----------
        Row {
            visible: Bright.pct >= 0; spacing: 8
            QuickBar { bp: qk.bp; width: qk.width - 60; icon: Bright.pct < 34 ? "brightness_low" : Bright.pct < 67 ? "brightness_medium" : "brightness_high"; v: Bright.pct / 100
                onHeldChanged: Bright.held = held; onMoved: function(x) { Bright.put(x * 100) } onNudged: function(d) { Bright.put(Bright.pct + d * 100) } onHit: Bright.put(Bright.pct > 50 ? 10 : 100) }
            Side { icon: "nightlight"; on: qk.sv.nightlight === true; onHit: { Sfx.play(on ? "switch-off" : "switch-on"); qk.flip("nightlight") } }
        }
        Row {
            spacing: 8
            QuickBar { bp: qk.bp; width: qk.width - 60; icon: qk.muted ? "volume_off" : qk.vol < 0.34 ? "volume_mute" : qk.vol < 0.67 ? "volume_down" : "volume_up"; v: qk.vol; off: qk.muted
                onMoved: function(x) { Vol.set(qk.sink, x) } onNudged: function(d) { Vol.nudge(qk.sink, d) } onHit: { Sfx.play("click"); if (qk.sink && qk.sink.audio) qk.sink.audio.muted = !qk.sink.audio.muted } }
            Side { icon: "instant_mix"; onHit: qk.open("sound", 2) }
        }
        // ---------- the two wide ones ----------
        Row {
            spacing: 8
            Wide {
                readonly property bool wire: !WifiSvc.now && !!WifiSvc.info.ip && !WifiSvc.info.wifi
                icon: wire ? "lan" : WifiSvc.radio ? "wifi" : "wifi_off"; name: wire ? Tr.t("Cable") : WifiSvc.now ? WifiSvc.now.ssid : Tr.t("Network"); on: wire || (WifiSvc.radio && !!WifiSvc.now)
                sub: on ? Tr.t("Connected") : WifiSvc.radio ? Tr.t("Not connected") : Tr.t("Off")
                onFlipped: WifiSvc.power(!WifiSvc.radio); onHit: qk.open("wifi")
            }
            Wide { icon: DeskMode.on ? "desktop_windows" : "grid_view"; name: Tr.t("Desktop mode"); sub: DeskMode.on ? Tr.t("On") : Tr.t("Off"); on: DeskMode.on
                onFlipped: DeskMode.flip(); onHit: { Sfx.play(on ? "switch-off" : "switch-on"); DeskMode.flip() } }
        }
        // ---------- the grid ----------
        Grid {
            columns: 4; spacing: 8
            Repeater {
                // (while you pick: first yours, then the ones you can add)
                model: qk.edit ? qk.stock.concat(Object.keys(qk.all).filter(function(k) { return qk.stock.indexOf(k) < 0 })) : qk.mine
                delegate: Rectangle {
                    id: sq
                    required property string modelData
                    required property int index
                    readonly property bool have: qk.mine.indexOf(modelData) >= 0
                    readonly property bool on: !qk.edit && qk.all[modelData][2] === true && qk.isOn(modelData)
                    width: (qk.width - 24) / 4; height: 56; radius: Look.sq ? 0 : (tm.pressed ? 12 : on ? 18 : 28)
                    color: on ? qk.bp.acc : tm.containsMouse ? qk.bp.cont : qk.bp.chip
                    opacity: qk.edit && !have ? 0.45 : 1
                    Behavior on radius { NumberAnimation { duration: 280; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } } Behavior on opacity { NumberAnimation { duration: 160 } }
                    MIcon { anchors.centerIn: parent; anchors.verticalCenterOffset: qk.edit ? -8 : 0; size: 22; color: sq.on ? qk.bp.ink : qk.bp.fg; glyph: ""
                        name: sq.modelData === "mic" && !qk.micOn ? "mic_off" : sq.modelData === "bluetooth" && !sq.on && !qk.edit ? "bluetooth_disabled" : qk.all[sq.modelData][1] }
                    Text { visible: qk.edit; y: 36; x: 4; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: Tr.t(qk.all[sq.modelData][0]); color: qk.bp.dim; font.family: Fonts.main; font.pixelSize: 10 }
                    Rectangle { visible: qk.edit; anchors.right: parent.right; anchors.rightMargin: 5; y: 5; width: 16; height: 16; radius: Look.sq ? 0 : 8; color: sq.have ? qk.bp.acc : qk.bp.cont
                        MIcon { anchors.centerIn: parent; size: 12; name: sq.have ? "check" : "add"; glyph: ""; color: sq.have ? qk.bp.ink : qk.bp.inkCont } }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: qk.go(sq.modelData) }
                    ToolTipLite { show: tm.containsMouse && !qk.edit; pal: qk.bp.pal; text: Tr.t(qk.all[sq.modelData][0]) }
                }
            }
        }
    }
}
