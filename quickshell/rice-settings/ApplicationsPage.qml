import Quickshell
import Quickshell.Io
import QtQuick

// Settings > Applications: how the shell's own apps look. It starts with Files; each app keeps its prefs in
// ~/.config/rice/apps/NAME.json (written through rice-apps-helper), so the app reads them when it opens.
Item {
    id: page
    property var ctl
    property var f: ({})
    property bool ready: false
    // V7.43: the Files settings start folded away; the page stays short when more apps arrive
    property bool filesOpen: false
    // V7.24: the Calculator's own glass, the same way
    property bool calcOpen: false
    property var cf: ({})
    function cval(k, d) { return page.cf[k] !== undefined ? Number(page.cf[k]) : d }
    function setc(k, v) {
        const n = Object.assign({}, page.cf)
        n[k] = v
        page.cf = n
        setcProc.command = ["bash", "-c", "\"$1\" prefs calc set \"$2\"", "_", page.helper, JSON.stringify(n)]
        setcProc.running = true
    }
    Process {
        id: setcProc
        running: false
    }
    Process {
        id: getcProc
        command: ["bash", "-c", "\"$1\" prefs calc get 2>/dev/null", "_", page.helper]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let j = {}
                try { j = JSON.parse(text) } catch (e) { j = {} }
                page.cf = j || {}
            }
        }
    }

    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/rice-apps-helper"

    function val(k, d) { return page.f[k] !== undefined ? Number(page.f[k]) : d }
    function setv(k, v) {
        const n = Object.assign({}, page.f)
        n[k] = v
        n.v = 2
        page.f = n
        write()
    }
    function write() {
        setProc.command = ["bash", "-c", "\"$1\" prefs files set \"$2\"", "_", page.helper, JSON.stringify(page.f)]
        setProc.running = true
    }
    Process {
        id: getProc
        command: ["bash", "-c", "\"$1\" prefs files get 2>/dev/null", "_", page.helper]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let j = {}
                try { j = JSON.parse(text) } catch (e) { j = {} }
                // V7.28: hidden files are on by default; an older prefs file (no v) is moved to that once, then saved
                const old = !(Number(j.v) >= 2)
                if (old) j.hidden = true
                if (j.alpha === undefined) j.alpha = 0.72
                if (j.panel === undefined) j.panel = 1
                if (j.bright === undefined) j.bright = 1
                if (j.panelBright === undefined) j.panelBright = 1
                j.v = 2
                page.f = j
                page.ready = true
                if (old) page.write()
            }
        }
    }
    Process { id: setProc }

    PageScroll {
        anchors.fill: parent

        SectionTitle { text: I18n.t("Applications"); sub: I18n.t("How the shell's own apps look: Files and the Calculator.") }

        Rectangle {
            width: parent.width; height: 66
            radius: M3.sq ? 0 : (16)
            color: fmouse.containsMouse ? M3.surfaceHigh : M3.surfaceC
            Behavior on color { ColorAnimation { duration: 140 } }
            Rectangle {
                x: 14; anchors.verticalCenter: parent.verticalCenter
                width: 40; height: 40; radius: M3.sq ? 0 : (12)
                color: M3.secondaryContainer
                Icon { anchors.centerIn: parent; name: "folder"; glyph: ""; size: 19; color: M3.inkSecondaryC }
            }
            Column {
                x: 66; anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                T { text: I18n.t("Files"); font.pixelSize: 14; font.weight: Font.DemiBold }
                T { text: I18n.t("The file manager (SUPER + E, or rice-files)."); font.pixelSize: 11; color: M3.inkDim }
            }
            Icon { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                name: page.filesOpen ? "expand_less" : "expand_more"; glyph: ""; size: 20; color: M3.inkDim }
            MouseArea { id: fmouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: page.filesOpen = !page.filesOpen }
        }
        Column {
            width: parent.width
            spacing: 10
            visible: page.filesOpen
            ToggleRow { label: I18n.t("Show hidden files"); desc: I18n.t("Files and folders that start with a dot, like .icons and .config")
                dflt: true; checked: page.f.hidden !== false
                onToggled: function(x) { page.setv("hidden", x) } }
        SliderRow { label: I18n.t("Transparency"); desc: I18n.t("Lower is more see-through, like the dynamic island; blur sits behind it when blur is on")
            from: 0.3; to: 1; step: 0.02; decimals: 2
            dflt: 0.72; value: page.val("alpha", 0.72)
            onCommitted: function(x) { page.setv("alpha", Number(x.toFixed(2))) } }
        SliderRow { label: I18n.t("Background brightness"); desc: I18n.t("Lighter or darker than the theme (1 keeps it); above 1 turns toward white, below it toward black")
            from: 0; to: 2; step: 0.05; decimals: 2
            dflt: 1; value: page.val("bright", 1)
            onCommitted: function(x) { page.setv("bright", Number(x.toFixed(2))) } }
        SliderRow { label: I18n.t("Inside panels"); desc: I18n.t("The darker blocks the files sit on: the top bar's field, the list header, the details preview")
            from: 0; to: 1; step: 0.02; decimals: 2
            dflt: 1; value: page.val("panel", 1)
            onCommitted: function(x) { page.setv("panel", Number(x.toFixed(2))) } }
        SliderRow { label: I18n.t("Inside panel brightness"); desc: I18n.t("Lighter or darker than the theme (1 keeps it); it does not change the background")
            from: 0; to: 2; step: 0.05; decimals: 2
            dflt: 1; value: page.val("panelBright", 1)
            onCommitted: function(x) { page.setv("panelBright", Number(x.toFixed(2))) } }
        ToggleRow { label: I18n.t("Frost the menus"); desc: I18n.t("Blur what is behind the right-click menu and the dialogs, like the bar's cards. Off: flat tinted glass")
            dflt: true; checked: page.f.menuBlur !== false
            onToggled: function(x) { page.setv("menuBlur", x) } }
        SliderRow { visible: page.f.menuBlur !== false; label: I18n.t("Menu blur strength")
            desc: I18n.t("How much of the blurred backdrop the menu lets through (0: almost solid, 1: full glass). The blur radius itself is Hyprland's Blur size in Settings > Hyprland")
            from: 0; to: 1; step: 0.05; decimals: 2
            dflt: 0.85; value: page.val("menuBlurAmount", 0.85)
            onCommitted: function(x) { page.setv("menuBlurAmount", Number(x.toFixed(2))) } }
        }

        // V7.24: the Calculator, the same way — its own glass, folded away like Files
        Rectangle {
            width: parent.width; height: 66
            radius: M3.sq ? 0 : (16)
            color: cmouse.containsMouse ? M3.surfaceHigh : M3.surfaceC
            Behavior on color { ColorAnimation { duration: 140 } }
            Rectangle {
                x: 14; anchors.verticalCenter: parent.verticalCenter
                width: 40; height: 40; radius: M3.sq ? 0 : (12)
                color: M3.secondaryContainer
                Icon { anchors.centerIn: parent; name: "calculate"; glyph: ""; size: 19; color: M3.inkSecondaryC }
            }
            Column {
                x: 66; anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                T { text: I18n.t("Calculator"); font.pixelSize: 14; font.weight: Font.DemiBold }
                T { text: I18n.t("Basic, Advanced and Programming, in its own small window (rice-app calc)."); font.pixelSize: 11; color: M3.inkDim }
            }
            Icon { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                name: page.calcOpen ? "expand_less" : "expand_more"; glyph: ""; size: 20; color: M3.inkDim }
            MouseArea { id: cmouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: page.calcOpen = !page.calcOpen }
        }
        Column {
            width: parent.width
            spacing: 10
            visible: page.calcOpen
            SliderRow { label: I18n.t("Transparency"); desc: I18n.t("Lower is more see-through, like the dynamic island; blur sits behind it when blur is on")
                from: 0.3; to: 1; step: 0.02; decimals: 2
                dflt: 0.72; value: page.cval("alpha", 0.72)
                onCommitted: function(x) { page.setc("alpha", Number(x.toFixed(2))) } }
            SliderRow { label: I18n.t("Background brightness"); desc: I18n.t("Lighter or darker than the theme (1 keeps it); above 1 turns toward white, below it toward black")
                from: 0; to: 2; step: 0.05; decimals: 2
                dflt: 1; value: page.cval("bright", 1)
                onCommitted: function(x) { page.setc("bright", Number(x.toFixed(2))) } }
        }
    }
}
