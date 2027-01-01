import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Effects

// V9.2.3 Settings > Appearance > Terminal: how your terminal looks (rice-look term): see-through, the letters, the cursor, the room
// around it. The window on top is drawn with your real colors and types by itself; every change shows in it at once.
Item {
    id: page
    property var ctl: Prefs.win
    property var st: ({ term: {}, term_set: [], palette: {}, terminal: { list: [] }, shell: {} })
    readonly property var t: st.term || {}
    readonly property var pal: st.palette || {}
    readonly property bool live: page.visible && Prefs.plays
    readonly property string home: Quickshell.env("HOME")
    readonly property real solid: page.ctl.dst.terminalOpacity !== undefined ? Number(page.ctl.dst.terminalOpacity) : 0.6
    readonly property var info: { const l = st.terminal && st.terminal.list ? st.terminal.list : []; for (const x of l) if (x.id === st.terminal.current) return x; return null }
    readonly property bool ours: !info || ["kitty", "foot", "alacritty", "ghostty"].indexOf(info.id) >= 0
    readonly property bool kitty: !!info && info.id === "kitty"
    readonly property string pic: st.wallpaper && /\.(png|jpe?g|webp)$/i.test(st.wallpaper) ? "file://" + st.wallpaper : ""
    Process { id: stP; running: true; command: [page.home + "/.local/bin/rice-look", "state"]; stdout: StdioCollector { onStreamFinished: { try { page.st = JSON.parse(text) } catch (e) { } } } }
    // the terminal's colors change with the wallpaper, and with dark and light
    FileView { path: page.home + "/.config/kitty/current-theme.conf"; watchChanges: true; printErrors: false; onFileChanged: stAgain.restart() }
    Timer { id: stAgain; interval: 300; onTriggered: if (!stP.running) stP.running = true; else restart() }
    property var todo: []
    function set(k, v) {
        const s = Object.assign({}, st), n = Object.assign({}, s.term); n[k] = v; s.term = n; st = s
        todo = todo.concat([["term", k, v === true ? "on" : v === false ? "off" : String(v)]]); next()
    }
    function next() { if (setP.running || !todo.length) return; setP.command = [home + "/.local/bin/rice-look"].concat(todo[0]); todo = todo.slice(1); setP.running = true }
    Process { id: setP; onExited: { page.ctl.status = I18n.t("Applied"); if (page.todo.length) page.next(); else stAgain.restart() } }
    function c(k, d) { return pal[k] || d }

    PageScroll {
        id: ps
        anchors.fill: parent

        // ---------- the terminal ----------
        Item {
            id: stage
            width: parent.width; height: Math.round(Math.max(300, Math.min(360, width * 0.4)))
            Item { id: sm; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rXL } }
            layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: sm; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
            Item {
                id: back
                anchors.fill: parent
                Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: M3.primary } GradientStop { position: 1; color: M3.primaryContainer } } }
                Image { anchors.fill: parent; source: page.pic; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 1100 }
            }
            MultiEffect { id: soft; anchors.fill: parent; visible: false; source: back; blurEnabled: true; blurMax: 48; blur: 0.8; autoPaddingEnabled: false; layer.enabled: true }
            Item {
                id: tw
                anchors.centerIn: parent; width: parent.width - 72; height: parent.height - 52
                Item { id: tm; anchors.fill: parent; visible: false; layer.enabled: true; Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : 14 } }
                ShaderEffectSource { id: ts; anchors.fill: parent; visible: false; sourceItem: soft; sourceRect: Qt.rect(tw.x, tw.y, tw.width, tw.height) }
                MultiEffect { anchors.fill: parent; source: ts; maskEnabled: true; maskSource: tm; maskThresholdMin: 0.5; maskSpreadAtMin: 1; visible: page.solid < 0.995 }
                Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : 14; color: page.c("background", "#101014"); opacity: page.solid; Behavior on color { ColorAnimation { duration: 400 } } Behavior on opacity { NumberAnimation { duration: 260 } } }
                Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : 14; color: "transparent"; border.width: 2; border.color: M3.alpha(page.c("primary", M3.primary), 0.7) }
                // it types: a line, then what it answers; after the last one it clears and starts again
                Item {
                    id: scr
                    x: px * 1.2 + 4; y: px * 1.2 + 2; width: parent.width - 2 * x; height: parent.height - 2 * y
                    clip: true
                    readonly property real px: page.t.pad !== undefined ? page.t.pad : 10
                    Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    readonly property real fs: (page.t.size || 11) * 1.28
                    readonly property var play: [
                        { c: "ls ~/Pictures", o: ["<b><font color='4'>Wallpapers</font></b>   <b><font color='4'>Screenshots</font></b>   cat.png   notes.md"] },
                        { c: "git status -s", o: ["<font color='2'>A</font>  new-idea.qml", "<font color='1'> M</font> README.md"] },
                        { c: "echo \"hello, " + (Quickshell.env("USER") || "you") + "\"", o: ["hello, " + (Quickshell.env("USER") || "you")] },
                        { c: "seq 3 | rev", o: ["<font color='5'>1</font>", "<font color='6'>2</font>", "<font color='3'>3</font>"] }]
                    property int step: 0
                    property int typed: 0
                    property int rest: 0
                    readonly property bool said: typed >= play[step].c.length + 5
                    Timer {
                        interval: 75; repeat: true; running: page.live
                        onTriggered: {
                            if (!scr.said) { scr.typed++; return }
                            if (++scr.rest < 16) return
                            scr.rest = 0; scr.typed = 0
                            scr.step = scr.step + 1 >= scr.play.length ? 0 : scr.step + 1
                        }
                    }
                    function paint(s) { return s.replace(/color='(\d+)'/g, (m, n) => "color='" + page.c("color" + n, "#ffffff") + "'") }
                    readonly property string prompt: "<b><font color='" + page.c("primary", "#9ec9bd") + "'>~</font></b> <b><font color='" + page.c("tertiary", "#c0a0ff") + "'>\u276f</font></b>&nbsp;"
                    readonly property string text: {
                        const l = []
                        for (let i = 0; i <= step; i++) {
                            const s = play[i], now = i === step
                            l.push(prompt + (now ? s.c.slice(0, typed) : s.c).replace(/&/g, "&amp;").replace(/</g, "&lt;"))
                            if (!now || said) for (const o of s.o) l.push(paint(o))
                        }
                        if (said) l.push(prompt)
                        return l.join("<br>")
                    }
                    Text {
                        id: out
                        // the newest line stays in view
                        y: Math.min(0, scr.height - implicitHeight)
                        textFormat: Text.StyledText; text: scr.text; color: page.c("foreground", "#e5e3e3")
                        font.family: page.st.font && Qt.fontFamilies().indexOf(page.st.font) >= 0 ? page.st.font : Fonts.mono; font.pixelSize: scr.fs
                    }
                    TextMetrics { id: cell; font: out.font; text: "M" }
                    FontMetrics { id: fm; font: out.font }
                    Rectangle {
                        id: cur
                        readonly property string kind: page.t.cursor || "block"
                        readonly property int n: (scr.said ? 0 : Math.min(scr.typed, scr.play[scr.step].c.length)) + 4
                        readonly property real line: out.implicitHeight / Math.max(1, out.lineCount)
                        x: n * cell.advanceWidth
                        width: kind === "beam" ? 2 : cell.advanceWidth
                        height: kind === "underline" ? 2 : line
                        y: out.y + out.implicitHeight - (kind === "underline" ? 3 : line)
                        color: page.c("cursor", "#ffffff"); opacity: page.t.blink !== false && blinkT.off ? 0 : (kind === "block" ? 0.85 : 1)
                        Behavior on x { enabled: page.t.trail === true; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        Behavior on width { NumberAnimation { duration: 160 } }
                        Behavior on height { NumberAnimation { duration: 160 } }
                        Timer { id: blinkT; property bool off: false; interval: 520; repeat: true; running: page.live && page.t.blink !== false; onTriggered: off = scr.said ? !off : false }
                    }
                }
                // your sixteen colors
                Row {
                    anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 14; spacing: 5
                    Repeater { model: 8; Rectangle { required property int index; width: 16; height: 16; radius: M3.sq ? 0 : 8; color: page.c("color" + index, "#888888"); border.width: 1; border.color: M3.alpha(page.c("foreground", "#ffffff"), 0.18) } }
                }
            }
            T { visible: !page.ours; x: 20; y: 14; text: I18n.t("%1 has its own settings: here only the preview follows", page.info ? page.info.name : ""); font.pixelSize: 11; color: "white" }
        }

        Row {
            spacing: 8; topPadding: 2
            Btn { text: I18n.t("Open it"); sym: "terminal"; icon: "\uf120"; primary: true; onClicked: Quickshell.execDetached([page.home + "/.local/bin/rice-look", "try"]) }
            Btn { text: I18n.t("Which terminal and shell"); sym: "swap_horiz"; icon: "\uf0ec"; onClicked: page.ctl.page = 29 }
            Btn { visible: (page.st.term_set || []).length > 0; variant: "text"; text: I18n.t("As it was"); sym: "restart_alt"; icon: "\uf0e2"; onClicked: { page.todo = page.todo.concat([["term", "reset"]]); page.next() } }
        }

        SectionTitle { text: I18n.t("Background"); sym: "blur_on"; sub: I18n.t("Your wallpaper behind the letters") }
        SliderRow {
            label: I18n.t("See-through"); desc: I18n.t("0 is solid. Blur sits behind it (Glass & blur)"); from: 0; to: 70; step: 5; unit: " %"; dflt: 40
            value: Math.round((1 - page.solid) * 100)
            onCommitted: function(x) { const o = (1 - x / 100).toFixed(2), d = JSON.parse(JSON.stringify(page.ctl.dst)); d.terminalOpacity = Number(o); page.ctl.dst = d; Quickshell.execDetached([page.home + "/.local/bin/desktop-set", "terminal-opacity", o]) }
        }
        SliderRow { label: I18n.t("Room around the text"); from: 0; to: 40; step: 1; unit: " px"; dflt: 10; value: page.t.pad !== undefined ? page.t.pad : 10; onCommitted: function(x) { page.set("pad", Math.round(x)) } }

        SectionTitle { text: I18n.t("Letters"); sym: "text_fields"; sub: page.st.font || "" }
        SliderRow { label: I18n.t("Text size"); from: 7; to: 24; step: 1; unit: " pt"; dflt: 11; value: page.t.size || 11; onCommitted: function(x) { page.set("size", Math.round(x)) } }
        SettingRow {
            label: I18n.t("Font"); desc: I18n.t("Terminals use the fixed-width font of the shell"); reserved: 170
            Btn { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("Choose"); sym: "arrow_forward"; icon: "\uf061"; onClicked: page.ctl.page = 19 }
        }

        SectionTitle { text: I18n.t("Cursor"); sym: "text_select_start"; sub: I18n.t("Where the next letter goes") }
        SegRow { label: I18n.t("Shape"); options: [{ label: I18n.t("Block"), value: "block" }, { label: I18n.t("Beam"), value: "beam" }, { label: I18n.t("Underline"), value: "underline" }]; dflt: "block"
            current: page.t.cursor || "block"; onChosen: function(v) { page.set("cursor", v) } }
        ToggleRow { label: I18n.t("It blinks"); dflt: true; checked: page.t.blink !== false; onToggled: function(v) { page.set("blink", v) } }
        ToggleRow {
            visible: page.kitty
            label: I18n.t("Clear terminal scrollback")
            desc: I18n.t("In Kitty with Fish, clear also removes the lines you can scroll back to")
            dflt: false; checked: page.t.clear_scrollback === true
            onToggled: function(v) { page.set("clear_scrollback", v) }
        }
        ToggleRow { visible: page.kitty; label: I18n.t("It leaves a trail"); desc: I18n.t("When it jumps far, it glides there (kitty)"); dflt: false; checked: page.t.trail === true; onToggled: function(v) { page.set("trail", v) } }

        SectionTitle { text: I18n.t("History"); sym: "history"; sub: I18n.t("How far you can scroll back") }
        SegRow { label: I18n.t("Lines"); options: [{ label: "2 000", value: "2000" }, { label: "10 000", value: "10000" }, { label: "50 000", value: "50000" }]; dflt: "2000"
            current: String(page.t.lines || 2000); onChosen: function(v) { page.set("lines", Number(v)) } }
        Item { width: 1; height: 12 }
    }
}
