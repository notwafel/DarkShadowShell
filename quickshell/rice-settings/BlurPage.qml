import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Effects

// Settings > Appearance > Glass & blur (V8.20): how see-through the shell is and how strong the blur behind it, for everything at
// once, on a small desktop that shows it as you drag. rice-glass writes it everywhere; the fine controls are Hyprland's own.
Item {
    id: page
    property var ctl: Prefs.win
    property var gs: ({ alpha: 0.76, blur: true, preset: "", steps: ({}), wall: "" })
    readonly property var hv: ctl ? ctl.hv : ({})
    function h(k, d) { const v = hv["decoration.blur." + k]; return v === undefined || v === null ? d : v }
    readonly property bool on: h("enabled", gs.blur) !== false
    readonly property real solid: aS.dragging ? 1 - aS.shown / 100 : gs.alpha
    // the step nearest to the size and passes that are set
    function near(size, passes) {
        const r = size * Math.pow(2, passes - 1); let best = 5, d = 1e9
        for (const k in gs.steps) { const s = gs.steps[k], x = Math.abs(s[0] * Math.pow(2, s[1] - 1) - r); if (x < d) { d = x; best = Number(k) } }
        return best
    }
    readonly property int step: near(Number(h("size", 8)), Number(h("passes", 2)))
    readonly property real power: sS.dragging ? sS.shown : step
    property bool more: false
    function run(a, o) {
        const g = Object.assign({}, gs); g.preset = ""; Object.assign(g, o || {}); gs = g
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-glass"].concat(a.map(String)))
        after.restart()
    }
    function put(o) { const v = Object.assign({}, ctl.hv); for (const k in o) v["decoration.blur." + k] = o[k]; ctl.hv = v; if (o.enabled !== undefined) ctl.noBlur = !o.enabled }
    function preset(p) {
        const q = gs.presets[p]; if (!q) return
        if (q[1]) put({ enabled: true, size: gs.steps[q[1]][0], passes: gs.steps[q[1]][1], vibrancy: q[2], noise: q[3] }); else put({ enabled: false })
        run(["preset", p], { alpha: q[0], blur: !!q[1], preset: p })
    }
    Timer { id: after; interval: 1600; onTriggered: { page.ctl.hrun(["state"], ""); others.running = true } }
    Process { id: stP; running: true; command: ["bash", "-c", "\"$HOME/.local/bin/rice-glass\" state"]; stdout: StdioCollector { onStreamFinished: { try { page.gs = JSON.parse(text) } catch (e) { } } } }
    // the places that have a switch of their own
    property var rofi: ({ blur: true })
    property var noti: ({ blur: true, blur_popups: true })
    Process { id: others; running: true; command: ["bash", "-c", "\"$HOME/.local/bin/rice-rofi\" state; echo; echo @@; \"$HOME/.local/bin/rice-notify\" state"]
        stdout: StdioCollector { onStreamFinished: { const p = text.split("@@"); try { page.rofi = JSON.parse(p[0]) } catch (e) { } try { page.noti = JSON.parse(p[1]) } catch (e) { } } } }
    function tool(a) { Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/$1\" \"${@:2}\"", "_"].concat(a)) }

    readonly property string pic: gs.wall && /\.(png|jpe?g|webp)$/i.test(gs.wall) ? "file://" + gs.wall : ""

    // a piece of the desktop seen through frosted glass: the same picture, blurred, cut to this shape
    component Glass: Item {
        id: gl
        property real r: 14
        property color tint: M3.surface
        property real a: page.solid
        Item { id: gm; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * gl.r } }
        ShaderEffectSource { id: gsrc; anchors.fill: parent; visible: false; sourceItem: page.on ? soft : back; sourceRect: { stage.width; return Qt.rect(gl.mapToItem(stage, 0, 0).x, gl.mapToItem(stage, 0, 0).y, gl.width, gl.height) } }
        MultiEffect { anchors.fill: parent; source: gsrc; maskEnabled: true; maskSource: gm; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
        Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * gl.r; color: M3.alpha(gl.tint, gl.a); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.09); Behavior on color { ColorAnimation { duration: 160 } } }
    }

    PageScroll {
        anchors.fill: parent

        // ---------- a small desktop ----------
        Item {
            id: hold
            width: parent.width; height: Math.round(Math.min(330, width * 0.4))
            Item { id: hm; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * 28 } }
            layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: hm; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
            Item {
                id: stage
                anchors.fill: parent
                Item { id: back; anchors.fill: parent
                    Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: M3.primary } GradientStop { position: 1; color: M3.surfaceLowest } } }
                    // shapes to blur while the wallpaper is a video or not known
                    Blob { visible: page.pic === ""; x: parent.width * 0.1; y: -30; width: 210; height: 210; kind: Prefs.accentShape; color: M3.primaryContainer }
                    Blob { visible: page.pic === ""; x: parent.width * 0.6; y: 60; width: 260; height: 260; kind: Prefs.accentShape; color: M3.surfaceHighest }
                    Image { anchors.fill: parent; source: page.pic; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 1100 } }
                // how strong: the radius the two numbers of Hyprland give, in the size of this picture
                MultiEffect { id: soft; anchors.fill: parent; visible: false; source: back; blurEnabled: true; blurMax: 64; blur: Math.min(1, Math.pow(page.power / 10, 1.25)); autoPaddingEnabled: false; saturation: Number(page.h("vibrancy", 0.17)) * 0.6
                    layer.enabled: true }

                Glass { id: gBar; width: stage.width; height: 28; r: 0
                    Row { x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                        Rectangle { width: 26; height: 12; radius: M3.sq ? 0 : M3.rk * 6; color: M3.primary } Repeater { model: 3; Rectangle { width: 12; height: 12; radius: M3.sq ? 0 : M3.rk * 6; color: M3.alpha(M3.ink, 0.25) } } }
                    T { anchors.centerIn: parent; text: Qt.formatTime(new Date(), "HH:mm"); font.pixelSize: 12; font.bold: true }
                    Row { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 9
                        Repeater { model: ["volume_up", "wifi", "bluetooth"]; Icon { required property string modelData; name: modelData; size: 14; color: M3.ink } } } }
                Glass { x: parent.width - width - 18; y: 40; width: 214; height: parent.height - 62; r: 22
                    Column { x: 12; y: 12; width: parent.width - 24; spacing: 8
                        Rectangle { width: parent.width; height: 26; radius: M3.sq ? 0 : M3.rk * 13; color: M3.primary; T { anchors.centerIn: parent; text: I18n.t("Volume"); font.pixelSize: 11; font.bold: true; color: M3.inkPrimary } }
                        Repeater { model: 4; Rectangle { required property int index; width: parent.width; height: 34; radius: M3.sq ? 0 : M3.rk * 17; color: M3.alpha(M3.surfaceHigh, 0.7)
                            Rectangle { x: 6; y: 6; width: 22; height: 22; radius: M3.sq ? 0 : M3.rk * 11; color: index === 0 ? M3.primary : M3.primaryContainer } Rectangle { x: 36; y: 14; width: 96 - index * 14; height: 6; radius: M3.sq ? 0 : M3.rk * 3; color: M3.alpha(M3.ink, 0.55) } } } } }
                Glass { x: 24; y: 48; width: Math.min(300, parent.width * 0.42); height: parent.height - 108; r: 16; a: page.ctl.dst.terminalOpacity !== undefined ? Number(page.ctl.dst.terminalOpacity) : 0.6; tint: "#101014"
                    Column { x: 14; y: 14; spacing: 7
                        T { text: "~ $ fastfetch"; font.family: "monospace"; font.pixelSize: 12; color: M3.primary }
                        Repeater { model: 5; Rectangle { required property int index; width: [150, 110, 170, 90, 130][index]; height: 6; radius: M3.sq ? 0 : M3.rk * 3; color: M3.alpha(M3.ink, 0.45) } } } }
                Glass { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 46; width: 210; height: 38; r: 19
                    Row { anchors.centerIn: parent; spacing: 9; Repeater { model: 6; Rectangle { required property int index; width: 22; height: 22; radius: M3.sq ? 0 : M3.rk * 7; color: index % 2 ? M3.primaryContainer : M3.primary } } } }
            }
        }

        // ---------- one press ----------
        Row {
            id: pr
            width: parent.width; spacing: 8
            Repeater {
                model: [["solid", I18n.t("Solid"), I18n.t("No blur, fastest")], ["soft", I18n.t("Soft"), I18n.t("A hint of glass")], ["frosted", I18n.t("Frosted"), I18n.t("Like an icy window")], ["deep", I18n.t("Deep"), I18n.t("Strong and colorful")], ["clear", I18n.t("Clear"), I18n.t("Thin, almost water")]]
                delegate: Rectangle {
                    id: pt
                    required property var modelData
                    readonly property bool cur: page.gs.preset === modelData[0]
                    readonly property var q: (page.gs.presets || {})[modelData[0]] || [0.8, 4, 0.2, 0]
                    width: (pr.width - 32) / 5; height: 118; radius: M3.sq ? 0 : M3.rk * (cur ? 34 : (pm.pressed ? 14 : 22)); color: cur ? M3.primaryContainer : (pm.containsMouse ? M3.surfaceHighest : M3.surfaceHigh)
                    Behavior on radius { NumberAnimation { duration: M3.d(300); easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 180 } }
                    // what it does, drawn: a sheet of glass before a shape
                    Item { anchors.horizontalCenter: parent.horizontalCenter; y: 12; width: 74; height: 46
                        Blob { id: pb; x: 20; y: 2; width: 42; height: 42; kind: Prefs.accentShape; color: M3.primary; visible: false; layer.enabled: true }
                        MultiEffect { anchors.fill: pb; source: pb; blurEnabled: pt.q[1] !== null; blurMax: 32; blur: (pt.q[1] || 0) / 11 }
                        Rectangle { width: 42; height: 46; radius: M3.sq ? 0 : M3.rk * 12; color: M3.alpha(M3.surfaceLowest, pt.q[0] * 0.92); border.width: 1; border.color: M3.alpha(M3.ink, 0.16) } }
                    T { y: 66; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: pt.modelData[1]; font.pixelSize: 14; font.bold: true; color: pt.cur ? M3.inkPrimaryC : M3.ink }
                    T { y: 87; x: 6; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: pt.modelData[2]; font.pixelSize: 11; color: M3.inkDim }
                    MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.preset(pt.modelData[0]) }
                }
            }
        }

        ToggleRow { label: I18n.t("Blur"); desc: page.ctl.niri === true ? I18n.t("niri blurs from version 26.04: the bar, panels, widgets and the terminal get it where they are see-through.") : I18n.t("Frosts what is behind the bar, panels and see-through windows")
            checked: page.on; dflt: true; onToggled: function(v) { page.put({ enabled: v }); page.run(["blur", v ? "on" : "off"], { blur: v }) } }
        SliderRow { id: aS; label: I18n.t("Transparency"); desc: I18n.t("The bar and its cards, the dock, menus, the launcher and notifications, together"); from: 0; to: 70; step: 2; unit: "%"; dflt: 24
            value: Math.round((1 - page.gs.alpha) * 100); onCommitted: function(x) { page.run(["alpha", (1 - x / 100).toFixed(2)], { alpha: 1 - x / 100 }) } }
        SliderRow { id: sS; visible: page.on; label: I18n.t("Strength of the blur"); desc: I18n.t("Up to 4 is easy for any laptop. From 8 on it asks for a good graphics card"); from: 1; to: 10; step: 1; dflt: 4
            value: page.step; onCommitted: function(x) { const s = page.gs.steps[Math.round(x)]; if (s) page.put({ size: s[0], passes: s[1] }); page.run(["strength", Math.round(x)]) } }

        SectionTitle { text: I18n.t("Where"); visible: page.on }
        ToggleRow { visible: page.on; label: I18n.t("Launcher"); checked: page.rofi.blur !== false; dflt: true; onToggled: function(v) { page.rofi = Object.assign({}, page.rofi, { blur: v }); page.tool(["rice-rofi", "set", "blur", v ? "on" : "off"]) } }
        ToggleRow { visible: page.on; label: I18n.t("Dock"); checked: !page.ctl.dst.dock || page.ctl.dst.dock.blur !== false; dflt: true; onToggled: function(v) { page.ctl.dset("dock", "blur", v ? "on" : "off") } }
        ToggleRow { visible: page.on; label: I18n.t("Widgets"); checked: page.ctl.dst.widgetBlur !== false; dflt: true
            onToggled: function(v) { const d = JSON.parse(JSON.stringify(page.ctl.dst)); d.widgetBlur = v; page.ctl.dst = d; page.tool(["desktop-set", "widgets-blur", v ? "on" : "off"]) } }
        ToggleRow { visible: page.on; label: I18n.t("Control center"); checked: page.noti.blur !== false; dflt: true; onToggled: function(v) { page.noti = Object.assign({}, page.noti, { blur: v }); page.tool(["rice-notify", "set", "blur", v ? "on" : "off"]) } }
        ToggleRow { visible: page.on; label: I18n.t("Notifications"); checked: page.noti.blur_popups !== false; dflt: true; onToggled: function(v) { page.noti = Object.assign({}, page.noti, { blur_popups: v }); page.tool(["rice-notify", "set", "blur_popups", v ? "on" : "off"]) } }

        SectionTitle { text: I18n.t("Widgets and terminal") }
        SliderRow { label: I18n.t("Transparency of the widgets"); from: 0; to: 80; step: 5; unit: "%"; value: Math.round((1 - (page.ctl.dst.widgetOpacity !== undefined ? Number(page.ctl.dst.widgetOpacity) : 1)) * 100)
            onCommitted: function(x) { const o = (1 - x / 100).toFixed(2), d = JSON.parse(JSON.stringify(page.ctl.dst)); d.widgetOpacity = Number(o); page.ctl.dst = d; page.tool(["desktop-set", "widgets-opacity", o]) } }
        SliderRow { label: I18n.t("See-through terminal"); from: 0; to: 70; step: 5; unit: "%"; value: Math.round((1 - (page.ctl.dst.terminalOpacity !== undefined ? Number(page.ctl.dst.terminalOpacity) : 0.6)) * 100)
            onCommitted: function(x) { const o = (1 - x / 100).toFixed(2), d = JSON.parse(JSON.stringify(page.ctl.dst)); d.terminalOpacity = Number(o); page.ctl.dst = d; page.tool(["desktop-set", "terminal-opacity", o]) } }

        Pill { visible: page.on; label: page.more ? I18n.t("Hide the fine controls") : I18n.t("Fine controls"); onClicked: page.more = !page.more }
        OptionsList {
            visible: page.on && page.more; width: parent.width; ctl: page.ctl
            specs: page.more ? [
                { key: "decoration.blur.vibrancy", type: "slider", label: I18n.t("Vibrancy"), desc: I18n.t("Color saturation of the blur"), min: 0, max: 1, step: 0.05, dec: 2, def: 0.17 },
                { key: "decoration.blur.noise", type: "slider", label: I18n.t("Noise"), desc: I18n.t("Film grain on the blurred area"), min: 0, max: 0.5, step: 0.01, dec: 2, def: 0.01 },
                { key: "decoration.blur.contrast", type: "slider", label: I18n.t("Contrast"), desc: I18n.t("Contrast of the blurred area"), min: 0, max: 2, step: 0.05, dec: 2, def: 0.89 },
                { key: "decoration.blur.brightness", type: "slider", label: I18n.t("Brightness"), desc: I18n.t("Brightness of the blurred area"), min: 0, max: 2, step: 0.05, dec: 2, def: 0.81 },
                { key: "decoration.blur.xray", type: "toggle", label: I18n.t("X-ray blur"), desc: I18n.t("Blur only the wallpaper, not other windows") },
                { key: "decoration.blur.popups", type: "toggle", label: I18n.t("Blur popups"), desc: I18n.t("Also blur menus and popups") }
            ].filter(function(o) { return page.ctl.hv[o.key] !== undefined }) : []
        }
    }
}
