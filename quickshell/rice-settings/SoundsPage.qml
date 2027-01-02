import Quickshell
import Quickshell.Io
import QtQuick

// Settings > Sfx & sounds: the interface sounds (clicks, switches, sliders, typing, welcome music)
// and the notification sound.
Item {
    id: page
    property var ctl: Prefs.win
    property var sx: ({})        // rice-sfx state
    property var ns: ({})        // rice-notify state (notification sound)

    function v(k, d) { return sx[k] !== undefined ? sx[k] : d }
    function nv(k, d) { return ns[k] !== undefined ? ns[k] : d }
    function setv(key, value) {
        const n = Object.assign({}, sx)
        n[key] = value
        sx = n
        // this window hears the change at once, the dashboard and hot corner within a few seconds
        if (key === "enabled") Sfx.enabled = value
        else if (key === "volume") Sfx.volume = value
        else if (key === "pack") Sfx.pack = value
        else { const o = Object.assign({}, Sfx.opt); o[key] = value; Sfx.opt = o }
        const arg = typeof value === "boolean" ? (value ? "on" : "off") : String(value)
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-sfx\" set \"$1\" \"$2\"", "_", key, arg])
        page.ctl.status = I18n.t("Applied")
    }
    property var eq: ({ on: false, ok: true, why: "" })
    Process { running: true; command: [Quickshell.env("HOME") + "/.local/bin/rice-equalizer", "state"]
        stdout: StdioCollector { onStreamFinished: { try { page.eq = JSON.parse(text) } catch (e) { } } } }
    property var snd: ({ curve: "gentle", max: 100 })
    Process { running: true; command: ["bash", "-c", "\"$HOME/.local/bin/rice-sound\" state 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { try { page.snd = JSON.parse(text) } catch (e) { } } } }
    function sndSet(k, v) {
        const n = Object.assign({}, snd); n[k] = k === "max" ? Number(v) : v; snd = n
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-sound\" set \"$1\" \"$2\"", "_", k, v])
        page.ctl.status = I18n.t("Applied")
    }
    function setn(key, value) {
        const n = Object.assign({}, ns)
        n[key] = value
        ns = n
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-notify\" set \"$1\" \"$2\"", "_", key, String(value)])
        page.ctl.status = I18n.t("Applied")
    }
    function previewNote(name, vol) {
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-sound\" play \"$1\" \"$2\"", "_", name, String(vol)])
    }

    Process {
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-sfx\" state"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { page.sx = JSON.parse(text) } catch (e) { } } }
    }
    Process {
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-notify\" state"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { page.ns = JSON.parse(text) } catch (e) { } } }
    }

    PageScroll {
        anchors.fill: parent

        // ---------- the switch for all of it ----------
        Rectangle {
            width: parent.width
            height: 112
            radius: M3.sq ? 0 : M3.rk * (M3.rL)
            clip: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: M3.stageTop }
                GradientStop { position: 1; color: M3.stageBottom }
            }
            border.width: 1
            border.color: M3.outlineVariant
            // a little equalizer that dances while sounds are on
            Row {
                x: 24
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5
                Repeater {
                    model: 7
                    Rectangle {
                        width: 6; radius: M3.sq ? 0 : M3.rk * (3)
                        anchors.verticalCenter: parent.verticalCenter
                        color: M3.primary
                        opacity: page.v("enabled", true) ? 0.9 : 0.25
                        property real h: 0.3
                        height: 10 + 40 * h
                        SequentialAnimation on h {
                            running: page.visible && Prefs.moves && page.v("enabled", true); loops: Animation.Infinite
                            NumberAnimation { to: 0.35 + 0.65 * ((index * 37) % 10) / 10; duration: 300 + index * 70; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 0.15; duration: 360 + index * 50; easing.type: Easing.InOutSine }
                        }
                    }
                }
            }
            Column {
                x: 110
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                T { kind: "title"; text: I18n.t("Sounds of your desktop"); font.pixelSize: 18; font.bold: true }
                T { kind: "reading"; text: I18n.t("Clicks, switches and sliders in the shell's own parts. Never in other apps."); color: M3.inkDim; font.pixelSize: 12 }
            }
            Tog {
                anchors.right: parent.right; anchors.rightMargin: 22
                anchors.verticalCenter: parent.verticalCenter
                checked: page.v("enabled", true)
                onToggled: function(x) { page.setv("enabled", x); if (x) Sfx.play("done") }
            }
        }

        // ---------- interface sounds ----------
        // ---------- the volume curve (rice-sound) ----------
        SectionTitle { text: I18n.t("Volume"); sub: I18n.t("How the volume sliders, the keys and the wheel on the bar turn into loudness") }
        SegRow {
            label: I18n.t("Low volumes")
            desc: page.snd.curve === "natural" ? I18n.t("Natural: like other apps; below about 35 % it is very quiet") : I18n.t("Gentle: 20 % is still easy to hear, the steps feel even")
            options: [{ label: I18n.t("Gentle"), value: "gentle" }, { label: I18n.t("Natural"), value: "natural" }]
            current: page.snd.curve || "gentle"
            onChosen: function(v) { page.sndSet("curve", v) }
        }
        // ---------- the pop-up (V9.2.2) ----------
        SectionTitle { text: I18n.t("Pop-up"); sym: "speaker_notes"; sub: I18n.t("What shows when the volume, the microphone or the brightness changes") }
        Row {
            id: osdRow
            width: parent.width; spacing: 10
            Repeater {
                model: [{ k: "pill", n: "Pill", d: "On the island, or at the bottom" }, { k: "columns", n: "Columns", d: "Speakers, microphone, brightness and apps" }, { k: "off", n: "Nothing", d: "Only the bar changes" }]
                delegate: Rectangle {
                    id: ot
                    required property var modelData
                    readonly property bool on: (page.snd.osd || "pill") === modelData.k
                    width: (osdRow.width - 20) / 3; height: 196
                    radius: M3.sq ? 0 : M3.rk * M3.rL; color: on ? M3.secondaryContainer : otm.containsMouse ? M3.cardHi : M3.card
                    border.width: on ? 2 : 0; border.color: M3.primary
                    Behavior on color { ColorAnimation { duration: 160 } }
                    // it plays while you point at it, and once in a while on the one you use
                    property real v: 0.42
                    Behavior on v { NumberAnimation { duration: 620; easing.type: Easing.InOutCubic } }
                    Timer { interval: 900; repeat: true; running: page.visible && Prefs.moves && (otm.containsMouse || ot.on); onTriggered: ot.v = 0.25 + Math.random() * 0.7 }
                    Rectangle {
                        id: scr
                        x: 10; y: 10; width: parent.width - 20; height: 118; radius: M3.sq ? 0 : M3.rk * 14; clip: true
                        gradient: Gradient { GradientStop { position: 0; color: M3.stageTop } GradientStop { position: 1; color: M3.stageBottom } }
                        Rectangle { visible: ot.modelData.k === "pill"; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 38; width: 132; height: 26; radius: M3.sq ? 0 : M3.rk * 13; color: M3.surface
                            Rectangle { x: 4; y: 4; width: 18; height: 18; radius: 9; color: M3.primary; Icon { anchors.centerIn: parent; name: "volume_up"; glyph: "\uf028"; size: 11; color: M3.inkPrimary } }
                            Rectangle { x: 30; y: 11; width: 90; height: 4; radius: 2; color: M3.surfaceHighest; Rectangle { width: parent.width * ot.v; height: 4; radius: 2; color: M3.primary } } }
                        Rectangle { visible: ot.modelData.k === "columns"; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: cr.width + 16; height: 96; radius: M3.sq ? 0 : M3.rk * 14; color: M3.surface
                            Row { id: cr; x: 8; y: 8; spacing: 5
                                Repeater { model: [["volume_up", 0], ["mic", 0.66], ["light_mode", 0.8], ["music_note", 0.5]]
                                    delegate: Rectangle { id: gcol; required property var modelData; required property int index; width: index === 0 ? 24 : 16; height: 80; radius: M3.sq ? 0 : M3.rk * 8; color: M3.surfaceHighest; clip: true
                                        Rectangle { width: parent.width; height: parent.height * (gcol.index === 0 ? ot.v : gcol.modelData[1]); y: parent.height - height; radius: parent.radius; color: gcol.index === 0 ? M3.primary : M3.alpha(M3.primary, 0.5) }
                                        Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 62; name: gcol.modelData[0]; glyph: ""; size: 11; color: M3.inkPrimary } } } } }
                        Icon { visible: ot.modelData.k === "off"; anchors.centerIn: parent; name: "visibility_off"; glyph: "\uf070"; size: 30; color: M3.inkDim }
                    }
                    T { x: 14; y: 138; width: parent.width - 28; elide: Text.ElideRight; text: I18n.t(ot.modelData.n); font.pixelSize: 14; font.weight: Font.DemiBold }
                    T { kind: "reading"; x: 14; y: 158; width: parent.width - 28; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; text: I18n.t(ot.modelData.d); font.pixelSize: 11; color: M3.inkDim }
                    MouseArea { id: otm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.sndSet("osd", ot.modelData.k) }
                }
            }
        }
        SegRow {
            visible: page.snd.osd === "columns"
            label: I18n.t("Side"); desc: I18n.t("Put the pointer on it and it stays: pull a column, click its sign to mute it")
            options: [{ label: I18n.t("Left"), value: "left" }, { label: I18n.t("Right"), value: "right" }]
            current: page.snd.osd_side || "right"
            onChosen: function(v) { page.sndSet("osd_side", v) }
        }
        ToggleRow {
            visible: page.snd.osd === "columns"
            label: I18n.t("Apps that play"); desc: I18n.t("A column of its own for each of them, up to four")
            dflt: true; checked: page.snd.osd_apps !== false
            onToggled: function(v) { const n = Object.assign({}, page.snd); n.osd_apps = v; page.snd = n; Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-sound", "set", "osd_apps", v ? "on" : "off"]) }
        }
        // ---------- the equalizer (rice-equalizer) ----------
        SectionTitle { text: I18n.t("Equalizer"); sym: "instant_mix"; sub: I18n.t("Ten bands you pull like a rope, a curve of its own for every output") }
        ToggleRow {
            label: I18n.t("Equalizer")
            desc: page.eq.ok === false ? I18n.t(page.eq.why || "") : I18n.t("Click the music on the bar, then the sliders, to draw the curve")
            enabled: page.eq.ok !== false; opacity: enabled ? 1 : 0.5
            dflt: false; checked: page.eq.on === true
            onToggled: function(v) { const n = Object.assign({}, page.eq); n.on = v; page.eq = n; Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-equalizer", v ? "on" : "off"]); page.ctl.status = I18n.t("Applied") }
        }
        Row {
            visible: page.eq.ok !== false
            Btn { sym: "instant_mix"; icon: ""; text: I18n.t("Open the equalizer"); onClicked: Quickshell.execDetached(["bash", "-c", "echo \"$(date +%s%N) music 200 3\" > \"$HOME/.cache/rice/barpop-open\""]) }
        }
        SectionTitle { text: I18n.t("Sound pack"); sub: I18n.t("How the clicks and switches sound. Click one to hear it.") }
        Flow {
            id: packs
            width: parent.width
            spacing: 10
            Repeater {
                model: [
                    { k: "pebble", n: "Pebble", b: [0.15, 0.9, 0.2, 0.7, 0.1] },
                    { k: "tap", n: "Tap", b: [0.2, 1, 0.3, 0.9, 0.15] },
                    { k: "soft", n: "Soft", b: [0.35, 0.8, 0.5, 0.3, 0.15] },
                    { k: "pluck", n: "Pluck", b: [0.9, 0.6, 0.45, 0.3, 0.2] },
                    { k: "keys", n: "Keys", b: [0.7, 0.25, 0.75, 0.3, 0.65] },
                    { k: "crystal", n: "Crystal", b: [0.3, 0.6, 0.9, 1, 0.55] },
                    { k: "bubble", n: "Bubble", b: [0.8, 0.35, 0.75, 0.3, 0.2] },
                    { k: "retro", n: "Retro", b: [0.6, 0.6, 1, 1, 0.4] }
                ]
                delegate: SoundTile {
                    width: (packs.width - 30) / 4
                    name: modelData.k
                    label: I18n.t(modelData.n)
                    bars: modelData.b
                    selected: page.v("pack", "tap") === modelData.k
                    onPicked: {
                        if (!selected) page.setv("pack", modelData.k)
                        Sfx.pack = modelData.k
                        Sfx.play("done")
                    }
                }
            }
        }
        SliderRow {
            label: I18n.t("Volume")
            desc: I18n.t("How loud the interface sounds are, on top of your system volume")
            from: 0; to: 100; step: 5; unit: " %"
            dflt: 45; value: page.v("volume", 45)
            onCommitted: function(x) { page.setv("volume", Math.round(x)); Sfx.play("select") }
        }

        SectionTitle { text: I18n.t("When to play"); sub: I18n.t("Turn single sounds on or off.") }
        ToggleRow { label: I18n.t("Clicks"); desc: I18n.t("Buttons, cards, the sidebar and the dashboard"); dflt: true; checked: page.v("click", true); onToggled: function(x) { page.setv("click", x) } }
        ToggleRow { label: I18n.t("Switches"); desc: I18n.t("A soft up when something turns on, down when it turns off"); dflt: true; checked: page.v("switch", true); onToggled: function(x) { page.setv("switch", x) } }
        ToggleRow { label: I18n.t("Sliders"); desc: I18n.t("A tiny tick for every step while you drag"); dflt: true; checked: page.v("slider", true); onToggled: function(x) { page.setv("slider", x) } }
        ToggleRow { label: I18n.t("Typing"); desc: I18n.t("Search fields and text boxes"); dflt: true; checked: page.v("typing", true); onToggled: function(x) { page.setv("typing", x) } }
        ToggleRow { label: I18n.t("Welcome music"); desc: I18n.t("Quiet music during the welcome intro and the Settings tour"); dflt: true; checked: page.v("music", true); onToggled: function(x) { page.setv("music", x) } }

        Row {
            spacing: 10
            topPadding: 6
            Btn { icon: ""; text: I18n.t("Play the music"); onClicked: Sfx.music(true) }
            Btn { icon: ""; text: I18n.t("Stop"); onClicked: Sfx.music(false) }
            Btn { icon: ""; text: I18n.t("Replay the welcome"); onClicked: Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-welcome\" show"]) }
            Btn { icon: ""; text: I18n.t("Start the tour"); onClicked: page.ctl.startTour() }
        }

        // ---------- notification sound (it was in Notifications before) ----------
        SectionTitle { text: I18n.t("Notification sound"); sub: I18n.t("Plays when a notification arrives (Discord, updates, ...). Silent during Do Not Disturb. Click one to hear it.") }
        Flow {
            id: sounds
            width: parent.width
            spacing: 10
            Repeater {
                model: [
                    { k: "glass", n: "Glass", b: [0.45, 1, 0.75, 0.5, 0.3] },
                    { k: "droplet", n: "Droplet", b: [0.3, 0.9, 0.4, 0.7, 0.2] },
                    { k: "chime", n: "Chime", b: [0.4, 0.6, 0.85, 1, 0.6] },
                    { k: "bubble", n: "Bubble", b: [0.9, 0.3, 0.8, 0.25, 0.15] },
                    { k: "marimba", n: "Marimba", b: [1, 0.45, 0.85, 0.4, 0.2] },
                    { k: "aurora", n: "Aurora", b: [0.3, 0.55, 0.8, 0.95, 0.75] },
                    { k: "ping", n: "Ping", b: [1, 0.4, 0.6, 0.25, 0.1] },
                    { k: "harp", n: "Harp", b: [0.4, 0.55, 0.7, 0.85, 1] },
                    { k: "keys", n: "Keys", b: [0.8, 0.5, 0.9, 0.6, 0.35] },
                    { k: "ripple", n: "Ripple", b: [1, 0.3, 0.6, 0.2, 0.35] },
                    { k: "off", n: "Off", b: [0.13, 0.13, 0.13, 0.13, 0.13] }
                ]
                delegate: SoundTile {
                    width: (sounds.width - 30) / 4
                    name: modelData.k
                    label: I18n.t(modelData.n)
                    bars: modelData.b
                    selected: page.nv("sound", "glass") === modelData.k
                    onPicked: {
                        if (modelData.k !== "off") page.previewNote(modelData.k, page.nv("sound_volume", 45))
                        if (!selected) page.setn("sound", modelData.k)
                    }
                }
            }
        }
        SliderRow {
            label: I18n.t("Notification sound volume")
            desc: I18n.t("How loud the notification sound is, on top of your system volume")
            from: 0; to: 100; step: 5; unit: " %"
            dflt: 45; value: page.nv("sound_volume", 45)
            onCommitted: function(x) {
                page.setn("sound_volume", Math.round(x))
                if (page.nv("sound", "glass") !== "off") page.previewNote(page.nv("sound", "glass"), Math.round(x))
            }
        }
        Item { width: 1; height: 10 }
    }
}
