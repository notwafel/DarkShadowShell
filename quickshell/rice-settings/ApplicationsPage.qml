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

        SectionTitle { text: I18n.t("Applications"); sub: I18n.t("How the shell's own apps look. It starts with Files; more come here.") }

        SectionTitle { text: I18n.t("Files"); sub: I18n.t("The file manager (SUPER + E, or rice-files).") }
        ToggleRow { label: I18n.t("Show hidden files"); desc: I18n.t("Files and folders that start with a dot, like .icons and .config")
            dflt: true; checked: page.f.hidden !== false
            onToggled: function(x) { page.setv("hidden", x) } }
        SliderRow { label: I18n.t("Transparency"); desc: I18n.t("Lower is more see-through, like the dynamic island; blur sits behind it when blur is on")
            from: 0.3; to: 1; step: 0.02; decimals: 2
            dflt: 0.72; value: page.val("alpha", 0.72)
            onCommitted: function(x) { page.setv("alpha", Number(x.toFixed(2))) } }
        SliderRow { label: I18n.t("Inside panels"); desc: I18n.t("The darker blocks the files sit on: the top bar's field, the list header, the details preview")
            from: 0; to: 1; step: 0.02; decimals: 2
            dflt: 1; value: page.val("panel", 1)
            onCommitted: function(x) { page.setv("panel", Number(x.toFixed(2))) } }
        ToggleRow { label: I18n.t("Frost the menus"); desc: I18n.t("Blur what is behind the right-click menu and the dialogs, like the bar's cards. Off: flat tinted glass")
            dflt: true; checked: page.f.menuBlur !== false
            onToggled: function(x) { page.setv("menuBlur", x) } }
        SliderRow { visible: page.f.menuBlur !== false; label: I18n.t("Menu blur strength")
            desc: I18n.t("How much of the blurred backdrop the menu lets through (0: almost solid, 1: full glass). The blur radius itself is Hyprland's Blur size in Settings > Hyprland")
            from: 0; to: 1; step: 0.05; decimals: 2
            dflt: 0.85; value: page.val("menuBlurAmount", 0.85)
            onCommitted: function(x) { page.setv("menuBlurAmount", Number(x.toFixed(2))) } }
    }
}
