import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick

// V8.20: the battery card of the bar: a big battery whose charge moves like water, how long it lasts and how it is doing; the
// power mode, the brightness and keep awake; the batteries of your mouse, headset ... (rice-battery).
Item {
    id: ba
    property var bp: null
    readonly property var ph: [now.implicitHeight, mode.implicitHeight, dev.implicitHeight]
    implicitHeight: ph[bp ? bp.tab : 0] || 260

    readonly property var bat: UPower.displayDevice
    readonly property bool has: bat && bat.isPresent && bat.isLaptopBattery
    readonly property int pct: bat ? Math.round(bat.percentage * 100) : 0
    readonly property bool full: has && (bat.state === UPowerDeviceState.FullyCharged || (pct >= 100 && !UPower.onBattery))
    readonly property bool charging: has && (bat.state === UPowerDeviceState.Charging || full)
    readonly property bool plugged: has && !UPower.onBattery
    // what was read the last time is there at once (the card grew by a row a second after it opened)
    property var info: (bp && bp.memo.batt) || ({ devices: [] })
    property var pp: (bp && bp.memo.pp) || ({ installed: false, running: false, profiles: [], active: "", why: "" })
    property bool awake: false
    property bool ppWait: false
    readonly property color tone: !charging && pct <= 15 ? Look.bad : bp.acc        // (V9.1.3: your wallpaper's color while it charges too)
    function span(sec) {
        const m = Math.round(sec / 60)
        if (m <= 0 || m > 2880) return ""
        return m >= 60 ? Math.floor(m / 60) + " " + Tr.t("h") + (m % 60 ? " " + (m % 60) + " " + Tr.t("min") : "") : m + " " + Tr.t("min")
    }
    readonly property string timeLeft: {
        if (!has || full) return ""
        const x = span(charging ? bat.timeToFull : bat.timeToEmpty)
        return x !== "" ? x : ((info.main && info.main.left) || "")
    }
    readonly property string headline: !has ? Tr.t("No battery in this computer")
        : (full ? Tr.t("Fully charged") : (charging ? (timeLeft !== "" ? Tr.t("Full in %1").replace("%1", timeLeft) : Tr.t("Charging"))
        : (plugged ? Tr.t("Plugged in, not charging") : (timeLeft !== "" ? Tr.t("%1 left").replace("%1", timeLeft) : Tr.t("On battery")))))
    readonly property real watts: has && Math.abs(bat.changeRate) > 0.05 ? Math.abs(bat.changeRate) : ((info.main && info.main.watts) || 0)
    readonly property var facts: {
        const l = [], m = info.main || {}
        if (watts > 0) l.push(["bolt", charging ? Tr.t("Charging with") : Tr.t("Using"), watts.toFixed(1) + " W"])
        const h = has && bat.healthSupported && bat.healthPercentage > 0 ? bat.healthPercentage : (m.health || 0)
        if (h > 0) l.push(["ecg_heart", Tr.t("Health"), Math.round(h) + "%"])
        if (m.cycles > 0) l.push(["autorenew", Tr.t("Charge cycles"), String(m.cycles)])
        return l
    }
    Process {
        id: infoProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-battery\" 2>/dev/null; echo; \"$HOME/.local/bin/rice-services\" pp state 2>/dev/null; echo; \"$HOME/.local/bin/rice-services\" is awake 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: {
            const l = text.split("\n").filter(function(x) { return x.trim() !== "" })
            try { ba.info = JSON.parse(l[0]); ba.bp.memo.batt = ba.info } catch (e) { }
            try { ba.pp = JSON.parse(l[1]); ba.bp.memo.pp = ba.pp } catch (e) { }
            ba.awake = (l[2] || "").trim() === "true"
        } }
    }
    function refresh() { if (!infoProc.running) infoProc.running = true; Bright.read() }
    Component.onCompleted: refresh()
    Timer { interval: 6000; repeat: true; running: ba.bp.open; onTriggered: ba.refresh() }
    Timer { id: again; interval: 900; onTriggered: ba.refresh() }
    function bin(a) { Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/" + a[0] + "\" \"${@}\"", "_"].concat(a.slice(1))) }
    readonly property var modes: [["power-saver", "eco", Tr.t("Power saver"), Tr.t("Lasts longest")], ["balanced", "balance", Tr.t("Balanced"), Tr.t("For every day")], ["performance", "speed", Tr.t("Performance"), Tr.t("As fast as it goes")]]
    readonly property var modesHere: modes.filter(function(m) { return (ba.pp.profiles || []).indexOf(m[0]) >= 0 })
    function setMode(k) { const n = Object.assign({}, pp); n.active = k; pp = n; bin(["rice-services", "profile", k]); again.restart() }
    Process {
        id: ppStart
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-services\" pp start"]
        stdout: StdioCollector { onStreamFinished: { ba.ppWait = false; ba.refresh() } }
    }

    CardPage {
        id: now
        bp: ba.bp; nth: 0
        implicitHeight: 126 + (ba.facts.length > 0 ? 82 : 0); height: implicitHeight
        Item {
            id: big
            width: parent.width; height: 126
            Rectangle { id: shell; width: parent.width - 12; height: parent.height; radius: Look.sq ? 0 : Look.rk * 34; color: ba.bp.chip }
            Rectangle { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 7; height: 40; topRightRadius: Look.sq ? 0 : Look.rk * 7; bottomRightRadius: topRightRadius; color: ba.pct >= 99 ? ba.tone : ba.bp.chip }
            // the charge: it fills up when the card opens and its edge moves like water, faster while it charges
            readonly property real fillW: ba.has ? Math.max(28, shell.width * ba.pct / 100 * Math.min(1, ba.bp.t * 1.05)) : 0
            property real phase: 0
            Timer { interval: 40; repeat: true; running: ba.bp.open && now.on && ba.has && ba.pct < 99 && !Look.sq && !Look.editHost; onTriggered: big.phase += ba.charging ? 0.22 : 0.08 }
            component Wave: Item {
                id: wv
                property real amp: 5
                property real shift: 0
                property color tint: ba.tone
                anchors.fill: shell
                // the still part of the charge, up to where its edge moves; from there on it is drawn, inside the battery's own round
                // corners. (Before, the wave was a strip laid over it: near full it stood out past the round end, with two sharp tips)
                readonly property real r: shell.radius
                readonly property real rest: { const x = Math.min(big.fillW - 14, shell.width - r); return x < r ? 0 : Math.floor(x) }
                Rectangle { width: wv.rest; height: parent.height; color: wv.tint; topLeftRadius: wv.r; bottomLeftRadius: wv.r }
                Canvas {
                    id: wc
                    x: wv.rest; width: Math.max(1, Math.min(shell.width - x, Math.max(big.fillW - x + 14, wv.r + 14))); height: parent.height
                    property real ph: big.phase + wv.shift; property color tint: wv.tint; property real edge: ba.pct >= 99 && ba.bp.t > 0.95 ? 9999 : big.fillW - x
                    onPhChanged: requestPaint(); onTintChanged: requestPaint(); onEdgeChanged: requestPaint(); onWidthChanged: requestPaint(); onXChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"), h = height, a = Look.sq || edge > 9000 ? 0 : wv.amp
                        c.reset(); c.beginPath(); c.roundedRect(-x, 0, shell.width, h, wv.r, wv.r); c.clip()
                        c.fillStyle = tint; c.beginPath(); c.moveTo(-1, 0)
                        for (let y = 0; y <= h; y += 3) c.lineTo(edge + a * Math.sin(y / 17 + ph), y)
                        c.lineTo(edge, h); c.lineTo(-1, h); c.closePath(); c.fill()
                    }
                }
            }
            Wave { visible: ba.has; shift: 2.4; amp: 8; opacity: 0.4 }
            Wave { visible: ba.has }
            component Big: Item {
                property color col: ba.bp.fg
                width: shell.width; height: shell.height
                Row { x: 24; y: 20; spacing: 6
                    Text { text: ba.has ? ba.pct : "–"; color: col; font.family: Fonts.numbers; font.pixelSize: 50; font.weight: Font.Bold }
                    Text { anchors.baseline: parent.children[0].baseline; text: ba.has ? "%" : ""; color: col; font.family: Fonts.numbers; font.pixelSize: 24; font.weight: Font.Bold }
                    MIcon { visible: ba.charging; anchors.verticalCenter: parent.verticalCenter; name: "bolt"; glyph: ""; filled: true; size: 30; color: col } }
                Text { x: 26; y: 86; width: parent.width - 46; elide: Text.ElideRight; text: ba.headline; color: col; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
            }
            Item { x: big.fillW; width: Math.max(0, shell.width - big.fillW); height: parent.height; clip: true; Big { x: -big.fillW } }
            Item { width: big.fillW; height: parent.height; clip: true; Big { col: "#15191B" } }
        }
        Row {
            y: 136; width: parent.width; spacing: 8; visible: ba.facts.length > 0
            Repeater {
                model: ba.facts
                delegate: Rectangle {
                    required property var modelData
                    width: (now.width - (ba.facts.length - 1) * 8) / ba.facts.length; height: 72; radius: Look.sq ? 0 : Look.rk * 24; color: ba.bp.chip
                    MIcon { x: 14; y: 13; size: 17; name: parent.modelData[0]; glyph: ""; color: ba.bp.acc }
                    Text { x: 37; y: 11; text: parent.modelData[2]; color: ba.bp.fg; font.family: Fonts.numbers; font.pixelSize: 17; font.weight: Font.Bold }
                    Text { x: 15; y: 43; width: parent.width - 24; elide: Text.ElideRight; text: parent.modelData[1]; color: ba.bp.dim; font.family: Fonts.main; font.pixelSize: 11 }
                }
            }
        }
    }
    CardPage {
        id: mode
        bp: ba.bp; nth: 1
        implicitHeight: mc.implicitHeight; height: implicitHeight
        Column {
            id: mc
            width: parent.width; spacing: 8
            Row {
                id: mr
                visible: ba.modesHere.length > 0; width: parent.width; spacing: 6
                Repeater {
                    model: ba.modesHere
                    delegate: Rectangle {
                        id: mo
                        required property var modelData
                        readonly property bool on: ba.pp.active === modelData[0]
                        readonly property int n: ba.modesHere.length
                        // the chosen one takes more room and says what it does
                        width: { const all = mr.width - (n - 1) * 6, big = n > 1 ? Math.round(all * (n === 3 ? 0.46 : 0.6)) : all; return on ? big : (all - (ba.modesHere.some(function(m) { return m[0] === ba.pp.active }) ? big : 0)) / (ba.modesHere.some(function(m) { return m[0] === ba.pp.active }) ? n - 1 : n) }
                        height: 104; radius: Look.sq ? 0 : Look.rk * (on ? 34 : (mm.pressed ? 14 : 22)); clip: true
                        color: on ? ba.bp.acc : (mm.containsMouse ? ba.bp.cont : ba.bp.chip)
                        Behavior on width { NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
                        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 200 } }
                        Column { anchors.centerIn: parent; width: parent.width - 14; spacing: 5
                            MIcon { anchors.horizontalCenter: parent.horizontalCenter; size: mo.on ? 30 : 24; name: mo.modelData[1]; glyph: ""; color: mo.on ? ba.bp.ink : ba.bp.fg; Behavior on size { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } }
                            Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: mo.modelData[2]; font.family: Fonts.main; font.pixelSize: mo.on ? 14 : 11; font.weight: Font.DemiBold; color: mo.on ? ba.bp.ink : ba.bp.fg }
                            Text { visible: mo.on; width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: mo.modelData[3]; font.family: Fonts.main; font.pixelSize: 11; color: ba.bp.ink; opacity: 0.75 } }
                        MouseArea { id: mm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (!mo.on) { Sfx.play("toggle"); ba.setMode(mo.modelData[0]) } }
                    }
                }
            }
            // no power modes: why, and the way to get them
            Rectangle {
                visible: ba.modesHere.length === 0
                width: parent.width; height: 64; radius: Look.sq ? 0 : Look.rk * 26; color: ba.bp.chip
                readonly property bool can: ba.pp.installed === true && ["tlp", "auto-cpufreq", "tuned"].indexOf(ba.pp.why) < 0
                Text { x: 18; anchors.verticalCenter: parent.verticalCenter; width: parent.width - (parent.can ? 140 : 36); wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; color: ba.bp.dim; font.family: Fonts.main; font.pixelSize: 12
                    text: parent.can ? Tr.t("Power modes are installed, but turned off") : (ba.pp.installed ? Tr.t("%1 looks after the power on this computer").replace("%1", ba.pp.why) : Tr.t("Install power-profiles-daemon to switch the mode here")) }
                Rectangle {
                    visible: parent.can; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; width: 104; height: 38; radius: Look.sq ? 0 : Look.rk * 19; color: ba.bp.acc
                    Text { anchors.centerIn: parent; text: ba.ppWait ? Tr.t("Turning on…") : Tr.t("Turn on"); color: ba.bp.ink; font.family: Fonts.main; font.weight: Font.DemiBold; font.pixelSize: 12 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (!ppStart.running) { ba.ppWait = true; ppStart.running = true } }
                }
            }
            CardVol { id: brv; visible: Bright.pct >= 0; bp: ba.bp; icon: v < 0.34 ? "brightness_5" : (v < 0.67 ? "brightness_6" : "brightness_7"); name: Tr.t("Brightness"); v: Math.max(0, Bright.pct) / 100
                onMoved: function(x) { Bright.put(x * 100) } onNudged: function(d) { Bright.put(Bright.pct + d * 125) } }
            CardToggle { bp: ba.bp; icon: "coffee"; name: Tr.t("Keep awake"); sub: Tr.t("The screen stays on and nothing sleeps"); on: ba.awake
                onFlipped: { ba.awake = !ba.awake; ba.bin(["rice-services", "set", "awake", ba.awake ? "on" : "off"]); again.restart() } }
        }
    }
    CardPage {
        id: dev
        bp: ba.bp; nth: 2
        readonly property var list: ba.info.devices || []
        implicitHeight: (list.length ? dl.implicitHeight : 170); height: implicitHeight
        CardList { id: dl; width: parent.width; bp: ba.bp; maxH: 330; visible: dev.list.length > 0
            Repeater {
                model: dev.list
                delegate: Rectangle {
                    required property var modelData
                    width: parent.width; height: 64; radius: Look.sq ? 0 : Look.rk * 28; color: ba.bp.chip
                    Item { x: 9; y: 9; width: 46; height: 46
                        WavyArc { anchors.fill: parent; value: modelData.pct / 100; moving: ba.bp.open && dev.on; thick: 3; waves: 10; color: modelData.pct <= 15 ? Look.bad : ba.bp.acc; track: Look.veil(0.12) }
                        MIcon { anchors.centerIn: parent; size: 19; color: ba.bp.fg; glyph: ""
                            name: ({ mouse: "mouse", keyboard: "keyboard", headset: "headphones", headphones: "headphones", "gaming-input": "sports_esports", phone: "smartphone" })[modelData.kind] || "devices" } }
                    Text { x: 66; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 140; elide: Text.ElideRight; text: modelData.name; color: ba.bp.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Text { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; text: modelData.pct + "%"; color: modelData.pct <= 15 ? Look.bad : ba.bp.fg; font.family: Fonts.numbers; font.pixelSize: 15; font.weight: Font.Bold }
                }
            } }
        CardEmpty { visible: dev.list.length === 0; bp: ba.bp; icon: "mouse"; text: Tr.t("No wireless mouse, keyboard or headset that tells its battery") }
    }
}
