import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Shapes

// Settings > Home (Reimagined): your computer at a glance (rice-stats), what plays (MPRIS), the weather (rice-weather),
// the switches you flip most (rice-services), the ways into the pages, and the settings of this window and the mouse.
// Nothing here runs while the page is not on the screen.
Item {
    id: page
    property var ctl
    readonly property bool live: page.visible && Prefs.shown
    readonly property string home: Quickshell.env("HOME")
    readonly property string user: Quickshell.env("USER")
    property date now: new Date()
    property string uptime: ""
    function greeting() {
        const h = now.getHours()
        return h < 5 ? I18n.t("Good night") : (h < 12 ? I18n.t("Good morning") : (h < 18 ? I18n.t("Good afternoon") : I18n.t("Good evening")))
    }
    function themeName() {
        const l = page.ctl.schemes || []
        for (let i = 0; i < l.length; i++) if (l[i].key === page.ctl.colorMode) return l[i].name
        return page.ctl.colorMode
    }

    // ---------- the computer ----------
    property var st: null
    Process {
        property bool background: true
        command: [page.home + "/.local/bin/rice-stats", "2"]
        running: page.live
        stdout: SplitParser { onRead: function(line) { try { page.st = JSON.parse(line) } catch (e) { } } }
    }
    function num(v) { return Number(v).toLocaleString(I18n.loc, "f", v < 10 ? 1 : 0) }
    function speed(b) { return b >= 1048576 ? num(b / 1048576) + " MB/s" : Math.round(b / 1024) + " kB/s" }
    readonly property var gauges: {
        const s = page.st, w = I18n.t("Measuring...")
        const l = [
            { n: I18n.t("Processor"), v: s ? s.cpu : 0, d: s ? [s.temp > 0 ? s.temp + " °C" : "", s.cores + " " + I18n.t("threads")].filter(x => x !== "").join("  ·  ") : w },
            { n: I18n.t("Memory"), v: s ? s.ram : 0, d: s ? num(s.ramu) + " / " + num(s.ramt) + " GB" : w },
            { n: I18n.t("Disk"), v: s ? s.disk : 0, d: s ? num(s.disku) + " / " + num(s.diskt) + " GB" : w }
        ]
        if (s && s.bat >= 0) l.push({ n: I18n.t("Battery"), v: s.bat, d: s.charging ? I18n.t("Charging") : I18n.t("On battery"), good: true })
        else if (s && (s.gpu > 0 || s.gtemp > 0)) l.push({ n: I18n.t("Graphics"), v: s.gpu, d: s.gtemp > 0 ? s.gtemp + " °C" : "" })
        else l.push({ n: I18n.t("Network"), v: -1, d: s ? "↓ " + speed(s.rx) : w, d2: s ? "↑ " + speed(s.tx) : "" })
        return l
    }
    // a ring that glides to its value
    component Ring: Item {
        id: rg
        property real value: 0
        property color col: M3.primary
        property real shown: value
        Behavior on shown { NumberAnimation { duration: M3.d(700); easing.type: Easing.OutCubic } }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeWidth: 8; strokeColor: M3.surfaceHighest; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: rg.width / 2; centerY: rg.height / 2; radiusX: rg.width / 2 - 5; radiusY: radiusX; startAngle: 135; sweepAngle: 270 } }
            ShapePath { strokeWidth: 8; strokeColor: rg.col; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: rg.width / 2; centerY: rg.height / 2; radiusX: rg.width / 2 - 5; radiusY: radiusX; startAngle: 135; sweepAngle: Math.max(1, 270 * Math.min(100, rg.shown) / 100) } }
        }
    }

    // ---------- the music ----------
    readonly property var pl: {
        const l = Mpris.players.values
        for (let i = 0; i < l.length; i++) if (l[i].isPlaying) return l[i]
        return l.length > 0 ? l[0] : null
    }
    property real pos: 0
    onPlChanged: pos = pl ? pl.position : 0
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: page.live && page.pl !== null && page.pl.isPlaying; onTriggered: { page.pl.positionChanged(); page.pos = page.pl.position } }
    readonly property real len: pl && pl.length > 0 ? pl.length : 0
    function clock(sec) { const v = Math.max(0, Math.floor(sec)), s = v % 60; return Math.floor(v / 60) + ":" + (s < 10 ? "0" + s : s) }

    // ---------- the weather ----------
    property var wx: null
    property bool wxAsked: false
    Process {
        id: wxP
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-weather\" json 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { page.wxAsked = true; try { const j = JSON.parse(text.trim().split("\n").pop()); page.wx = j && j.temp !== undefined ? j : null } catch (e) { page.wx = null } } }
    }
    Timer { interval: 1800000; repeat: true; triggeredOnStart: true; running: page.live; onTriggered: if (!wxP.running) wxP.running = true }
    readonly property bool night: now.getHours() >= 19 || now.getHours() < 6
    function wxIcon(c, night) {
        const s = (c || "").toLowerCase()
        if (/thunder/.test(s)) return "thunderstorm"
        if (/snow|sleet|ice|blizzard/.test(s)) return "weather_snowy"
        if (/rain|drizzle|shower/.test(s)) return "rainy"
        if (/fog|mist|haze/.test(s)) return "foggy"
        if (/partly/.test(s)) return night ? "partly_cloudy_night" : "partly_cloudy_day"
        if (/cloud|overcast/.test(s)) return "cloud"
        return night ? "bedtime" : "clear_day"
    }

    // ---------- the switches ----------
    property var sv: ({ have: {} })
    property bool gaming: false
    Process {
        id: svP
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-services\" state 2>/dev/null; echo; \"$HOME/.local/bin/rice-effects\" state 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: {
            const l = text.split("\n").filter(x => x.trim() !== "")
            try { page.sv = JSON.parse(l[0]) } catch (e) { }
            try { page.gaming = JSON.parse(l[1]).gaming === true } catch (e) { }
        } }
    }
    Timer { id: svAgain; interval: 1600; onTriggered: if (!svP.running) svP.running = true }
    onLiveChanged: if (live) { if (!svP.running) svP.running = true; readProfile(); now = new Date() }
    Component.onCompleted: if (live) svP.running = true
    function flip(k, on) {
        if (k === "gaming") { gaming = on; Quickshell.execDetached([home + "/.local/bin/rice-effects", "gaming", on ? "on" : "off"]) }
        else { const n = Object.assign({}, sv); n[k] = on; sv = n; Quickshell.execDetached([home + "/.local/bin/rice-services", "set", k, on ? "on" : "off"]) }
        svAgain.restart()
    }
    readonly property var tiles: {
        const h = sv.have || {}, l = []
        if (h.nmcli) l.push({ k: "wifi", n: I18n.t("Wi-Fi"), s: "wifi", o: "wifi_off", on: sv.wifi === true })
        if (h.bluetoothctl) l.push({ k: "bluetooth", n: I18n.t("Bluetooth"), s: "bluetooth", o: "bluetooth_disabled", on: sv.bluetooth === true })
        l.push({ k: "dnd", n: I18n.t("Do Not Disturb"), s: "do_not_disturb_on", o: "notifications", on: sv.dnd === true })
        if (h.hyprsunset) l.push({ k: "nightlight", n: I18n.t("Night light"), s: "nightlight", o: "nightlight", on: sv.nightlight === true })
        l.push({ k: "awake", n: I18n.t("Keep awake"), s: "coffee", o: "coffee", on: sv.awake === true })
        l.push({ k: "gaming", n: I18n.t("Gaming mode"), s: "sports_esports", o: "sports_esports", on: gaming })
        return l
    }

    // Profiles: the power mode of this computer (power-profiles-daemon). Only the modes this computer has are shown.
    property string profile: ""
    property var profiles: []
    function readProfile() { if (!profProc.running) profProc.running = true }
    property string wanted: ""
    function setProfile(k) {
        profile = k
        wanted = k
        setProc.command = ["bash", "-c", "\"$HOME/.local/bin/rice-services\" profile \"$1\" >/dev/null 2>&1; \"$HOME/.local/bin/rice-services\" profile get", "_", k]
        setProc.running = true
    }
    function pname(k) { return k === "power-saver" ? I18n.t("Power saver") : (k === "balanced" ? I18n.t("Balanced") : I18n.t("Performance")) }
    // switches, then reads back what the computer really runs now (and says so when it did not switch)
    Process {
        id: setProc
        stdout: StdioCollector {
            onStreamFinished: {
                const now = text.trim().split("\n").pop().trim()
                if (now === page.wanted) page.ctl.status = I18n.t("Profile: ") + page.pname(now)
                else page.ctl.status = I18n.t("The power mode did not change (power-profiles-daemon said no)")
                page.readProfile()
            }
        }
    }
    // power-profiles-daemon is installed but not running: turn it on now and at every start (asks for your password).
    // V4.95: rice-services pp start unmasks it, starts a password agent when none runs, waits until the modes are
    // there and says why not (tlp / auto-cpufreq / tuned take its place); before, it often said nothing and did nothing
    property bool ppBusy: false
    property string ppWhy: ""
    Process {
        id: startPP
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-services\" pp start 2>&1 | tail -1"]
        onRunningChanged: if (running) { page.ppBusy = true; page.ctl.status = I18n.t("Turning on power modes…") }
        stdout: StdioCollector {
            onStreamFinished: {
                const r = text.trim()
                page.ppBusy = false
                if (r === "ok") page.ctl.status = I18n.t("Power modes are on")
                else if (r.indexOf("conflict:") === 0) page.ctl.status = I18n.t("Power modes are off because this app controls power: ") + r.substring(9)
                else page.ctl.status = I18n.t("Could not start power-profiles-daemon") + (r.indexOf("fail:") === 0 && r.length > 5 ? " (" + r.substring(5) + ")" : "")
                page.readProfile()
            }
        }
    }
    property bool ppInstalled: false
    Process {
        id: profProc
        // every mode this computer has and the one on now (over D-Bus, so tuned-ppd and a broken powerprofilesctl work too)
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-services\" pp state 2>/dev/null"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    page.ppInstalled = j.installed === true
                    page.profiles = j.profiles || []
                    page.profile = j.active || ""
                    page.ppWhy = j.why || ""
                } catch (e) { }
            }
        }
    }

    Timer { interval: 15000; running: Prefs.shown; repeat: true; onTriggered: page.now = new Date() }
    Process {
        id: upProc
        command: ["bash", "-c", "cut -d. -f1 /proc/uptime"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const t = parseInt(text.trim())
                if (isNaN(t)) return
                const d = Math.floor(t / 86400), h = Math.floor(t % 86400 / 3600), m = Math.floor(t % 3600 / 60)
                page.uptime = (d > 0 ? d + "d " : "") + (h > 0 ? h + "h " : "") + m + "m"
            }
        }
    }
    Timer { interval: 60000; running: Prefs.shown; repeat: true; onTriggered: upProc.running = true }

    // it is there for this kind of processor
    property bool rust: false
    Process { running: true; command: [page.home + "/.local/bin/rice-engine", "have"]; onExited: function(code) { page.rust = code === 0 } }

    PageScroll {
        anchors.fill: parent
        side: 12; spacing: 12; tail: 60

        // ---------- the computer ----------
        Row {
            id: gRow
            width: parent.width
            spacing: 12
            Repeater {
                model: 4
                delegate: Rectangle {
                    id: gc0
                    required property int index
                    readonly property var g: page.gauges[index]
                    readonly property bool ring: g.v >= 0
                    // a full disk, a hot processor, an empty battery: the warm color
                    readonly property bool warn: g.good ? g.v <= 15 : g.v >= 90
                    width: (gRow.width - 36) / 4; height: 116
                    radius: M3.sq ? 0 : M3.rk * (M3.rL)
                    color: gM.containsMouse ? M3.cardHi : M3.card
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Ring {
                        id: rgi
                        visible: gc0.ring
                        x: 16; anchors.verticalCenter: parent.verticalCenter
                        width: 80; height: 80
                        value: Math.max(0, gc0.g.v)
                        col: gc0.warn ? M3.error : M3.primary
                        Row { anchors.centerIn: parent
                            T { text: Math.round(Math.max(0, gc0.g.v)); font.pixelSize: 21; font.weight: Font.DemiBold }
                            T { text: "%"; font.pixelSize: 11; color: M3.inkDim; anchors.baseline: parent.children[0].baseline } }
                    }
                    Rectangle {
                        visible: !gc0.ring
                        x: 20; anchors.verticalCenter: parent.verticalCenter
                        width: 64; height: 64; radius: M3.sq ? 0 : M3.rk * 32; color: M3.tones[7].box
                        Icon { anchors.centerIn: parent; name: "swap_vert"; glyph: "\uf07d"; size: 28; color: M3.tones[7].inkBox }
                    }
                    Column {
                        anchors.left: parent.left; anchors.leftMargin: 110; anchors.right: parent.right; anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        T { text: gc0.g.n; font.pixelSize: 14; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideRight }
                        T { kind: "reading"; visible: text !== ""; text: gc0.g.d; font.pixelSize: 12; color: M3.inkDim; width: parent.width; elide: Text.ElideRight }
                        T { kind: "reading"; visible: text !== ""; text: gc0.g.d2 || ""; font.pixelSize: 12; color: M3.inkDim; width: parent.width; elide: Text.ElideRight }
                    }
                    // the details: Care
                    MouseArea { id: gM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.ctl.page = 41 }
                }
            }
        }

        // ---------- the music and the weather ----------
        Row {
            id: mwRow
            width: parent.width
            spacing: 12
            Rectangle {
                id: mus
                width: Math.round((mwRow.width - 12) * 0.56); height: 172
                radius: M3.sq ? 0 : M3.rk * (M3.rL)
                color: M3.card
                clip: true
                RoundImage {
                    id: cov
                    visible: page.pl !== null && source !== ""
                    x: 18; y: 18; width: 136; height: 136
                    cornerRadius: 20
                    source: page.pl && page.pl.trackArtUrl ? page.pl.trackArtUrl : ""
                }
                Rectangle {
                    visible: !cov.visible
                    x: 18; y: 18; width: 136; height: 136; radius: M3.sq ? 0 : M3.rk * 20; color: M3.secondaryContainer
                    Icon { anchors.centerIn: parent; name: "music_note"; glyph: "\uf001"; size: 44; color: M3.inkSecondaryC }
                }
                Column {
                    anchors.left: parent.left; anchors.leftMargin: 176; anchors.right: parent.right; anchors.rightMargin: 20
                    y: 22; spacing: 3
                    T { text: page.pl ? (page.pl.trackTitle || I18n.t("Unknown")) : I18n.t("Nothing is playing"); font.pixelSize: 18; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideRight }
                    T { kind: "reading"; text: page.pl ? (page.pl.trackArtist || page.pl.identity || "") : I18n.t("Start music or a video in any app, it shows up here"); font.pixelSize: 13; color: M3.inkDim; width: parent.width
                        wrapMode: page.pl ? Text.NoWrap : Text.WordWrap; elide: Text.ElideRight; maximumLineCount: page.pl ? 1 : 3 }
                }
                // how far it is (click to go there)
                Item {
                    visible: page.pl !== null && page.len > 0
                    anchors.left: parent.left; anchors.leftMargin: 176; anchors.right: parent.right; anchors.rightMargin: 20
                    y: 76; height: 22
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: M3.sq ? 0 : M3.rk * 3; color: M3.surfaceHighest
                        Rectangle { width: parent.width * Math.max(0, Math.min(1, page.pos / Math.max(1, page.len))); height: 6; radius: M3.sq ? 0 : M3.rk * 3; color: M3.primary } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: function(m) { if (page.pl && page.pl.canSeek) { page.pl.position = page.len * m.x / width; page.pos = page.pl.position } } }
                }
                Row {
                    visible: page.pl !== null
                    anchors.left: parent.left; anchors.leftMargin: 176; y: 108; spacing: 8
                    component Bt: Rectangle {
                        id: bt
                        property string s: ""
                        property string g: ""
                        property bool big: false
                        signal hit()
                        width: big ? 62 : 44; height: 44; radius: M3.sq ? 0 : M3.rk * (btM.pressed ? 12 : 22)
                        color: big ? M3.primary : (btM.containsMouse ? M3.surfaceHighest : M3.secondaryContainer)
                        opacity: enabled ? 1 : 0.4
                        Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                        Icon { anchors.centerIn: parent; name: bt.s; glyph: bt.g; size: 21; color: bt.big ? M3.inkPrimary : M3.inkSecondaryC }
                        MouseArea { id: btM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bt.hit() }
                    }
                    Bt { s: "skip_previous"; g: "\uf048"; enabled: page.pl !== null && page.pl.canGoPrevious; onHit: page.pl.previous() }
                    Bt { big: true; s: page.pl && page.pl.isPlaying ? "pause" : "play_arrow"; g: page.pl && page.pl.isPlaying ? "\uf04c" : "\uf04b"; onHit: if (page.pl.canTogglePlaying) page.pl.togglePlaying() }
                    Bt { s: "skip_next"; g: "\uf051"; enabled: page.pl !== null && page.pl.canGoNext; onHit: page.pl.next() }
                }
                T { visible: page.pl !== null && page.len > 0; anchors.right: parent.right; anchors.rightMargin: 20; y: 122; text: page.clock(page.pos) + " / " + page.clock(page.len); font.pixelSize: 12; color: M3.inkDim }
            }
            Rectangle {
                id: wxc
                width: mwRow.width - mus.width - 12; height: 172
                radius: M3.sq ? 0 : M3.rk * (M3.rL)
                color: M3.card
                clip: true
                // no weather: why, and where to turn it on
                Column {
                    visible: page.wx === null
                    anchors.left: parent.left; anchors.leftMargin: 20; anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    T { text: I18n.t("Weather"); font.pixelSize: 18; font.weight: Font.DemiBold }
                    T { kind: "reading"; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim
                        text: page.wxAsked ? I18n.t("Say where you are, and the weather shows here, on the bar and in the widget") : I18n.t("Measuring...") }
                    Btn { visible: page.wxAsked; text: I18n.t("Set the place"); sym: "location_on"; icon: "\uf041"; onClicked: page.ctl.page = 26 }
                }
                Rectangle {
                    visible: page.wx !== null
                    x: 18; y: 18; width: 60; height: 60; radius: M3.sq ? 0 : M3.rk * 30; color: M3.primaryContainer
                    Icon { anchors.centerIn: parent; name: page.wx ? page.wxIcon(page.wx.cond, page.night) : ""; glyph: "\uf0c2"; size: 30; color: M3.inkPrimaryC }
                }
                T { visible: page.wx !== null; x: 92; y: 14; text: page.wx ? page.wx.temp + "°" : ""; font.pixelSize: 38; font.weight: Font.Medium }
                Column {
                    visible: page.wx !== null
                    anchors.left: parent.left; anchors.leftMargin: 170; anchors.right: parent.right; anchors.rightMargin: 16; y: 22; spacing: 3
                    T { text: page.wx ? I18n.wx(page.wx.cond) : ""; font.pixelSize: 14; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideRight }
                    T { kind: "reading"; text: page.wx ? [page.wx.place, "↑ " + page.wx.hi + "°  ↓ " + page.wx.lo + "°"].filter(x => x).join("  ·  ") : ""; font.pixelSize: 12; color: M3.inkDim; width: parent.width; elide: Text.ElideRight }
                }
                Row {
                    id: hrs
                    visible: page.wx !== null
                    x: 14; y: 92; width: parent.width - 28; height: 68
                    readonly property var l: page.wx && page.wx.hours ? page.wx.hours.slice(0, 5) : []
                    Repeater {
                        model: hrs.l
                        delegate: Column {
                            required property var modelData
                            width: hrs.width / Math.max(1, hrs.l.length); spacing: 3
                            T { anchors.horizontalCenter: parent.horizontalCenter; text: (modelData.h < 10 ? "0" : "") + modelData.h + ":00"; font.pixelSize: 11; color: M3.inkDim }
                            Icon { anchors.horizontalCenter: parent.horizontalCenter; name: page.wxIcon(modelData.c, modelData.h >= 19 || modelData.h < 6); glyph: "\uf0c2"; size: 18; color: M3.primary }
                            T { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.t + "°"; font.pixelSize: 13; font.weight: Font.DemiBold }
                        }
                    }
                }
            }
        }

        // ---------- the switches ----------
        Grid {
            id: tg
            width: parent.width
            columns: page.tiles.length > 4 && page.tiles.length !== 5 ? 3 : page.tiles.length
            spacing: 10
            Repeater {
                model: page.tiles.length
                delegate: Rectangle {
                    id: tl
                    required property int index
                    readonly property var m: page.tiles[index] || ({ n: "", s: "", o: "", on: false, k: "" })
                    width: (tg.width - (tg.columns - 1) * tg.spacing) / tg.columns; height: 64
                    radius: M3.sq ? 0 : M3.rk * (tl.m.on ? 20 : 32)
                    color: tl.m.on ? M3.primary : (tlM.containsMouse ? M3.cardHi : M3.card)
                    scale: tlM.pressed ? 0.97 : 1
                    Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                    Behavior on color { ColorAnimation { duration: 160 } }
                    Behavior on scale { NumberAnimation { duration: 120 } }
                    Icon { id: tli; x: 22; anchors.verticalCenter: parent.verticalCenter; name: tl.m.on ? tl.m.s : tl.m.o; glyph: "\uf111"; size: 22; color: tl.m.on ? M3.inkPrimary : M3.ink }
                    Column {
                        anchors.left: tli.right; anchors.leftMargin: 14; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                        T { width: parent.width; elide: Text.ElideRight; text: tl.m.n; font.pixelSize: 14; font.weight: Font.DemiBold; color: tl.m.on ? M3.inkPrimary : M3.ink }
                        T { text: tl.m.on ? I18n.t("On") : I18n.t("Off"); font.pixelSize: 12; color: tl.m.on ? M3.inkPrimary : M3.inkDim; opacity: tl.m.on ? 0.75 : 1 }
                    }
                    MouseArea { id: tlM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play(tl.m.on ? "switch-off" : "switch-on"); page.flip(tl.m.k, !tl.m.on) } }
                }
            }
        }

        // V10: this window in Rust, as a test (rust/settings, bin/rice-engine): it runs these same files. The window closes and the
        // other one opens on Home
        ToggleRow {
            visible: page.rust
            label: I18n.t("Switch to Rust")
            desc: I18n.t("A test: the whole shell runs in Rust instead of Quickshell, with its widgets, Edit mode, Settings, the apps and the lock screen. It looks the same and needs much less memory. The shell starts again once")
            checked: Quickshell.env("RICE_IN_RUST") === "1"
            onToggled: function(v) { Quickshell.execDetached([page.home + "/.local/bin/rice-engine", v ? "rust" : "quickshell", "0"]) }
        }

        SectionTitle { text: I18n.t("This computer") }
        SegRow {
            visible: page.profiles.length > 0
            label: I18n.t("Power mode")
            desc: I18n.t("How fast this computer runs, and how much power it uses")
            options: ["power-saver", "balanced", "performance"].filter(k => page.profiles.indexOf(k) >= 0).map(k => ({ label: page.pname(k), value: k }))
            current: page.profile
            onChosen: function(k) { page.setProfile(k) }
        }
        SettingRow {
            visible: page.profiles.length === 0 && page.ppInstalled && ["tlp", "auto-cpufreq", "tuned"].indexOf(page.ppWhy) < 0
            label: I18n.t("Power mode")
            desc: I18n.t("power-profiles-daemon is installed but not running. Turning it on asks for your password")
            reserved: 180
            Btn { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                text: page.ppBusy ? I18n.t("Turning on…") : I18n.t("Turn on"); sym: "bolt"; icon: ""; primary: true
                onClicked: if (!startPP.running) startPP.running = true }
        }
        ToggleRow {
            label: I18n.t("Window blur")
            desc: I18n.t("Blur behind the bar, notifications and see-through windows")
            checked: page.ctl.hv["decoration.blur.enabled"] !== false
            onToggled: function(v) { page.ctl.hset("decoration.blur.enabled", v) }
        }
        ToggleRow {
            label: I18n.t("Animations")
            desc: I18n.t("Windows and workspaces move smoothly. Off is the lightest")
            checked: page.ctl.ha.enabled !== false
            onToggled: function(v) { page.ctl.setAnim("enabled", v) }
        }

        SectionTitle { text: I18n.t("This window") }
        SliderRow {
            label: I18n.t("Window size")
            desc: I18n.t("Make this Settings window smaller or bigger")
            from: 75; to: 150; step: 5; unit: " %"
            value: Math.round(Prefs.size * 100)
            onCommitted: function(v) { Prefs.setSize(v / 100) }
        }
        SliderRow {
            label: I18n.t("Settings scroll speed")
            desc: I18n.t("Wheel and touchpad scrolling in this window")
            from: 0.3; to: 3; step: 0.05; decimals: 2; unit: "x"
            value: Prefs.scroll
            onCommitted: function(v) { Prefs.setScroll(v) }
        }

        SectionTitle { text: I18n.t("Mouse & touchpad"); sub: I18n.t("System-wide, for every app.") }

        SliderRow {
            label: I18n.t("Mouse wheel speed")
            desc: I18n.t("How far one notch scrolls, everywhere")
            from: 0.2; to: 3; step: 0.1; decimals: 1; unit: "x"
            value: page.ctl.hv["input.scroll_factor"] !== undefined ? page.ctl.hv["input.scroll_factor"] : 1
            onCommitted: function(v) { page.ctl.hset("input.scroll_factor", Math.round(v * 10) / 10) }
        }
        SliderRow {
            label: I18n.t("Touchpad scroll speed")
            desc: I18n.t("Two-finger scrolling, everywhere")
            from: 0.2; to: 3; step: 0.1; decimals: 1; unit: "x"
            value: page.ctl.hv["input.touchpad.scroll_factor"] !== undefined ? page.ctl.hv["input.touchpad.scroll_factor"] : 1
            onCommitted: function(v) { page.ctl.hset("input.touchpad.scroll_factor", Math.round(v * 10) / 10) }
        }
        ToggleRow {
            label: I18n.t("Tap to click")
            desc: I18n.t("Touchpad: a light tap is a click")
            checked: page.ctl.hv["input.touchpad.tap-to-click"] !== false
            onToggled: function(v) { page.ctl.hset("input.touchpad.tap-to-click", v) }
        }
        SliderRow {
            label: I18n.t("Pointer speed")
            desc: I18n.t("How fast the cursor moves")
            from: -1; to: 1; step: 0.05; decimals: 2
            value: page.ctl.hv["input.sensitivity"] !== undefined ? page.ctl.hv["input.sensitivity"] : 0
            onCommitted: function(v) { page.ctl.hset("input.sensitivity", Math.round(v * 20) / 20) }
        }
    }
}
