import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import QtQuick

// The game hub (SUPER + G), made anew for V9.1.2: a wide deck that pours out of the Flow bar, or drops in over a game. The FPS big
// with their last minute, CPU, GPU, memory and the way to the internet with a graph each; everything you switch while you play;
// the sound of the game and of every other app apart; and, while nothing runs, your games to start.
// It reads anything only while it is open.
Pour {
    id: gp
    WlrLayershell.namespace: "rice-gamebar"
    pal: np
    onOpenChanged: { if (open) { lateT.restart(); Bright.read(); Player.hold() } else Player.release() }
    // V9.5.0: what plays, with its buttons: you change the song without leaving the game
    readonly property bool song: Player.has
    Timer { id: lateT; interval: 520; onTriggered: gp.refresh() }          // after its way in, not in the middle of it

    // Settings > Gaming > Game bar: how see-through it is and the blur behind it (desktop.json "gamebar")
    property var gb: ({})
    readonly property bool blurOn: !Look.flat && gb.blur !== false
    NPal { id: np; theme: "shell"; alpha: Math.max(0.2, Math.min(1, gp.gb.opacity !== undefined && gp.gb.opacity !== 0.9 ? Number(gp.gb.opacity) : Look.panel)); cardAlpha: Look.tiles }
    NiriBlur { win: gp; items: [gp.card]; on: gp.blurOn && !gp.joined }
    readonly property color primary: np.primary
    readonly property color inkPrimary: np.inkPrimary
    readonly property color container: np.container
    readonly property color inkContainer: np.inkContainer
    readonly property color cards: np.card
    readonly property color cardHi: np.cardHi
    readonly property color fg: np.fg
    readonly property color dim: np.dim
    // the colors as the cards of the bar name them (CardVol.qml)
    readonly property var bp: ({ acc: primary, ink: inkPrimary, cont: container, inkCont: inkContainer, chip: cards, fg: fg, dim: dim })

    // ---------- data ----------
    // one rice-stats for the whole shell (Stats.qml)
    readonly property var st: Stats.st
    readonly property bool haveGpu: Stats.haveGpu
    StatsHold { on: gp.open; gpu: true }
    property int ping: -1
    property var pings: []
    property int fps: -1
    property bool fpsOn: false
    property string profile: ""
    property bool havePP: false
    property var fx: ({ gaming: false, opts: {} })
    property bool dnd: false
    property var hud: ({})
    Trigger { path: Quickshell.env("HOME") + "/.config/rice/hud.json"; every: 30000; onContent: function(t) { try { gp.hud = JSON.parse(t) } catch (e) { } } }
    property bool recording: false
    property real recStart: 0
    property bool micMuted: false
    readonly property int bright: Bright.pct
    property int notifCount: 0
    property var now: new Date()
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: [gp.sink] }
    readonly property var win: Wm.focusedWindow
    readonly property string game: win && win.title ? win.title : Tr.t("Desktop")
    function two(n) { return n < 10 ? "0" + n : "" + n }
    readonly property string recTime: {
        const t = Math.max(0, Math.floor(now.getTime() / 1000 - recStart))
        return two(Math.floor(t / 3600)) + ":" + two(Math.floor(t / 60) % 60) + ":" + two(t % 60)
    }

    Process {
        id: pingProc
        command: ["bash", "-c", "ping -c1 -W1 1.1.1.1 2>/dev/null | sed -n 's/.*time=\\([0-9.]*\\).*/\\1/p'"]
        stdout: StdioCollector { onStreamFinished: { const v = parseFloat(text); gp.ping = isNaN(v) ? -1 : Math.round(v); if (gp.ping >= 0) gp.pings = gp.pings.concat([gp.ping]).slice(-60) } }
    }
    Process {
        id: fpsProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-fps\" now"]
        stdout: StdioCollector { onStreamFinished: { const v = parseInt(text); gp.fps = isNaN(v) ? -1 : v } }
    }
    Process {
        id: infoProc
        command: ["bash", "-c", [
            "command -v powerprofilesctl >/dev/null && echo \"pp $(powerprofilesctl get 2>/dev/null)\"",
            "echo \"fx $(\"$HOME/.local/bin/rice-effects\" state 2>/dev/null | tr -d '\\n')\"",
            "echo \"mic $(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null)\"",
            "echo \"dnd $(\"$HOME/.local/bin/rice-cc\" dnd state 2>/dev/null)\"",
            "grep -q '\"engine\": *\"shell\"' \"$HOME/.config/rice/cc.json\" 2>/dev/null || { command -v swaync-client >/dev/null && echo \"nc $(timeout 2 swaync-client -c -sw 2>/dev/null)\"; }",
            "echo \"fpson $(\"$HOME/.local/bin/rice-fps\" state 2>/dev/null)\""
        ].join("; ")]
        stdout: StdioCollector {
            onStreamFinished: {
                gp.havePP = false
                text.split("\n").forEach(function(l) {
                    const i = l.indexOf(" "); if (i < 0) return
                    const k = l.substring(0, i), v = l.substring(i + 1).trim()
                    if (k === "pp" && v) { gp.havePP = true; gp.profile = v }
                    else if (k === "fx") { try { gp.fx = JSON.parse(v) } catch (e) { } }
                    else if (k === "mic") gp.micMuted = v.indexOf("MUTED") >= 0
                    else if (k === "dnd") gp.dnd = v === "on"
                    else if (k === "nc") { const n = parseInt(v); gp.notifCount = isNaN(n) ? 0 : n }
                    else if (k === "fpson") gp.fpsOn = v === "on"
                })
            }
        }
    }
    // recording: the same file the bar watches (rice-hotcorner writes it while it records)
    Trigger {
        path: Quickshell.env("HOME") + "/.cache/rice/record.json"
        every: 2000
        onContent: function(t) {
            let j = null
            try { j = t.trim() !== "" ? JSON.parse(t) : null } catch (e) { j = null }
            gp.recording = j !== null
            if (j) gp.recStart = j.start || Date.now() / 1000
        }
    }
    function refresh() {
        if (!infoProc.running) infoProc.running = true
        if (!pingProc.running) pingProc.running = true
        now = new Date()
    }
    Timer { interval: 3000; running: gp.open; repeat: true; onTriggered: gp.refresh() }
    Timer { interval: 1000; running: gp.open; repeat: true; onTriggered: { gp.now = new Date(); if (!fpsProc.running) fpsProc.running = true } }
    function sh(cmd) { Quickshell.execDetached(["bash", "-c", cmd]) }
    function bin(a) { Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/" + a[0] + "\" \"${@}\"", "_"].concat(a.slice(1))) }
    function later() { again.restart() }
    Timer { id: again; interval: 700; onTriggered: gp.refresh() }

    Trigger {
        name: "gamebar-open"; fresh: true
        onFired: function(o) {
            const w = o.split(" ")[1] || "toggle"
            if (w === "open" || (w !== "close" && !gp.pre && !gp.queued)) gp.show(); else gp.hide()
        }
    }


    // ---------- the FPS of the last minute ----------
    property var fpsHist: []
    onFpsChanged: if (fps >= 0) fpsHist = fpsHist.concat([fps]).slice(-60)
    readonly property int fpsAvg: fpsHist.length ? Math.round(fpsHist.reduce((a, b) => a + b, 0) / fpsHist.length) : 0
    readonly property int fpsLow: fpsHist.length ? Math.min.apply(null, fpsHist) : 0
    readonly property bool playing: !!win && !!win.title
    // ---------- who makes sound ----------
    readonly property var apps: Pipewire.nodes.values.filter(function(n) { return Vol.isApp(n) })
    PwObjectTracker { objects: gp.open ? gp.apps : [] }
    function label(n) { const p = (n && n.properties) || {}; return p["application.name"] || (n ? n.nickname || n.description || n.name : "") || "?" }
    // ---------- your games, the ones you play most first ----------
    property var usage: ({})
    FileView { path: gp.open ? Quickshell.env("HOME") + "/.cache/rice/launcher-usage.json" : ""; printErrors: false; onLoaded: { try { gp.usage = JSON.parse(text()) } catch (e) { } } }
    readonly property var games: DesktopEntries.applications.values.filter(function(e) { return !e.noDisplay && (e.categories || []).indexOf("Game") >= 0 })
        .map(function(e) { return { id: e.id, name: e.name, icon: e.icon || "" } })
        .sort(function(a, b) { return (gp.usage[b.id] || 0) - (gp.usage[a.id] || 0) || a.name.localeCompare(b.name) }).slice(0, 8)
    function start(id) { const e = DesktopEntries.applications.values.find(function(x) { return x.id === id }); gp.hide(); if (e) e.execute() }
    readonly property bool showGames: !playing && games.length > 0

    readonly property int pad: 18
    readonly property int gap: 12
    cardW: Math.min(920, (screen ? screen.width : 1920) - 80)
    room: pad + 54 + gap + mid.height + gap + 80 + gap + 3 * 50 + 2 * gap + gap + 92 + pad
    cardH: pad + 54 + gap + mid.height + gap + (song ? 80 + gap : 0) + mixer.height + (showGames ? gap + 92 : 0) + pad

    // ---------- pieces ----------
    // a number with its last two minutes behind it
    component Meter: Rectangle {
        id: mt
        property string icon: ""
        property string name: ""
        property string value: ""
        property string sub: ""
        property var hist: []
        property bool hot: false
        property bool na: false
        width: (mid.meterW - gp.gap) / 2; height: (mid.height - gp.gap) / 2; radius: Look.sq ? 0 : Look.rk * 24; color: gp.cards; clip: true
        Sparkline { visible: !mt.na; x: 0; width: parent.width; height: parent.height * 0.5; anchors.bottom: parent.bottom; values: mt.hist; color: mt.hot ? Look.bad : gp.primary; opacity: 0.55 }
        MIcon { x: 14; y: 13; size: 17; name: mt.icon; glyph: ""; color: gp.primary }
        Text { x: 38; y: 12; text: mt.name; color: gp.dim; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold }
        Text { visible: !mt.na; anchors.right: parent.right; anchors.rightMargin: 14; y: 12; text: mt.sub; color: mt.hot ? Look.bad : gp.dim; font.family: Fonts.numbers; font.pixelSize: 12 }
        Text { x: 14; y: 34; text: mt.na ? "–" : mt.value; color: gp.fg; font.family: Fonts.numbers; font.pixelSize: 26; font.weight: Font.Bold }
    }
    // a switch: round, and it squares up while it is on
    component Tile: Rectangle {
        id: tl
        property string icon: ""
        property string name: ""
        property bool on: false
        property color tone: gp.primary
        signal hit()
        width: (mid.tileW - gp.gap * 2) / 3; height: (mid.height - gp.gap * 2) / 3
        radius: Look.sq ? 0 : Look.rk * (tm.pressed ? 12 : on ? 18 : 28); color: on ? tone : (tm.containsMouse ? gp.cardHi : gp.cards)
        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
        Behavior on color { ColorAnimation { duration: 160 } }
        Column { anchors.centerIn: parent; spacing: 3
            MIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 20; name: tl.icon; glyph: ""; color: tl.on ? gp.inkPrimary : gp.fg }
            Text { width: tl.width - 10; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: tl.name; color: tl.on ? gp.inkPrimary : gp.dim; font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.Medium } }
        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); tl.hit() } }
    }

    // ---------- what runs, the time ----------
    Item {
        x: gp.pad; y: gp.pad; width: parent.width - 2 * gp.pad; height: 54
        Blob { width: 54; height: 54; kind: Look.shape; color: gp.primary }
        MIcon { x: 0; width: 54; anchors.verticalCenter: parent.verticalCenter; size: 25; name: "sports_esports"; glyph: ""; color: gp.inkPrimary }
        Column { x: 70; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 70 - hr.width - 20
            Text { width: parent.width; elide: Text.ElideRight; text: gp.playing ? gp.game : Tr.t("Ready to play"); color: gp.fg; font.family: Fonts.title; font.pixelSize: 20; font.weight: Font.Bold }
            Text { width: parent.width; elide: Text.ElideRight; text: gp.fx.gaming === true ? Tr.t("Gaming mode is on: no blur, animations and shadows") : Tr.t("Gaming mode is off"); color: gp.dim; font.family: Fonts.main; font.pixelSize: 12 } }
        Row { id: hr; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 8
            Text { anchors.verticalCenter: parent.verticalCenter; rightPadding: 6; text: gp.two(gp.now.getHours()) + ":" + gp.two(gp.now.getMinutes()); color: gp.fg; font.family: Fonts.numbers; font.pixelSize: 24; font.weight: Font.Bold }
            Repeater { model: [["settings", 0], ["close", 1]]
                delegate: Rectangle { required property var modelData; width: 44; height: 44; radius: Look.sq ? 0 : Look.rk * (cm.pressed ? 12 : 22); color: cm.containsMouse ? gp.cardHi : gp.cards; Behavior on radius { NumberAnimation { duration: 200 } }
                    MIcon { anchors.centerIn: parent; size: 20; name: modelData[0]; glyph: ""; color: gp.fg }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { gp.hide(); if (modelData[1] === 0) gp.bin(["rice-settings", "16"]) } } } } }
    }

    Item {
        id: mid
        x: gp.pad; y: gp.pad + 54 + gp.gap; width: parent.width - 2 * gp.pad; height: 212
        readonly property real fpsW: Math.round(width * 0.27)
        readonly property real meterW: Math.round(width * 0.39)
        readonly property real tileW: width - fpsW - meterW - 2 * gp.gap

        // ---------- the frames ----------
        Rectangle {
            width: mid.fpsW; height: parent.height; radius: Look.sq ? 0 : Look.rk * 30; color: gp.container; clip: true
            Sparkline { visible: gp.fpsHist.length > 1; width: parent.width; height: parent.height * 0.42; anchors.bottom: parent.bottom; values: gp.fpsHist; peak: Math.max(30, Math.max.apply(null, gp.fpsHist.concat([0])) * 1.1); color: gp.primary; opacity: 0.8 }
            Text { x: 18; y: 15; text: "FPS"; color: gp.primary; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Bold }
            Text { x: 16; y: 28; visible: gp.fps >= 0; text: gp.fps; color: gp.inkContainer; font.family: Fonts.numbers; font.pixelSize: 68; font.weight: Font.Black }
            Text { visible: gp.fps >= 0; anchors.right: parent.right; anchors.rightMargin: 16; y: 16; horizontalAlignment: Text.AlignRight; lineHeight: 1.15
                text: Tr.t("avg") + " " + gp.fpsAvg + "\n" + Tr.t("low") + " " + gp.fpsLow; color: Qt.alpha(gp.inkContainer, 0.75); font.family: Fonts.numbers; font.pixelSize: 12 }
            MIcon { visible: gp.fps < 0; x: 16; y: 42; size: 50; name: "speed"; glyph: ""; color: gp.inkContainer }
            Text { visible: gp.fps < 0; x: 18; y: 108; width: parent.width - 36; wrapMode: Text.WordWrap; text: gp.fpsOn ? Tr.t("Start the game with mangohud to see them") : Tr.t("MangoHud tells how many there are"); color: Qt.alpha(gp.inkContainer, 0.75); font.family: Fonts.main; font.pixelSize: 11 }
            Rectangle { visible: gp.fps < 0; x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 16; width: parent.width - 32; height: 36; radius: Look.sq ? 0 : Look.rk * 18; color: gp.fpsOn ? "transparent" : gp.primary; border.width: gp.fpsOn ? 1 : 0; border.color: Qt.alpha(gp.inkContainer, 0.3)
                Text { anchors.centerIn: parent; text: gp.fpsOn ? Tr.t("MangoHud on") : Tr.t("Use MangoHud"); color: gp.fpsOn ? gp.inkContainer : gp.inkPrimary; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { gp.bin(["rice-fps", gp.fpsOn ? "off" : "on"]); gp.fpsOn = !gp.fpsOn } } }
        }
        // ---------- the computer ----------
        Grid {
            x: mid.fpsW + gp.gap; columns: 2; spacing: gp.gap
            Meter { icon: "memory"; name: "CPU"; value: Math.round(gp.st.cpu) + "%"; sub: gp.st.temp > 0 ? gp.st.temp + "°" : ""; hot: gp.st.temp >= 88; hist: Stats.hist.cpu || [] }
            Meter { icon: "developer_board"; name: "GPU"; na: !gp.haveGpu; value: Math.round(gp.st.gpu) + "%"; sub: gp.st.gtemp > 0 ? gp.st.gtemp + "°" : ""; hot: gp.st.gtemp >= 88; hist: Stats.hist.gpu || [] }
            Meter { icon: "memory_alt"; name: "RAM"; value: Math.round(gp.st.ram) + "%"; sub: gp.st.ramu + " / " + Math.round(gp.st.ramt) + " GB"; hot: gp.st.ram >= 92; hist: Stats.hist.ram || [] }
            Meter { icon: "network_ping"; name: "Ping"; na: gp.ping < 0; value: gp.ping + " ms"; sub: "1.1.1.1"; hot: gp.ping > 120; hist: gp.pings.map(function(v) { return Math.min(100, v) }) }
        }
        // ---------- what you switch ----------
        Grid {
            x: mid.fpsW + mid.meterW + 2 * gp.gap; columns: 3; spacing: gp.gap
            Tile { icon: "sports_esports"; name: Tr.t("Gaming mode"); on: gp.fx.gaming === true
                onHit: { const n = JSON.parse(JSON.stringify(gp.fx)); n.gaming = !on; gp.fx = n; gp.bin(["rice-effects", "gaming", n.gaming ? "on" : "off"]); gp.later() } }
            Tile { icon: "speed"; name: Tr.t("Overlay"); on: !!(gp.hud.perf && gp.hud.perf.on); onHit: gp.bin(["rice-hud", "toggle", "perf", on ? "off" : "on"]) }
            Tile { icon: "keyboard"; name: Tr.t("Keystrokes"); on: !!(gp.hud.keys && gp.hud.keys.on); onHit: gp.bin(["rice-hud", "toggle", "keys", on ? "off" : "on"]) }
            Tile { icon: gp.recording ? "stop_circle" : "videocam"; name: gp.recording ? gp.recTime : Tr.t("Record"); on: gp.recording; tone: Look.bad
                onHit: { if (gp.recording) { gp.bin(["rice-hotcorner", "record", "stop"]); gp.recording = false } else { gp.recStart = Date.now() / 1000; gp.hide(); recT.restart() } } }
            Tile { icon: "photo_camera"; name: Tr.t("Screenshot"); onHit: { gp.hide(); shotT.restart() } }
            Tile { icon: gp.micMuted ? "mic_off" : "mic"; name: Tr.t("Microphone"); on: gp.micMuted; tone: Look.bad; onHit: { gp.bin(["rice-volume", "mic"]); gp.micMuted = !gp.micMuted; gp.later() } }
            Tile { icon: gp.dnd ? "notifications_off" : "notifications"; name: Tr.t("Silence"); on: gp.dnd; onHit: { gp.bin(["rice-cc", "dnd", gp.dnd ? "off" : "on"]); gp.dnd = !gp.dnd; gp.later() } }
            Tile { icon: gp.profile === "performance" ? "bolt" : gp.profile === "power-saver" ? "eco" : "balance"; name: !gp.havePP ? Tr.t("Power") : Tr.t(gp.profile === "performance" ? "Full power" : gp.profile === "power-saver" ? "Saving" : "Balanced"); on: gp.profile === "performance"; opacity: gp.havePP ? 1 : 0.45
                onHit: { if (!gp.havePP) return; const n = on ? "balanced" : gp.profile === "balanced" ? "power-saver" : "performance"; gp.profile = n; gp.bin(["rice-services", "profile", n]); gp.later() } }
            Tile { icon: "tune"; name: Tr.t("Overlay parts"); onHit: { gp.hide(); gp.bin(["rice-settings", "43"]) } }
        }
        Timer { id: shotT; interval: 450; onTriggered: gp.bin(["rice-hotcorner", "shot", "region"]) }
        Timer { id: recT; interval: 450; onTriggered: gp.bin(["rice-hotcorner", "record", "full"]) }
    }

    // ---------- the song ----------
    Rectangle {
        id: tune
        visible: gp.song
        x: gp.pad; y: mid.y + mid.height + gp.gap; width: parent.width - 2 * gp.pad; height: 80; radius: Look.sq ? 0 : Look.rk * 28; color: gp.cards
        Rectangle { x: 12; y: 12; width: 56; height: 56; radius: Look.sq ? 0 : Look.rk * 18; color: gp.container
            MIcon { anchors.centerIn: parent; size: 26; name: "music_note"; glyph: "\uf001"; color: gp.inkContainer }
            RoundImage { anchors.fill: parent; cornerRadius: Look.sq ? 0 : 18; source: gp.pre || gp.open ? Player.art : "" } }
        Column { id: tuneT; x: 84; anchors.verticalCenter: parent.verticalCenter; width: Math.round((parent.width - 84) * 0.34); spacing: 2
            Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: Player.title; color: gp.fg; font.family: Fonts.main; font.pixelSize: 15; font.weight: Font.Bold }
            Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; visible: text !== ""; text: Player.artist; color: gp.dim; font.family: Fonts.main; font.pixelSize: 12 } }
        Text { id: tuneA; visible: Player.length > 0; x: tuneT.x + tuneT.width + 16; anchors.verticalCenter: parent.verticalCenter; width: 40; horizontalAlignment: Text.AlignRight; text: Player.clock(Player.pos); color: gp.dim; font.family: Fonts.numbers; font.pixelSize: 12 }
        WavyLine { visible: Player.length > 0 && gp.open; anchors.left: tuneA.right; anchors.leftMargin: 10; anchors.right: tuneB.left; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
            value: Player.frac; moving: Player.playing; color: gp.primary; track: Qt.alpha(gp.fg, 0.14); seekable: true; onMoved: function(v) { Player.seekTo(v) } }
        Text { id: tuneB; visible: Player.length > 0; anchors.right: tuneR.left; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; width: 40; text: Player.clock(Player.length); color: gp.dim; font.family: Fonts.numbers; font.pixelSize: 12 }
        Row { id: tuneR; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 6
            Repeater { model: [["skip_previous", "\uf048"], ["play", "\uf04b"], ["skip_next", "\uf051"]]
                delegate: Rectangle { id: tb; required property var modelData; required property int index
                    readonly property bool big: index === 1
                    anchors.verticalCenter: parent.verticalCenter; width: big ? 60 : 44; height: big ? 52 : 44
                    // the big one: round while it is paused, squarer while it plays
                    radius: Look.sq ? 0 : Look.rk * (tbm.pressed ? 10 : big ? (Player.playing ? 17 : 26) : 22); color: big ? gp.primary : tbm.containsMouse ? gp.cardHi : "transparent"
                    Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                    MIcon { anchors.centerIn: parent; size: tb.big ? 28 : 24; filled: true; name: tb.big ? (Player.playing ? "pause" : "play_arrow") : tb.modelData[0]; glyph: tb.big && Player.playing ? "\uf04c" : tb.modelData[1]; color: tb.big ? gp.inkPrimary : gp.fg }
                    MouseArea { id: tbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { if (tb.index === 0) Player.prev(); else if (tb.index === 1) Player.toggle(); else Player.next() } } } } }
    }

    // ---------- the sound of the game, of the others, the brightness ----------
    Grid {
        id: mixer
        x: gp.pad; y: mid.y + mid.height + gp.gap + (gp.song ? 80 + gp.gap : 0); width: parent.width - 2 * gp.pad; columns: 2; spacing: gp.gap
        readonly property real cw: (width - gp.gap) / 2
        CardVol { width: mixer.cw; height: 50; bp: gp.bp; main: true; name: Tr.t("Volume"); v: Vol.of(gp.sink); off: !!(gp.sink && gp.sink.audio && gp.sink.audio.muted); onMoved: function(x) { Vol.set(gp.sink, x) } onHit: if (gp.sink && gp.sink.audio) gp.sink.audio.muted = !gp.sink.audio.muted; onNudged: function(d) { Vol.nudge(gp.sink, d) } }
        CardVol { visible: gp.bright >= 0; width: mixer.cw; height: 50; bp: gp.bp; name: Tr.t("Brightness"); icon: "brightness_6"; v: gp.bright / 100
            function put(x) { Bright.put(x * 100) }
            onMoved: function(x) { put(x) } onNudged: function(d) { put(v + d) } }
        Repeater { model: gp.apps.slice(0, 4)
            delegate: CardVol { required property var modelData; width: mixer.cw; height: 50; bp: gp.bp; name: gp.label(modelData); icon: "graphic_eq"; v: Vol.of(modelData); off: !!modelData.audio && modelData.audio.muted
                iconSrc: { const p = modelData.properties || {}; const n = p["application.icon-name"] || p["application.process.binary"] || ""; return n !== "" ? Icons.get(n, true) : "" }
                onMoved: function(x) { Vol.set(modelData, x) } onHit: if (modelData.audio) modelData.audio.muted = !modelData.audio.muted; onNudged: function(d) { Vol.nudge(modelData, d) } } }
    }

    // ---------- your games ----------
    Rectangle {
        visible: gp.showGames
        x: gp.pad; y: mixer.y + mixer.height + gp.gap; width: parent.width - 2 * gp.pad; height: 92; radius: Look.sq ? 0 : Look.rk * 28; color: gp.cards
        Row { anchors.centerIn: parent
            Repeater { model: gp.showGames ? gp.games : []
                delegate: Item { id: gm; required property var modelData; width: 106; height: 88
                    Rectangle { anchors.fill: parent; anchors.margins: 3; radius: Look.sq ? 0 : Look.rk * 22; color: gp.cardHi; opacity: gmm.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 120 } } }
                    AppIcon { anchors.horizontalCenter: parent.horizontalCenter; y: 9; size: 46; name: gm.modelData.icon; keys: [gm.modelData.id, gm.modelData.name]; colors: np; hover: gmm.containsMouse; pressed: gmm.pressed }
                    Text { x: 5; y: 62; width: parent.width - 10; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: gm.modelData.name; color: gp.fg; font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.Medium }
                    MouseArea { id: gmm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: gp.start(gm.modelData.id) } } } }
    }
}
