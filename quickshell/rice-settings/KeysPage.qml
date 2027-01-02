import Quickshell
import Quickshell.Io
import QtQuick

// Settings > Gaming > Keys on screen: the keys you hold, over the game, with keys a second. Start from a set and make it
// yours: press a key to add it, click one in the preview to take it off.
Item {
    id: page
    property var ctl: Prefs.win
    property var st: ({ conf: { keys: { on: false, keys: [], stats: [], count: true, trail: true, size: 1, back: 0.62 } }, presets: {}, keys_ok: true })
    readonly property var c: st.conf.keys
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rice-hud"
    Process { id: sp; command: [page.bin, "state"]; running: page.visible; stdout: StdioCollector { onStreamFinished: { try { page.st = JSON.parse(text) } catch (e) { } } } }
    FileView { path: Quickshell.env("HOME") + "/.config/rice/hud.json"; watchChanges: true; printErrors: false; onFileChanged: { reload(); soon.restart() } }
    Timer { id: soon; interval: 250; onTriggered: if (!sp.running) sp.running = true }
    function put(k, v) {
        const n = JSON.parse(JSON.stringify(st)); n.conf.keys[k] = v; if (k === "keys") n.conf.keys.set = "own"; st = n
        Quickshell.execDetached([bin, "set", "keys." + k, JSON.stringify(v)]); ctl.status = I18n.t("Saved")
    }
    property string told: ""             // why "Allow" did not end well: it stays on the row
    Process { id: allow; command: [page.bin, "allow"]; onExited: function(code) { page.told = code === 0 ? "" : code === 3 ? "Added. Log out and back in once, then the keys work" : code === 2 ? "No password window here. In a terminal: rice-hud allow" : "Not added: the password was not given"
        page.ctl.status = I18n.t(code === 0 ? "Done. The keys work now" : page.told); soon.restart() } }

    // ---------- adding ----------
    property bool asking: false
    readonly property var names: ({ 1: "Esc", 14: "Back", 15: "Tab", 28: "Enter", 29: "Ctrl", 42: "Shift", 54: "Shift", 56: "Alt", 57: "Space", 58: "Caps", 97: "Ctrl", 100: "Alt", 103: "↑", 105: "←", 106: "→", 108: "↓", 125: "Super" })
    function add(code, label) {
        const l = c.keys || []
        if (l.some(function(k) { return k.c === code })) { ctl.status = I18n.t("That key is there already"); return }
        // a new one goes to the end of the last line, or starts a new one when that is full
        let row = 0, end = 0, wide = 0
        for (const k of l) { row = Math.max(row, k.y); wide = Math.max(wide, k.x + k.w) }
        for (const k of l) if (k.y === row) end = Math.max(end, k.x + k.w)
        const w = code === 57 ? 2 : label.length > 4 ? 1.5 : 1
        if (end + w > Math.max(7, wide)) { row++; end = 0 }
        put("keys", l.concat([{ c: code, l: label, x: end, y: row, w: w }]))
    }
    Item {
        id: ear
        focus: page.asking
        onActiveFocusChanged: if (!activeFocus) page.asking = false
        Keys.onPressed: function(e) {
            e.accepted = true
            if (e.isAutoRepeat || !page.asking) return
            const code = e.nativeScanCode - 8
            page.asking = false
            if (code <= 0) return
            let l = page.names[code] || (e.key >= 0x20 && e.key < 0x7f ? String.fromCharCode(e.key) : e.text.trim() !== "" ? e.text.toUpperCase() : e.key >= Qt.Key_F1 && e.key <= Qt.Key_F24 ? "F" + (e.key - Qt.Key_F1 + 1) : "#" + code)
            page.add(code, l)
        }
        // the preview answers here too, without reading anything: Settings has the keyboard while you try it
        Keys.onReleased: function(e) { e.accepted = true }
    }
    property int beat: 0
    Timer {
        // it plays a little by itself, so you see what it does
        running: page.visible && Prefs.plays && (page.c.keys || []).length > 0; interval: 170; repeat: true
        onTriggered: {
            const l = page.c.keys, k = l[(page.beat * 7 + Math.floor(page.beat / 3)) % l.length]; page.beat++
            if (page.beat % 14 > 9) return
            pv.feed(k.c, true); const t = up.createObject(page, { code: k.c, interval: 70 + (page.beat * 53) % 260 }); t.start()
        }
    }
    Component { id: up; Timer { property int code: 0; onTriggered: { pv.feed(code, false); destroy() } } }

    PageScroll {
        anchors.fill: parent
        ToggleRow { sym: "keyboard"; lit: checked; label: I18n.t("Keys on screen"); desc: I18n.t("Over any game, clicks go through. SUPER + SHIFT + G shows and hides it")
            checked: page.c.on === true
            onToggled: function(v) { const n = JSON.parse(JSON.stringify(page.st)); n.conf.keys.on = v; page.st = n; Quickshell.execDetached([page.bin, "toggle", "keys", v ? "on" : "off"]) } }
        SettingRow { visible: !page.st.keys_ok; sym: "lock"; label: I18n.t("It may not see your keys yet"); desc: allow.running ? I18n.t("Waiting for your password…") : I18n.t(page.told !== "" ? page.told : "It needs the input group. Then every program you run can read the keyboard and the mouse"); reserved: 150
            Btn { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("Allow"); sym: "lock_open"; primary: true; enabled: !allow.running; opacity: enabled ? 1 : 0.5; onClicked: allow.running = true } }

        Rectangle {
            width: parent.width; height: pv.height * pv.scale + 56; radius: M3.sq ? 0 : M3.rk * M3.rXL; clip: true
            Behavior on height { NumberAnimation { duration: M3.d(280); easing.type: Easing.OutCubic } }
            gradient: Gradient { GradientStop { position: 0; color: M3.mix(M3.primaryContainer, M3.primary, 0.35) } GradientStop { position: 1; color: M3.surfaceLow } }
            Blob { width: 260; height: 260; x: parent.width - 200; y: -70; kind: "flower"; color: M3.alpha(M3.inkPrimaryC, 0.07) }
            HudKeys { id: pv; anchors.centerIn: parent; keys: page.c.keys || []; count: page.c.count !== false; stats: page.c.stats || []; trail: page.c.trail !== false; size: page.c.size || 1; back: page.c.back
                accent: M3.primary; inkOn: M3.inkPrimary; font: Fonts.main; numFont: Fonts.numbers; sharp: M3.sq; rk: M3.rk; pickable: true
                scale: Math.min(1, (parent.width - 60) / Math.max(1, width))
                onClicked: function(code) { page.put("keys", page.c.keys.filter(function(k) { return k.c !== code })) } }
            T { anchors.right: parent.right; anchors.rightMargin: 18; y: 14; text: I18n.t("Click a key to take it off"); font.pixelSize: 11; color: M3.alpha(M3.inkPrimaryC, 0.8) }
        }

        SectionTitle { text: I18n.t("The keys") }
        SegRow { label: I18n.t("Start from"); desc: page.c.set === "own" ? I18n.t("Now: your own") : ""; current: page.c.set || ""
            options: [{ label: "osu!", value: "osu" }, { label: "4K", value: "4k" }, { label: "7K", value: "7k" }, { label: "WASD", value: "wasd" }]
            onChosen: function(x) { const n = JSON.parse(JSON.stringify(page.st)); n.conf.keys.set = x; n.conf.keys.keys = page.st.presets[x] || []; page.st = n; pv.clear(); Quickshell.execDetached([page.bin, "preset", x]) } }
        SettingRow { sym: "add"; label: I18n.t("Add a key"); desc: page.asking ? I18n.t("Press it now") : I18n.t("Click, then press the key"); reserved: 170; lit: page.asking
            Btn { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: page.asking ? I18n.t("Press a key…") : I18n.t("Add"); sym: page.asking ? "keyboard" : "add"; primary: page.asking
                onClicked: { page.asking = true; ear.forceActiveFocus() } } }
        SettingRow { sym: "mouse"; label: I18n.t("Add a mouse button"); reserved: 420
            Row { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Repeater { model: [["LMB", 272, "Left"], ["RMB", 273, "Right"], ["MMB", 274, "Middle"], ["M4", 275, "Side 1"], ["M5", 276, "Side 2"]]
                    Btn { required property var modelData; text: I18n.t(modelData[2]); onClicked: page.add(modelData[1], modelData[0]) } } } }

        SectionTitle { text: I18n.t("What it counts") }
        Rectangle {
            width: parent.width; height: 68; radius: M3.sq ? 0 : M3.rk * M3.rL; color: M3.card
            Row { x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Repeater { model: [["kps", "Keys a second"], ["avg", "Average"], ["max", "Most"], ["total", "All of them"], ["bpm", "BPM"]]
                    Rectangle { id: sc; required property var modelData
                        readonly property bool on: (page.c.stats || []).indexOf(modelData[0]) >= 0
                        width: sct.implicitWidth + 30; height: 38; radius: M3.sq ? 0 : M3.rk * (on ? 13 : 19); color: on ? M3.primary : "transparent"; border.width: on ? 0 : 1; border.color: M3.outlineVariant
                        Behavior on radius { NumberAnimation { duration: M3.d(240) } }
                        Behavior on color { ColorAnimation { duration: M3.d(200) } }
                        T { id: sct; anchors.centerIn: parent; text: I18n.t(sc.modelData[1]); font.pixelSize: 13; color: sc.on ? M3.inkPrimary : M3.ink }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: {
                            const all = ["kps", "avg", "max", "total", "bpm"], l = page.c.stats || [], k = sc.modelData[0]
                            page.put("stats", all.filter(function(x) { return x === k ? !sc.on : l.indexOf(x) >= 0 })) } } } } }
        }
        ToggleRow { label: I18n.t("Count each key"); desc: I18n.t("How often you pressed it, on the key"); checked: page.c.count !== false; onToggled: function(v) { page.put("count", v) } }
        ToggleRow { label: I18n.t("Trails"); desc: I18n.t("Bars that fly up, as long as you held the key"); checked: page.c.trail !== false; onToggled: function(v) { page.put("trail", v) } }

        SectionTitle { text: I18n.t("Place and look") }
        SettingRow { sym: "open_with"; label: I18n.t("Where it is"); desc: I18n.t("Drag it on the screen itself"); reserved: 270
            Row { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Btn { text: I18n.t("To its corner"); sym: "undo"; variant: "text"; onClicked: Quickshell.execDetached([page.bin, "reset", "keys"]) }
                Btn { text: I18n.t("Move it"); sym: "open_with"; primary: true; onClicked: { if (!page.c.on) Quickshell.execDetached([page.bin, "toggle", "keys", "on"]); mv.restart() } } } }
        Timer { id: mv; interval: 350; onTriggered: Quickshell.execDetached([page.bin, "move"]) }
        SliderRow { label: I18n.t("Size"); from: 0.6; to: 2; step: 0.05; decimals: 2; unit: "×"; value: page.c.size || 1; dflt: 1; onCommitted: function(x) { page.put("size", Number(x.toFixed(2))) } }
        SliderRow { label: I18n.t("Behind the keys"); from: 0; to: 1; step: 0.02; decimals: 2; value: page.c.back !== undefined ? page.c.back : 0.62; dflt: 0.62; onCommitted: function(x) { page.put("back", Number(x.toFixed(2))) } }
        T { width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 11; color: M3.inkDim; topPadding: 4
            text: I18n.t("Only the keys you put here are looked at. Every other key is dropped at once: nothing is saved or sent.") }
    }
}
