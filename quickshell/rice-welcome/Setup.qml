import Quickshell
import Quickshell.Io
import QtQuick

// V9.00: the tour of Reimagined. A panel on the left asks, and your real desktop beside it changes at once: the
// language, a whole look, the wallpaper and how it comes in, the bar, the dock, the extras, the keys worth knowing.
// Every choice is made with the same commands Settings uses. Nothing has to be picked: Next leaves it as it is.
Item {
    id: su
    readonly property bool mango: !Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") && !!Quickshell.env("MANGO_INSTANCE_SIGNATURE")
    readonly property bool hypr: !!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
    property bool shown: false
    property int page: 0
    property var presets: []
    property string look: ""             // the preset picked ("" = keep my desktop)
    property string lookName: ""
    property string dock: ""             // off | floating | pills ("" = not changed)
    property string bar: ""              // a bar style ("" = not changed)
    property string feel: ""
    property string wall: ""
    property string trans: ""
    property bool perf: false
    property bool keys: false
    property bool canvas: false
    property bool busy: false
    signal tour()
    signal close()

    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"
    readonly property var steps: [
        { n: "Your language", d: "The whole shell speaks it from now on.", c: langPage },
        { n: "Start from a look", d: "Wallpaper, colors, bar and widgets in one click. Watch the desktop on the right.", c: lookPage },
        { n: "Your wallpaper", d: "The colors of everything follow it. Below: how a new one comes in.", c: wallPage },
        { n: "Bar and dock", d: "What stands at the edges of your screen.", c: edgePage },
        { n: "How it feels", d: "How the shell moves, and how much it asks of your computer.", c: feelPage },
        { n: "Extras", d: "For playing, and for a desktop without edges. All of it is in Settings later.", c: extraPage },
        { n: "Keys worth knowing", d: "Super is the key with the Windows logo. Super + / shows every key.", c: keyPage }]
    readonly property int last: steps.length - 1

    function run(cmd) {
        if (runner.running) queue.push(cmd)
        else { busy = true; runner.command = ["bash", "-c", cmd]; runner.running = true }
    }
    // picked in the installer already (install/tui.py)
    FileView { path: Quickshell.env("HOME") + "/.config/rice/want-canvas"; printErrors: false; onLoaded: su.canvas = true }
    property var queue: []
    Process {
        id: runner
        onExited: {
            if (su.queue.length > 0) { const c = su.queue.shift(); runner.command = ["bash", "-c", c]; runner.running = true }
            else su.busy = false
        }
    }
    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    // V6.00: a backup in ~/DarkShadow-backups (a new install): the first card puts it back
    property var backup: null
    Process {
        command: [su.bin + "rice-backup", "list"]
        running: su.shown
        stdout: StdioCollector { onStreamFinished: {
            try {
                const b = JSON.parse(text).backups.filter(function(x) { return x.ok && x.name.indexOf("before-restore") !== 0 })
                su.backup = b.length > 0 ? b[0] : null
            } catch (e) { su.backup = null } } }
    }
    Process {
        command: [su.bin + "rice-preset", "list"]
        running: su.shown
        stdout: StdioCollector { onStreamFinished: {
            try {
                const keep = ["shadow", "starfall", "fuji", "bluesakura", "lavender", "nightsakura", "city"]
                su.presets = JSON.parse(text).presets.filter(function(p) { return keep.indexOf(p.key) >= 0 })
            } catch (e) { su.presets = [] } } }
    }
    property var walls: []
    Process {
        command: [su.bin + "rice-walls", "list"]
        running: su.shown
        stdout: StdioCollector { onStreamFinished: { try { su.walls = JSON.parse(text).walls.filter(function(x) { return x.thumb }).slice(0, 24) } catch (e) { su.walls = [] } } }
    }

    function pickLook(k, n) {
        if (look === k) return
        look = k; lookName = n || ""
        Sfx.play("select")
        if (k === "backup" && backup) run(q(bin + "rice-backup") + " restore " + q(backup.path) + " >/dev/null 2>&1")
        else if (k !== "") run(q(bin + "rice-preset") + " apply " + k + " >/dev/null 2>&1")
        else run(q(bin + "rice-preset") + " apply before >/dev/null 2>&1 || true")
    }
    function pickWall(p) { wall = p; Sfx.play("select"); Quickshell.execDetached([bin + "rice-walls", "set", p]) }
    function pickTrans(k) { trans = k; Sfx.play("select"); run(q(bin + "rice-walls") + " transition " + k + " >/dev/null 2>&1" + (walls.length > 1 ? "; " + q(bin + "rice-walls") + " next >/dev/null 2>&1" : "")) }
    function pickDock(k) {
        dock = k
        Sfx.play(k === "off" ? "switch-off" : "switch-on")
        if (k === "off") run(q(bin + "desktop-set") + " dock enabled off >/dev/null 2>&1")
        else run(q(bin + "desktop-set") + " dock enabled on >/dev/null 2>&1; " + q(bin + "desktop-set") + " dock style " + k + " >/dev/null 2>&1")
    }
    function pickBar(k) { bar = k; Sfx.play("select"); run(q(bin + "rice-bar") + " set style " + k + " >/dev/null 2>&1") }
    function pickFeel(f) { feel = f.k; Sfx.play("select"); W.save("bounce", f.b); W.save("motionSpeed", f.s); run(q(bin + "rice-performance") + " set " + f.p + " >/dev/null 2>&1") }
    function next() { if (page < last) { page++; Sfx.play("slide") } else su.close() }
    function back() { if (page > 0) { page--; Sfx.play("slide") } }

    visible: opacity > 0.01
    opacity: shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
    focus: shown
    Keys.onLeftPressed: back()
    Keys.onRightPressed: if (page < last) next()
    Keys.onReturnPressed: next()
    Keys.onEnterPressed: next()
    Keys.onEscapePressed: su.close()

    // the night stays behind the panel and thins out to the right: the desktop is in full view
    Rectangle {
        width: panel.x + panel.width + 340; height: parent.height
        gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.62) } GradientStop { position: 0.6; color: Qt.rgba(0, 0, 0, 0.34) } GradientStop { position: 1; color: "transparent" } }
    }

    Rectangle {
        id: panel
        x: su.shown ? 24 : -120; y: 24
        Behavior on x { NumberAnimation { duration: 760; easing.type: Easing.OutCubic } }
        width: Math.min(parent.width - 48, 640); height: parent.height - 48
        radius: 36; color: W.panel; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.07)
        MouseArea { anchors.fill: parent }

        // ---------- top: the logo, and where you are ----------
        AtomLogo { id: mark; x: 24; y: 18; size: 60; running: su.shown; extras: false; hot: "#ffffff"; warm: W.key; cool: Qt.darker(W.key, 1.4) }
        Orbit { x: 100; y: 26; width: parent.width - 100 - 104; count: su.steps.length; at: su.page; onGo: function(i) { su.page = i; Sfx.play("slide") } }
        T { anchors.right: parent.right; anchors.rightMargin: 30; y: 38; text: W.t("Skip"); font.pixelSize: 13; color: sm.containsMouse ? "#ffffff" : W.dim
            MouseArea { id: sm; anchors.fill: parent; anchors.margins: -12; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: su.close() } }

        // ---------- the steps slide along ----------
        Item {
            id: pages
            x: 32; y: 104; width: panel.width - 64; height: panel.height - y - 96
            clip: true
            Repeater {
                model: su.steps
                delegate: Item {
                    id: pg
                    required property var modelData
                    required property int index
                    readonly property int d: index - su.page
                    width: pages.width; height: pages.height
                    x: d * 70; opacity: d === 0 ? 1 : 0; visible: opacity > 0.01
                    Behavior on x { NumberAnimation { duration: 520; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 240 } }
                    T { id: ttl; kind: "title"; width: parent.width; text: W.t(pg.modelData.n); font.pixelSize: 34; font.bold: true; wrapMode: Text.WordWrap }
                    T { id: sub; y: ttl.height + 6; width: parent.width; text: W.t(pg.modelData.d); font.pixelSize: 14; color: W.dim; wrapMode: Text.WordWrap }
                    Flickable {
                        y: sub.y + sub.height + 16; width: parent.width; height: parent.height - y
                        topMargin: 6; contentHeight: ld.item ? ld.item.implicitHeight + 12 : 0; clip: true; boundsBehavior: Flickable.StopAtBounds
                        // made when you come near it (seven pages of pictures at once would be slow)
                        Loader { id: ld; width: parent.width; active: su.shown && Math.abs(pg.d) <= 1 || item !== null; sourceComponent: pg.modelData.c }
                    }
                }
            }
        }

        // ---------- bottom ----------
        T { x: 34; anchors.bottom: parent.bottom; anchors.bottomMargin: 40; kind: "mono"; font.pixelSize: 11; color: W.dim; opacity: 0.75
            text: su.busy ? W.t("Changing your desktop…") : (su.page + 1) + " / " + su.steps.length }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 24; spacing: 10
            Btn { visible: su.page > 0; text: W.t("Back"); tonal: true; onClicked: su.back() }
            Btn { visible: su.page === su.last; text: W.t("Show me Settings"); tonal: true; onClicked: su.tour() }
            Btn { text: su.page === su.last ? W.t("Start") : W.t("Next"); onClicked: su.next() }
        }
    }

    // ---------- the pages ----------
    Component {
        id: langPage
        Grid {
            columns: 3; spacing: 10
            Repeater { model: W.langs
                Pick { required property var modelData; width: (pages.width - 20) / 3; height: 54; on: W.lang === modelData[0]; onClicked: { Sfx.play("select"); W.pick(modelData[0]) }
                    T { anchors.centerIn: parent; text: parent.modelData[1]; font.pixelSize: 15; font.weight: parent.on ? Font.DemiBold : Font.Normal; color: parent.on ? W.inkKey : "#F1F2F4" } } }
        }
    }
    Component {
        id: lookPage
        Grid {
            columns: 2; spacing: 14
            Repeater {
                model: (su.backup ? [{ key: "backup", name: W.t("My backup"), wallpaper_path: "" }] : []).concat([{ key: "", name: W.t("Keep mine"), wallpaper_path: "" }]).concat(su.presets)
                delegate: Item {
                    id: lk
                    required property var modelData
                    readonly property bool on: su.look === modelData.key
                    width: (pages.width - 14) / 2; height: 172
                    Rectangle { anchors.fill: face; anchors.margins: lk.on ? -4 : 0; radius: 24; color: "transparent"; border.width: 3; border.color: W.key; opacity: lk.on ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 200 } } Behavior on anchors.margins { NumberAnimation { duration: 300; easing.type: Easing.OutBack } } }
                    Item {
                        id: face; width: parent.width; height: 138; scale: lm.pressed ? 0.97 : 1; Behavior on scale { NumberAnimation { duration: 160 } }
                        Rectangle { anchors.fill: parent; radius: 20; color: W.card
                            T { visible: lk.modelData.wallpaper_path === ""; anchors.centerIn: parent; kind: "icon"; text: String.fromCodePoint(lk.modelData.key === "backup" ? 0xF187 : 0xF015); font.pixelSize: 28; color: W.dim } }
                        RoundImage { visible: lk.modelData.wallpaper_path !== ""; anchors.fill: parent; cornerRadius: 20; source: lk.modelData.wallpaper_path ? "file://" + lk.modelData.wallpaper_path : "" }
                    }
                    T { y: 145; x: 4; text: lk.modelData.name; font.pixelSize: 14; font.weight: lk.on ? Font.DemiBold : Font.Normal; color: lk.on ? "#ffffff" : W.dim }
                    MouseArea { id: lm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: su.pickLook(lk.modelData.key, lk.modelData.name) }
                }
            }
        }
    }
    Component {
        id: wallPage
        Column {
            spacing: 14
            Head { text: W.t("How it comes in") }
            Flow {
                width: pages.width; spacing: 8
                Repeater { model: [["atom", "Atom"], ["drops", "Drops"], ["water", "Water"], ["curtain", "Curtain"], ["clock", "Clock"], ["blades", "Blades"], ["ink", "Ink"], ["random", "Surprise me"]]
                    Pick { required property var modelData; width: tt.implicitWidth + 34; height: 42; on: su.trans === modelData[0]; onClicked: su.pickTrans(modelData[0])
                        T { id: tt; anchors.centerIn: parent; text: W.t(parent.modelData[1]); font.pixelSize: 14; color: parent.on ? W.inkKey : "#F1F2F4" } } }
            }
            Head { text: W.t("Wallpapers") }
            Grid {
                columns: 3; spacing: 10
                Repeater { model: su.walls
                    delegate: Item {
                        id: wl
                        required property var modelData
                        readonly property bool on: su.wall === modelData.path
                        width: (pages.width - 20) / 3; height: width * 0.6
                        RoundImage { anchors.fill: parent; cornerRadius: wl.on ? 30 : 16; source: "file://" + wl.modelData.thumb.split("/").map(encodeURIComponent).join("/"); scale: wm.pressed ? 0.95 : 1; Behavior on scale { NumberAnimation { duration: 160 } } }
                        Rectangle { anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 8; width: 24; height: 24; radius: 12; color: W.key; scale: wl.on ? 1 : 0; Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                            T { anchors.centerIn: parent; kind: "icon"; text: String.fromCodePoint(0xF00C); font.pixelSize: 11; color: W.inkKey } }
                        MouseArea { id: wm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: su.pickWall(wl.modelData.path) }
                    } }
            }
        }
    }
    Component {
        id: edgePage
        Column {
            spacing: 12
            Head { text: W.t("Bar") }
            Repeater { model: [["flow", "Flow"], ["dynamic", "Dynamic island"], ["one", "One island"], ["notch", "Notch"]]
                Pick {
                    id: bp
                    required property var modelData
                    width: pages.width; height: 58; on: su.bar === modelData[0]; onClicked: su.pickBar(modelData[0])
                    readonly property color ln: on ? Qt.alpha(W.inkKey, 0.45) : Qt.rgba(1, 1, 1, 0.2)
                    T { x: 20; anchors.verticalCenter: parent.verticalCenter; text: W.t(bp.modelData[1]); font.pixelSize: 15; font.weight: Font.DemiBold; color: bp.on ? W.inkKey : "#F1F2F4" }
                    Item {
                        anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; width: 270; height: 28
                        Rectangle { visible: bp.modelData[0] === "flow"; width: parent.width; height: 12; radius: 3; color: bp.ln }
                        Rectangle { visible: bp.modelData[0] === "flow"; anchors.horizontalCenter: parent.horizontalCenter; y: 12; width: 88; height: 15; bottomLeftRadius: 9; bottomRightRadius: 9; color: bp.ln }
                        Rectangle { visible: bp.modelData[0] === "notch"; anchors.horizontalCenter: parent.horizontalCenter; width: 116; height: 21; bottomLeftRadius: 11; bottomRightRadius: 11; color: bp.ln }
                        Rectangle { visible: bp.modelData[0] === "dynamic"; anchors.centerIn: parent; width: 104; height: 22; radius: 11; color: bp.ln }
                        Rectangle { visible: bp.modelData[0] === "one"; anchors.horizontalCenter: parent.horizontalCenter; width: 216; height: 22; bottomLeftRadius: 11; bottomRightRadius: 11; color: bp.ln }
                    } } }
            Item { width: 1; height: 6 }
            Head { text: W.t("Dock") }
            Row {
                spacing: 10
                Repeater { model: [["off", "No dock"], ["floating", "Floating"], ["pills", "Pills"]]
                    Pick {
                        id: dp
                        required property var modelData
                        width: (pages.width - 20) / 3; height: 116; on: su.dock === modelData[0]; onClicked: su.pickDock(modelData[0])
                        readonly property color ln: on ? Qt.alpha(W.inkKey, 0.5) : Qt.rgba(1, 1, 1, 0.24)
                        T { anchors.horizontalCenter: parent.horizontalCenter; y: 16; text: W.t(dp.modelData[1]); font.pixelSize: 14; font.weight: Font.DemiBold; color: dp.on ? W.inkKey : "#F1F2F4" }
                        Rectangle { visible: dp.modelData[0] === "floating"; anchors.horizontalCenter: parent.horizontalCenter; y: 68; width: 126; height: 30; radius: 11; color: Qt.alpha(dp.ln, 0.18); Row { anchors.centerIn: parent; spacing: 7; Repeater { model: 5; Rectangle { width: 15; height: 15; radius: 5; color: dp.ln } } } }
                        Row { visible: dp.modelData[0] === "pills"; anchors.horizontalCenter: parent.horizontalCenter; y: 68; spacing: 5; Repeater { model: 5; Rectangle { width: 22; height: 28; radius: 9; color: Qt.alpha(dp.ln, 0.18); Rectangle { anchors.centerIn: parent; width: 11; height: 11; radius: 6; color: dp.ln } } } }
                    } }
            }
        }
    }
    Component {
        id: feelPage
        Column {
            spacing: 12
            Repeater { model: [{ k: "lively", n: "Lively", d: "Springs and bounces, everything at full frame rate", b: 1.4, s: 1.0, p: "full" },
                               { k: "soft", n: "Soft", d: "It lands gently. The default, light on the graphics card", b: 1.0, s: 1.0, p: "balanced" },
                               { k: "calm", n: "Calm", d: "Quick and straight, nothing bounces", b: 0, s: 1.35, p: "balanced" }]
                Pick {
                    id: fp
                    required property var modelData
                    width: pages.width; height: 104; on: su.feel === modelData.k; onClicked: su.pickFeel(modelData)
                    Column { x: 24; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 210; spacing: 4
                        T { text: W.t(fp.modelData.n); font.pixelSize: 17; font.weight: Font.DemiBold; color: fp.on ? W.inkKey : "#F1F2F4" }
                        T { width: parent.width; wrapMode: Text.WordWrap; text: W.t(fp.modelData.d); font.pixelSize: 13; color: fp.on ? Qt.alpha(W.inkKey, 0.75) : W.dim } }
                    // the way it moves
                    Item { anchors.right: parent.right; anchors.rightMargin: 26; anchors.verticalCenter: parent.verticalCenter; width: 130; height: 34
                        Rectangle { y: 16; width: parent.width; height: 2; radius: 1; color: fp.on ? Qt.alpha(W.inkKey, 0.25) : Qt.rgba(1, 1, 1, 0.12) }
                        Rectangle { id: ball; width: 30; height: 30; y: 2; radius: 11; color: fp.on ? W.inkKey : W.key
                            SequentialAnimation { running: su.shown && su.page === 4; loops: Animation.Infinite
                                NumberAnimation { target: ball; property: "x"; to: 94; duration: 700 / fp.modelData.s; easing.type: fp.modelData.b > 0 ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 2.2 * fp.modelData.b }
                                PauseAnimation { duration: 700 }
                                NumberAnimation { target: ball; property: "x"; to: 6; duration: 700 / fp.modelData.s; easing.type: fp.modelData.b > 0 ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 2.2 * fp.modelData.b }
                                PauseAnimation { duration: 700 } } } }
                } }
        }
    }
    Component {
        id: extraPage
        Column {
            spacing: 12
            Extra { i: 0xF0E4; n: "Performance overlay"; d: "Frame rate, heat and load over your games. Super + Shift + G hides it"; on: su.perf
                onClicked: { su.perf = !su.perf; Sfx.play(su.perf ? "switch-on" : "switch-off"); su.run(su.q(su.bin + "rice-hud") + " toggle perf " + (su.perf ? "on" : "off")) } }
            Extra { i: 0xF11C; n: "Keys on screen"; d: "osu!, 4K, 7K or WASD with keys a second. It asks for permission in Settings"; on: su.keys
                onClicked: { su.keys = !su.keys; Sfx.play(su.keys ? "switch-on" : "switch-off"); su.run(su.q(su.bin + "rice-hud") + " toggle keys " + (su.keys ? "on" : "off")) } }
            Extra { visible: su.hypr; i: 0xF0B2; n: "Infinite Desktop"; d: "Your windows on an endless canvas. Its page opens at the end"; on: su.canvas
                onClicked: { su.canvas = !su.canvas; Sfx.play(su.canvas ? "switch-on" : "switch-off") } }
        }
    }
    Component {
        id: keyPage
        Column {
            spacing: 10
            Repeater { model: [["Super + Return", "Terminal"], [Quickshell.env("NIRI_SOCKET") ? "Super + D" : "Super + R", "Find and open apps"], ["Super + U", "Settings"], ["Super + W", "Wallpapers"], [Quickshell.env("NIRI_SOCKET") ? "Super + Shift + ." : "Super + .", "Emoji"],
                              ["Super + G", "Game bar"], ["Super + Q", "Close the window"], ["Super + /", "Every key on one sheet"]]
                Rectangle {
                    id: kr
                    required property var modelData
                    required property int index
                    width: pages.width; height: 54; radius: 18; color: W.card
                    // one after another, over and over: the caps go down as if somebody pressed them
                    property bool dn: false
                    SequentialAnimation { running: su.shown && su.page === su.last; loops: Animation.Infinite
                        PauseAnimation { duration: 500 + kr.index * 520 } ScriptAction { script: kr.dn = true } PauseAnimation { duration: 420 } ScriptAction { script: kr.dn = false } PauseAnimation { duration: 7 * 520 - kr.index * 520 + 600 } }
                    T { x: 20; anchors.verticalCenter: parent.verticalCenter; text: W.t(kr.modelData[1]); font.pixelSize: 15 }
                    Row { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                        Repeater { model: kr.modelData[0].split(" + ")
                            Rectangle { required property string modelData; width: Math.max(34, kt.implicitWidth + 20); height: 32; radius: kr.dn ? 16 : 10; y: kr.dn ? 2 : 0; color: kr.dn ? W.key : W.cardHi
                                Behavior on color { ColorAnimation { duration: 160 } } Behavior on radius { NumberAnimation { duration: 220 } } Behavior on y { NumberAnimation { duration: 120 } }
                                T { id: kt; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: 13; font.weight: Font.DemiBold; color: kr.dn ? W.inkKey : "#F1F2F4" } } } }
                } }
        }
    }

    // ---------- pieces ----------
    component Head: T { font.pixelSize: 13; font.weight: Font.DemiBold; color: W.key }
    component Pick: Rectangle {
        id: pk
        property bool on: false
        signal clicked()
        radius: on ? Math.min(height / 2, 28) : 16
        color: on ? W.key : (pm.containsMouse ? W.cardHi : W.card)
        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 200 } }
        scale: pm.pressed ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pk.clicked() }
    }
    component Extra: Pick {
        id: ex
        property int i: 0
        property string n: ""
        property string d: ""
        width: pages.width; height: 104
        Rectangle { x: 22; anchors.verticalCenter: parent.verticalCenter; width: 54; height: 54; radius: ex.on ? 27 : 18; color: ex.on ? W.inkKey : W.container; Behavior on radius { NumberAnimation { duration: 260 } }
            T { anchors.centerIn: parent; kind: "icon"; text: String.fromCodePoint(ex.i); font.pixelSize: 20; color: W.key } }
        Column { x: 94; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 94 - 84; spacing: 4
            T { text: W.t(ex.n); font.pixelSize: 16; font.weight: Font.DemiBold; color: ex.on ? W.inkKey : "#F1F2F4" }
            T { width: parent.width; wrapMode: Text.WordWrap; text: W.t(ex.d); font.pixelSize: 13; color: ex.on ? Qt.alpha(W.inkKey, 0.75) : W.dim } }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 22; anchors.verticalCenter: parent.verticalCenter; width: 46; height: 28; radius: 14; color: ex.on ? W.inkKey : Qt.rgba(1, 1, 1, 0.14)
            Rectangle { width: 20; height: 20; radius: 10; y: 4; x: ex.on ? 22 : 4; color: ex.on ? W.key : W.dim; Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } } }
    }
    component Btn: Rectangle {
        id: bt
        property string text: ""
        property bool tonal: false
        signal clicked()
        width: bl.implicitWidth + 44; height: 46; radius: bm.pressed ? 14 : 23
        Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        color: tonal ? (bm.containsMouse ? W.cardHi : W.card) : (bm.containsMouse ? "#ffffff" : W.key)
        Behavior on color { ColorAnimation { duration: 140 } }
        T { id: bl; anchors.centerIn: parent; text: bt.text; font.pixelSize: 14; font.weight: Font.DemiBold; color: bt.tonal ? "#F1F2F4" : W.inkKey }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); bt.clicked() } }
    }
}
