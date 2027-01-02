import Quickshell
import Quickshell.Io
import QtQuick

// Settings > Gaming > Performance overlay: build it yourself. What is on it lies in the upper field, in your order (drag);
// a click sends a part down and it flies to the others. The preview shows this computer's real numbers.
Item {
    id: page
    property var ctl: Prefs.win
    property var st: ({ conf: { perf: { on: false, items: [], row: false, size: 1, back: 0.62 }, when: "always" }, have: {}, mangohud: true })
    readonly property var c: st.conf.perf
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rice-hud"
    Process { id: sp; command: [page.bin, "state"]; running: page.visible; stdout: StdioCollector { onStreamFinished: { try { page.st = JSON.parse(text) } catch (e) { } } } }
    FileView { path: Quickshell.env("HOME") + "/.config/rice/hud.json"; watchChanges: true; printErrors: false; onFileChanged: { reload(); soon.restart() } }
    Timer { id: soon; interval: 250; onTriggered: if (!sp.running) sp.running = true }
    function put(k, v) {
        const n = JSON.parse(JSON.stringify(st)); if (k === "when") n.conf.when = v; else n.conf.perf[k] = v; st = n
        Quickshell.execDetached([bin, "set", k === "when" ? "when" : "perf." + k, JSON.stringify(v)])
        ctl.status = I18n.t("Saved")
    }
    property var d: ({})
    property var frames: []
    property real demo: 0
    Process {
        command: [page.bin, "perf", (page.c.items || []).join(",")]
        running: page.visible && (page.c.items || []).length > 0
        stdout: SplitParser { onRead: function(l) { try {
            const j = JSON.parse(l)
            // no game runs: the frames are an example, so you see how it will look
            if (!j.fps) { const f = []; for (let i = 0; i < 5; i++) { page.demo += 1; f.push(6.9 + Math.sin(page.demo * 0.7) * 0.35 + (page.demo % 23 === 0 ? 5 : 0)) } j.fps = 144; j.ft = 6.9; page.frames = page.frames.concat(f).slice(-60) }
            else if (j.g) page.frames = page.frames.concat(j.g).slice(-60)
            page.d = j } catch (e) { } } }
    }
    readonly property var parts: [
        { k: "fps", n: "Frame rate", s: "speed" }, { k: "ft", n: "Frame time", s: "timer" }, { k: "graph", n: "Frame time graph", s: "show_chart" },
        { k: "cpu", n: "CPU use", s: "memory" }, { k: "ctemp", n: "CPU temperature", s: "device_thermostat" }, { k: "cclock", n: "CPU clock", s: "avg_pace" }, { k: "cpower", n: "CPU power", s: "bolt" },
        { k: "gpu", n: "GPU use", s: "developer_board" }, { k: "gtemp", n: "GPU temperature", s: "device_thermostat" }, { k: "gclock", n: "GPU clock", s: "avg_pace" }, { k: "gpower", n: "GPU power", s: "bolt" }, { k: "gfan", n: "GPU fan", s: "mode_fan" },
        { k: "vram", n: "Video memory", s: "sd_card" }, { k: "ram", n: "Memory", s: "memory_alt" }, { k: "swap", n: "Swap memory", s: "swap_vert" }, { k: "net", n: "Network speed", s: "wifi" }, { k: "disk", n: "Disk speed", s: "hard_drive" },
        { k: "bat", n: "Battery", s: "battery_full" }, { k: "time", n: "Clock", s: "schedule" }]

    PageScroll {
        anchors.fill: parent
        ToggleRow { sym: "speed"; lit: checked; label: I18n.t("Performance overlay"); desc: I18n.t("Over everything, clicks go through it. SUPER + SHIFT + G shows and hides it")
            checked: page.c.on === true
            onToggled: function(v) { const n = JSON.parse(JSON.stringify(page.st)); n.conf.perf.on = v; page.st = n; Quickshell.execDetached([page.bin, "toggle", "perf", v ? "on" : "off"]) } }

        // ---------- how it looks ----------
        Rectangle {
            width: parent.width; height: Math.max(190, pv.height + 60); radius: M3.sq ? 0 : M3.rk * M3.rXL; clip: true
            Behavior on height { NumberAnimation { duration: M3.d(280); easing.type: Easing.OutCubic } }
            gradient: Gradient { GradientStop { position: 0; color: M3.mix(M3.primaryContainer, M3.primary, 0.35) } GradientStop { position: 1; color: M3.surfaceLow } }
            Blob { width: 260; height: 260; x: parent.width - 200; y: -70; kind: "flower"; color: M3.alpha(M3.inkPrimaryC, 0.07) }
            Blob { width: 170; height: 170; x: -40; y: parent.height - 90; kind: "flower"; color: M3.alpha(M3.primary, 0.12) }
            HudPerf { id: pv; anchors.centerIn: parent; d: page.d; frames: page.frames; items: page.c.items || []; inRow: page.c.row === true; size: page.c.size || 1; back: page.c.back
                accent: M3.primary; font: Fonts.main; numFont: Fonts.numbers; sharp: M3.sq; rk: M3.rk; now: Qt.formatTime(new Date(), "HH:mm")
                scale: Math.min(1, (parent.width - 40) / Math.max(1, width)) }
        }

        // ---------- build it ----------
        Item {
            id: field
            width: parent.width
            readonly property var on: page.c.items || []
            readonly property var off: page.parts.map(function(p) { return p.k }).filter(function(k) { return field.on.indexOf(k) < 0 })
            property var order: on                    // while you drag
            onOnChanged: { order = on; Qt.callLater(place) }
            onWidthChanged: Qt.callLater(place)
            property var pos: ({})
            property real line: 0
            property real tall: 220
            property string held: ""
            height: tall
            Behavior on height { NumberAnimation { duration: M3.d(300); easing.type: Easing.OutCubic } }
            function place() {
                const p = {}, w = {}
                for (let i = 0; i < chips.count; i++) { const c = chips.itemAt(i); if (c) w[c.modelData.k] = c.implicitWidth }
                const run = function(l, y) {
                    let x = 16
                    for (const k of l) { const cw = w[k] || 100; if (x + cw > field.width - 16 && x > 16) { x = 16; y += 46 } p[k] = Qt.point(x, y); x += cw + 8 }
                    return y + 40
                }
                let y = run(order, 44); y = l0 = Math.max(y, 84) + 16; y = run(off, y + 38); pos = p; line = l0; tall = y + 16
            }
            property real l0: 0
            Rectangle { width: parent.width; height: field.line; topLeftRadius: M3.sq ? 0 : M3.rk * M3.rL; topRightRadius: topLeftRadius; bottomLeftRadius: M3.sq ? 0 : M3.rk * M3.rRowIn; bottomRightRadius: bottomLeftRadius; color: M3.surfaceHigh
                Behavior on height { NumberAnimation { duration: M3.d(300); easing.type: Easing.OutCubic } } }
            Rectangle { y: field.line + 3; width: parent.width; height: parent.height - y; topLeftRadius: M3.sq ? 0 : M3.rk * M3.rRowIn; topRightRadius: topLeftRadius; bottomLeftRadius: M3.sq ? 0 : M3.rk * M3.rL; bottomRightRadius: bottomLeftRadius; color: M3.surfaceLow
                Behavior on y { NumberAnimation { duration: M3.d(300); easing.type: Easing.OutCubic } } }
            T { x: 18; y: 14; text: I18n.t("On it. Drag to change the order, click to take off"); font.pixelSize: 12; color: M3.inkDim }
            T { x: 18; y: field.line + 14; text: I18n.t("Not on it. Click to add"); font.pixelSize: 12; color: M3.inkDim
                Behavior on y { NumberAnimation { duration: M3.d(300); easing.type: Easing.OutCubic } } }
            Repeater {
                id: chips
                model: page.parts
                onItemAdded: Qt.callLater(field.place)
                delegate: Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool on: field.order.indexOf(modelData.k) >= 0
                    readonly property bool none: page.st.have[modelData.k] === false      // this computer does not tell it
                    readonly property bool mine: field.held === modelData.k
                    property real hx: 0
                    property real hy: 0
                    readonly property point to: field.pos[modelData.k] || Qt.point(16, 44)
                    implicitWidth: cr.implicitWidth + 28; width: implicitWidth; height: 38
                    x: mine ? hx : to.x; y: mine ? hy : to.y; z: mine ? 5 : 1
                    Behavior on x { enabled: !chip.mine; NumberAnimation { duration: M3.d(360); easing.type: Easing.OutCubic } }
                    Behavior on y { enabled: !chip.mine; NumberAnimation { duration: M3.d(360); easing.type: Easing.OutCubic } }
                    radius: M3.sq ? 0 : M3.rk * (on ? 13 * M3.shapeK : 19 * M3.shapeK)
                    Behavior on radius { NumberAnimation { duration: M3.d(260) } }
                    color: on ? M3.primary : (cm.containsMouse ? M3.surfaceHighest : "transparent")
                    Behavior on color { ColorAnimation { duration: M3.d(220) } }
                    border.width: on ? 0 : 1; border.color: M3.outlineVariant
                    scale: mine ? 1.06 : (cm.pressed ? 0.97 : 1)
                    Behavior on scale { NumberAnimation { duration: M3.d(160); easing.type: Easing.OutCubic } }
                    opacity: none ? 0.45 : 1
                    onImplicitWidthChanged: Qt.callLater(field.place)
                    Row { id: cr; anchors.centerIn: parent; spacing: 7
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: chip.modelData.s; glyph: ""; size: 16; color: chip.on ? M3.inkPrimary : M3.inkDim }
                        T { anchors.verticalCenter: parent.verticalCenter; text: I18n.t(chip.modelData.n); font.pixelSize: 13; font.weight: chip.on ? Font.DemiBold : Font.Normal; color: chip.on ? M3.inkPrimary : M3.ink } }
                    MouseArea {
                        id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; preventStealing: true
                        property real gx: 0
                        property real gy: 0
                        property bool moved: false
                        onPressed: function(m) { gx = m.x; gy = m.y; moved = false }
                        onPositionChanged: function(m) {
                            if (!pressed || !chip.on) return
                            if (!moved && Math.abs(m.x - gx) + Math.abs(m.y - gy) < 8) return
                            if (!moved) { chip.hx = chip.x; chip.hy = chip.y; field.held = chip.modelData.k; moved = true }
                            const p = mapToItem(field, m.x, m.y); chip.hx = p.x - gx; chip.hy = p.y - gy
                            // the place it is over
                            let best = -1, bd = 1e9
                            for (let i = 0; i < field.order.length; i++) { const k = field.order[i], q = field.pos[k]; if (!q) continue
                                let w = 90; for (let n = 0; n < chips.count; n++) if (chips.itemAt(n).modelData.k === k) w = chips.itemAt(n).width
                                const dd = Math.abs(q.x + w / 2 - p.x) + Math.abs(q.y + 19 - p.y) * 3; if (dd < bd) { bd = dd; best = i } }
                            const at = field.order.indexOf(chip.modelData.k)
                            if (best >= 0 && best !== at) { const o = field.order.slice(); o.splice(at, 1); o.splice(best, 0, chip.modelData.k); field.order = o; field.place() }
                        }
                        onReleased: {
                            const k = chip.modelData.k
                            if (moved) { field.held = ""; if (field.order.join() !== field.on.join()) page.put("items", field.order.slice()) }
                            else if (chip.on) page.put("items", field.on.filter(function(x) { return x !== k }))
                            else page.put("items", field.on.concat([k]))
                        }
                    }
                }
            }
        }
        T { visible: page.parts.some(function(p) { return page.st.have[p.k] === false }); width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 11; color: M3.inkDim; text: I18n.t("The pale ones: this computer does not tell them.") }

        SectionTitle { text: I18n.t("Place and look") }
        SettingRow { sym: "open_with"; label: I18n.t("Where it is"); desc: I18n.t("Drag it on the screen itself"); reserved: 270
            Row { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Btn { text: I18n.t("To its corner"); sym: "undo"; variant: "text"; onClicked: Quickshell.execDetached([page.bin, "reset", "perf"]) }
                Btn { text: I18n.t("Move it"); sym: "open_with"; primary: true; onClicked: { if (!page.c.on) Quickshell.execDetached([page.bin, "toggle", "perf", "on"]); mv.restart() } } } }
        Timer { id: mv; interval: 350; onTriggered: Quickshell.execDetached([page.bin, "move"]) }
        SegRow { label: I18n.t("Layout"); desc: I18n.t("Lines, or all of it in one line"); options: [{ label: I18n.t("In lines"), value: "a" }, { label: I18n.t("One line"), value: "b" }]; current: page.c.row ? "b" : "a"; onChosen: function(x) { page.put("row", x === "b") } }
        SliderRow { label: I18n.t("Size"); from: 0.7; to: 2; step: 0.05; decimals: 2; unit: "×"; value: page.c.size || 1; dflt: 1; onCommitted: function(x) { page.put("size", Number(x.toFixed(2))) } }
        SliderRow { label: I18n.t("Behind the numbers"); desc: I18n.t("0: only the numbers"); from: 0; to: 1; step: 0.02; decimals: 2; value: page.c.back !== undefined ? page.c.back : 0.62; dflt: 0.62; onCommitted: function(x) { page.put("back", Number(x.toFixed(2))) } }
        SegRow { label: I18n.t("When it shows"); desc: I18n.t("The keys on screen follow this too"); options: [{ label: I18n.t("Always"), value: "always" }, { label: I18n.t("In full screen"), value: "full" }, { label: I18n.t("In gaming mode"), value: "gaming" }]
            current: page.st.conf.when; onChosen: function(x) { page.put("when", x) } }

        SectionTitle { text: I18n.t("Frame rate"); sub: I18n.t("The game itself has to tell it: start it with MangoHud. MangoHud's own overlay stays hidden while this one is on.") }
        SettingRow { sym: page.st.mangohud ? "check_circle" : "error"; label: page.st.mangohud ? I18n.t("MangoHud is here") : I18n.t("MangoHud is missing"); desc: page.st.mangohud ? I18n.t("Steam: right click the game > Properties > Launch options") : I18n.t("Install the mangohud package, the other numbers work without it"); reserved: 230
            Btn { visible: page.st.mangohud; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: "mangohud %command%"; sym: "content_copy"
                onClicked: { Quickshell.execDetached(["wl-copy", "mangohud %command%"]); page.ctl.status = I18n.t("Copied") } } }
    }
}
