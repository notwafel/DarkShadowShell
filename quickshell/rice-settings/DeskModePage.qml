import Quickshell
import Quickshell.Io
import QtQuick

// V10: Settings > Desktop > Desktop mode: windows you move with the mouse, and a taskbar. rice-deskmode turns it on and off; the rest is
// written by desktop-set ("deskmode" and "deskbar" in desktop.json), and the shell follows at once. On top a small screen that shows it.
Item {
    id: page
    property var ctl: Prefs.win
    readonly property string home: Quickshell.env("HOME")
    property var cfg: ({})
    readonly property var m: cfg.deskmode || ({})
    readonly property var b: cfg.deskbar || ({})
    readonly property bool on: m.enabled === true
    property var can: ({ wm: "", bars: true, floats: true })
    property bool busy: false
    function bin(l) { Quickshell.execDetached([home + "/.local/bin/" + l[0]].concat(l.slice(1).map(String))) }
    FileView { id: file; path: page.home + "/.config/rice/desktop.json"; watchChanges: true; printErrors: false; onFileChanged: reload()
        onLoaded: { try { page.cfg = JSON.parse(text()); page.busy = false } catch (e) { } } }
    Process { running: true; command: [page.home + "/.local/bin/rice-deskmode", "state"]; stdout: StdioCollector { onStreamFinished: { try { page.can = JSON.parse(text) } catch (e) { } } } }
    // at once here; the file says the same a moment later
    function put(sect, k, v) {
        const n = Object.assign({}, cfg); n[sect] = Object.assign({}, n[sect] || {}); n[sect][k] = v; cfg = n
        bin(["desktop-set", sect, k, typeof v === "boolean" ? (v ? "on" : "off") : Array.isArray(v) ? (k === "skip" ? JSON.stringify(v) : v.join(",") || "none") : v])
    }
    function hides() { return b.smartHide ? "near" : b.hover ? "auto" : "always" }
    function setHides(v) { const n = Object.assign({}, cfg); n.deskbar = Object.assign({}, n.deskbar, { smartHide: v === "near", hover: v !== "always" }); cfg = n; bin(["desktop-set", "deskbar", "behavior", v]) }
    readonly property var mods: Array.isArray(b.mods) ? b.mods : []
    function mod(k, on) {
        let l = mods.filter(function(x) { return x !== k })
        if (on) l = k === "launcher" ? [k].concat(l) : l.concat([k])
        put("deskbar", "mods", l)
    }
    Timer { id: late; interval: 9000; onTriggered: page.busy = false }

    PageScroll {
        anchors.fill: parent

        // ---------- a small screen that does it ----------
        Rectangle {
            id: demo
            width: parent.width; height: 264; radius: M3.sq ? 0 : M3.rXL; clip: true
            gradient: Gradient { GradientStop { position: 0; color: M3.stageTop } GradientStop { position: 1; color: M3.stageBottom } }
            // 0 .. 1 how far it is a desktop; off: tiles
            property real k: page.on ? 1 : 0
            Behavior on k { NumberAnimation { duration: M3.d(720); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1, 1, 1] } }
            readonly property bool live: page.visible && Prefs.moves && page.on
            // the first window wanders while it is on
            property real go: 0
            SequentialAnimation on go { running: demo.live; loops: Animation.Infinite
                PauseAnimation { duration: 1400 } NumberAnimation { to: 1; duration: 1500; easing.type: Easing.InOutCubic } PauseAnimation { duration: 1700 } NumberAnimation { to: 0; duration: 1500; easing.type: Easing.InOutCubic } }
            Item {
                id: scr
                anchors.centerIn: parent; width: Math.min(parent.width - 48, 430); height: 226
                function mix(a, b) { return a + (b - a) * demo.k }
                Repeater {
                    // [as a tile: x, y, w, h], [as a window: x, y, w, h], its sign
                    model: [[[0.01, 0.02, 0.485, 0.96], [0.05, 0.12, 0.5, 0.56], "terminal"], [[0.505, 0.02, 0.485, 0.47], [0.47, 0.05, 0.46, 0.5], "public"], [[0.505, 0.51, 0.485, 0.47], [0.36, 0.3, 0.44, 0.5], "folder"]]
                    delegate: Rectangle {
                        id: wn
                        required property var modelData
                        required property int index
                        readonly property var t: modelData[0]
                        readonly property var f: modelData[1]
                        readonly property bool main: index === 2
                        x: scr.mix(t[0], f[0] + (main ? demo.go * 0.16 : 0)) * scr.width; y: scr.mix(t[1], f[1] - (main ? demo.go * 0.12 : 0)) * scr.height; width: scr.mix(t[2], f[2]) * scr.width; height: scr.mix(t[3], f[3]) * scr.height
                        radius: M3.sq ? 0 : 12; color: main ? M3.primaryContainer : M3.surfaceHigh; border.width: 1.5; border.color: main ? M3.primary : M3.outlineVariant
                        Icon { anchors.centerIn: parent; name: wn.modelData[2]; glyph: ""; size: 24; color: wn.main ? M3.inkPrimaryC : M3.inkDim; opacity: 0.8 }
                        // its title bar
                        Rectangle { visible: page.m.bars !== false && (page.m.only !== true || wn.main); opacity: demo.k; x: 0; y: -height - 3; width: parent.width; height: 15; radius: M3.sq ? 0 : 8; color: wn.main ? M3.primary : M3.surfaceHighest
                            Row { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                                Repeater { model: 3; Rectangle { width: 6; height: 6; radius: 3; color: wn.main ? M3.inkPrimary : M3.inkDim; opacity: 0.85 } } } }
                    }
                }
                // the taskbar
                Rectangle {
                    readonly property bool full: page.b.style === "full"
                    anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - (height + (full ? 0 : 6)) * Math.min(1, demo.k) + (1 - Math.min(1, demo.k)) * 20; opacity: Math.min(1, demo.k * 1.4)
                    width: full ? parent.width : tr.implicitWidth + 18; height: 28; radius: M3.sq ? 0 : (full ? 6 : 14); color: M3.surfaceHighest
                    Behavior on width { NumberAnimation { duration: M3.d(420); easing.type: Easing.OutBack } }
                    Row { id: tr; anchors.centerIn: parent; spacing: 7
                        Rectangle { visible: page.mods.indexOf("launcher") >= 0; width: 24; height: 18; radius: M3.sq ? 0 : 9; color: M3.primary }
                        Repeater { model: 4; Rectangle { required property int index; width: 18; height: 18; radius: M3.sq ? 0 : (page.b.style === "pills" ? 9 : 6); color: [M3.primaryContainer, M3.secondaryContainer, M3.tertiaryContainer, M3.surfaceHigh][index] } }
                        Row { visible: page.mods.indexOf("spaces") >= 0; anchors.verticalCenter: parent.verticalCenter; spacing: 3; Rectangle { width: 14; height: 8; radius: 4; color: M3.primary } Rectangle { width: 8; height: 8; radius: 4; color: M3.inkDim; opacity: 0.5 } }
                    }
                }
            }
        }
        ToggleRow { sym: "desktop_windows"; lit: checked; label: I18n.t("Desktop mode"); checked: page.on
            desc: page.busy ? I18n.t("One moment ...") : page.can.floats === false ? I18n.t("DriftWM already works like this: here it adds the taskbar") : I18n.t("Every app opens in a window you can move. Off: everything goes back into its tile")
            onToggled: function(v) { const n = Object.assign({}, page.cfg); n.deskmode = Object.assign({}, n.deskmode, { enabled: v }); page.cfg = n; page.busy = true; late.restart(); page.bin(["rice-deskmode", v ? "on" : "off"]) } }

        SectionTitle { text: I18n.t("Windows"); sym: "web_asset"; sub: I18n.t("Hold a title bar to move the window, pull an edge to resize it, click twice to fill the screen") }
        ToggleRow { label: I18n.t("Title bars"); desc: I18n.t("The name of the app and its buttons: minimize, maximize, close"); dflt: true; checked: page.m.bars !== false; onToggled: function(v) { page.put("deskmode", "bars", v) } }
        ToggleRow { visible: page.m.bars !== false; label: I18n.t("Only on the window you are in"); dflt: false; checked: page.m.only === true; onToggled: function(v) { page.put("deskmode", "only", v) } }
        ToggleRow { visible: page.m.bars !== false; label: I18n.t("The name on the title bar"); dflt: true; checked: page.m.title !== false; onToggled: function(v) { page.put("deskmode", "title", v) } }
        SliderRow { visible: page.m.bars !== false; label: I18n.t("How tall they are"); from: 26; to: 48; step: 2; unit: " px"; dflt: 34; value: page.m.height || 34; onCommitted: function(v) { page.put("deskmode", "height", Math.round(v)) } }
        ToggleRow { label: I18n.t("Fill a part of the screen"); desc: I18n.t("Let go of a window at the top, at a side or in a corner. You see where before you let go"); dflt: true; checked: page.m.snap !== false; onToggled: function(v) { page.put("deskmode", "snap", v) } }
        ToggleRow { label: I18n.t("New windows a little beside each other"); desc: I18n.t("So that one never hides another completely"); dflt: true; checked: page.m.cascade !== false; onToggled: function(v) { page.put("deskmode", "cascade", v) } }
        SettingRow { visible: Array.isArray(page.m.skip) && page.m.skip.length > 0; label: I18n.t("Apps without a title bar"); desc: visible ? page.m.skip.join(",  ") : ""; reserved: 130
            Btn { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("Clear"); onClicked: page.put("deskmode", "skip", []) } }

        SectionTitle { text: I18n.t("Taskbar"); sym: "dock_to_bottom"; sub: I18n.t("It is there while Desktop mode is on. A click on the app you are in puts it away, another click brings it back") }
        SegRow { label: I18n.t("Style"); options: [{ label: I18n.t("Floating"), value: "floating" }, { label: I18n.t("Pills"), value: "pills" }, { label: I18n.t("Edge"), value: "edge" }, { label: I18n.t("Full width"), value: "full" }]; dflt: "floating"; current: page.b.style || "floating"; onChosen: function(v) { page.put("deskbar", "style", v) } }
        SegRow { label: I18n.t("When it shows"); options: [{ label: I18n.t("Always"), value: "always" }, { label: I18n.t("At the pointer"), value: "auto" }, { label: I18n.t("When there is room"), value: "near" }]; dflt: "always"; current: page.hides(); onChosen: function(v) { page.setHides(v) } }
        SliderRow { label: I18n.t("Size"); from: 24; to: 64; step: 2; unit: " px"; dflt: 36; value: page.b.iconSize || 36; onCommitted: function(v) { page.put("deskbar", "iconSize", Math.round(v)) } }
        SliderRow { label: I18n.t("Grow under the pointer"); from: 0; to: 100; step: 5; unit: " %"; dflt: 0; value: page.b.magnify || 0; onCommitted: function(v) { page.put("deskbar", "magnify", Math.round(v)) } }
        SliderRow { label: I18n.t("See-through"); from: 0; to: 80; step: 2; unit: " %"; dflt: 22; value: Math.round((1 - (page.b.opacity !== undefined ? page.b.opacity : 0.78)) * 100); onCommitted: function(v) { page.put("deskbar", "opacity", (1 - v / 100).toFixed(2)) } }
        Repeater {
            model: [["launcher", "All apps", "The button with the atom: your apps, a search that works out sums, and the power buttons"], ["spaces", "Workspaces", "Their numbers; a click goes there"], ["quick", "Quick panel", "Wi-Fi and volume in one: brightness, volume, network and more"],
                    ["clock", "Clock", ""], ["battery", "Battery", ""], ["desk", "Show the desktop", "Puts all windows away, and brings them back"]]
            delegate: ToggleRow { required property var modelData; label: I18n.t(modelData[1]); desc: modelData[2] !== "" ? I18n.t(modelData[2]) : ""; checked: page.mods.indexOf(modelData[0]) >= 0; onToggled: function(v) { page.mod(modelData[0], v) } }
        }
        SettingRow { sym: "edit"; label: I18n.t("More: the order, the apps, the icons"); desc: I18n.t("In Edit mode, on the screen itself"); reserved: 130
            Btn { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("Edit"); onClicked: page.bin(["desktop-set", "edit", "on", "dock"]) } }
    }
}
