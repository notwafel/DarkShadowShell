import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick

Item {
    id: page
    property var ctl: Prefs.win

    property string peekKey: ""
    readonly property var loved: ["catppuccin", "rosepine", "tokyonight", "gruvbox", "nord", "everforest", "kanagawa", "dracula"]
    // the picture of a scheme (colors/KEY.jpg); Auto shows what it is made from: your wallpaper
    property string wall: ""
    FileView { path: Quickshell.env("HOME") + "/.cache/hyprquickpaper-current"; watchChanges: true; printErrors: false; onFileChanged: reload(); onLoaded: page.wall = text().trim() }
    function pic(k) { return k === "auto" && wall !== "" ? "file://" + wall.split("/").map(encodeURIComponent).join("/") : Qt.resolvedUrl("colors/" + k + ".jpg").toString() }
    // V9.2.2: dark, light or by the clock (rice-tone)
    property var tone: ({ mode: "dark", light: false, from: "07:00", to: "19:00" })
    readonly property string toneBin: Quickshell.env("HOME") + "/.local/bin/rice-tone"
    FileView { path: Quickshell.env("HOME") + "/.config/rice/tone.json"; watchChanges: true; printErrors: false; onFileChanged: reload()
        onLoaded: { try { page.tone = JSON.parse(text()) } catch (e) { } } }
    function setTone(m) { const n = Object.assign({}, tone); n.mode = m; tone = n; if (m === "dark" || m === "light") M3.light = m === "light"; Quickshell.execDetached([toneBin, m]); ctl.status = I18n.t("Applied") }
    function mins(s) { const p = String(s).split(":"); return Number(p[0]) * 60 + Number(p[1]) }
    function hm(n) { n = Math.round(n); return (n < 600 ? "0" : "") + Math.floor(n / 60) + ":" + (n % 60 < 10 ? "0" : "") + n % 60 }
    function setTimes(a, b) { if (a === b) return; const n = Object.assign({}, tone); n.from = hm(a); n.to = hm(b); tone = n; Quickshell.execDetached([toneBin, "times", n.from, n.to]) }
    // a scheme on the light desktop
    function side(p) { return M3.light ? [M3.mix(p[1], "#ffffff", 0.88), M3.mix(p[1], "#000000", 0.42), M3.mix(p[0], "#000000", 0.2)] : p }
    readonly property var shown: {
        const l = page.ctl.schemes || []
        const k = peekKey.length > 0 ? peekKey : page.ctl.colorMode
        for (let i = 0; i < l.length; i++) if (l[i].key === k) return l[i]
        return l.length > 0 ? l[0] : ({ name: "", preview: [M3.surfaceLow, "#888888", "#eeeeee"] })
    }
    function group(kind) { return (page.ctl.schemes || []).filter(s => s.kind === kind) }

    PageScroll {
        anchors.fill: parent

        Row {
            id: tones
            width: parent.width; spacing: 10
            Repeater {
                model: [{ k: "dark", n: "Dark", d: "Easy on the eyes at night" }, { k: "light", n: "Bright", d: "Paper and daylight, for bright rooms" }, { k: "auto", n: "By the clock", d: "Light by day, dark by night" }, { k: "wall", n: "By the wallpaper", d: "A bright one makes everything light, the terminal too" }]
                delegate: ToneCard {
                    required property var modelData
                    width: (tones.width - 30) / 4
                    k: modelData.k; name: I18n.t(modelData.n); desc: I18n.t(modelData.d)
                    on: (page.tone.mode || "dark") === modelData.k; running: page.visible
                    onPicked: page.setTone(modelData.k)
                }
            }
        }
        SliderRow { visible: page.tone.mode === "auto"; label: I18n.t("The day starts"); desc: I18n.t("From then on everything is light"); from: 0; to: 1425; step: 15; sayer: page.hm
            value: page.mins(page.tone.from || "07:00"); dflt: 420; onCommitted: function(v) { page.setTimes(v, page.mins(page.tone.to || "19:00")) } }
        SliderRow { visible: page.tone.mode === "auto"; label: I18n.t("The night starts"); desc: I18n.t("From then on everything is dark"); from: 0; to: 1425; step: 15; sayer: page.hm
            value: page.mins(page.tone.to || "19:00"); dflt: 1140; onCommitted: function(v) { page.setTimes(page.mins(page.tone.from || "07:00"), v) } }

        // ---------- the scheme you have, or the one under the pointer, big: its picture, and what the parts of the shell look like in it ----------
        Item {
            id: big
            width: parent.width; height: Math.max(230, Math.min(320, width * 0.33))
            readonly property var side: page.side(page.shown.preview)
            readonly property color surf: side[0]
            readonly property color acc: side[1]
            readonly property color txt: side[2]
            readonly property color onAcc: (0.299 * acc.r + 0.587 * acc.g + 0.114 * acc.b) > 0.55 ? "#141416" : "#F6F5F4"
            ClippingRectangle {
                anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * 32 * M3.shapeK; color: big.surf
                // two pictures that take turns, so one melts into the next
                property bool first: true
                property string want: page.pic(page.shown.key || "auto")
                id: frame
                onWantChanged: { first = !first; (first ? p1 : p2).source = want }
                Component.onCompleted: p1.source = want
                component Pic: Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 1100; smooth: true; Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } } }
                Pic { id: p1; opacity: frame.first && status === Image.Ready ? 1 : 0 }
                Pic { id: p2; opacity: !frame.first && status === Image.Ready ? 1 : 0 }
                Rectangle { anchors.fill: parent; gradient: Gradient { orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.rgba(big.surf.r * 0.7, big.surf.g * 0.7, big.surf.b * 0.7, 0.94) } GradientStop { position: 0.42; color: Qt.rgba(big.surf.r * 0.7, big.surf.g * 0.7, big.surf.b * 0.7, 0.62) } GradientStop { position: 0.78; color: "transparent" } } }
            }
            Column {
                x: 32; anchors.verticalCenter: parent.verticalCenter; width: Math.min(parent.width * 0.5, 460); spacing: 10
                T { text: page.peekKey.length > 0 && page.peekKey !== page.ctl.colorMode ? I18n.t("Click to use it") : I18n.t("Your colors"); font.pixelSize: 13; font.weight: Font.DemiBold; color: M3.light ? Qt.darker(big.acc, 1.1) : big.acc }
                T { kind: "title"; width: parent.width; elide: Text.ElideRight; text: page.shown.name; font.pixelSize: 38; font.weight: Font.Bold; color: M3.light ? "#16171a" : "white" }
                // how a button, a switch, a slider and a card look in it
                Row { spacing: 10; topPadding: 4
                    Rectangle { width: bt.implicitWidth + 34; height: 38; radius: M3.sq ? 0 : M3.rk * 19; color: big.acc; Behavior on color { ColorAnimation { duration: 260 } }
                        T { id: bt; anchors.centerIn: parent; text: I18n.t("Button"); font.pixelSize: 13; font.weight: Font.DemiBold; color: big.onAcc } }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 52; height: 32; radius: M3.sq ? 0 : M3.rk * 16; color: big.acc; Behavior on color { ColorAnimation { duration: 260 } }
                        Rectangle { x: 24; y: 4; width: 24; height: 24; radius: M3.sq ? 0 : M3.rk * 12; color: big.onAcc } }
                    Blob { width: 38; height: 38; kind: Prefs.accentShape; color: big.acc; Icon { anchors.centerIn: parent; name: "music_note"; glyph: "\uf001"; size: 19; color: big.onAcc } }
                }
                Item { width: Math.min(parent.width, 300); height: 18
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * 0.62 - 5; height: 14; radius: M3.sq ? 0 : M3.rk * 7; color: big.acc; Behavior on color { ColorAnimation { duration: 260 } } }
                    Rectangle { x: parent.width * 0.62; width: 4; height: 18; radius: 2; color: big.acc }
                    Rectangle { x: parent.width * 0.62 + 9; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x; height: 14; radius: M3.sq ? 0 : M3.rk * 7; color: Qt.rgba(big.acc.r, big.acc.g, big.acc.b, 0.3) } }
            }
        }

        component Tiles: Grid {
            id: tl
            property var list: []
            width: parent ? parent.width : 0
            spacing: 12
            columns: Math.max(2, Math.floor((width + spacing) / 176))
            Repeater {
                model: tl.list
                delegate: SchemeTile { required property var modelData; width: (tl.width - (tl.columns - 1) * tl.spacing) / tl.columns; scheme: modelData; picture: page.pic(modelData.key); selected: page.ctl.colorMode === modelData.key
                    onPicked: function(k) { page.ctl.setColorMode(k) }
                    onPeek: function(k, on) { if (on) page.peekKey = k; else if (page.peekKey === k) page.peekKey = "" } }
            }
        }

        SectionTitle { text: I18n.t("Dynamic"); sub: I18n.t("Taken from your wallpaper, they change with it.") }
        Tiles { list: page.group("dynamic") }

        SectionTitle { text: I18n.t("Colors"); sub: I18n.t("Fixed palettes, the same on every wallpaper.") }
        Tiles { list: page.group("color").filter(s => page.loved.indexOf(s.key) < 0) }

        SectionTitle { text: I18n.t("Palettes people love"); sub: I18n.t("Known from editors and terminals, made into colors for everything.") }
        Tiles { list: page.group("color").filter(s => page.loved.indexOf(s.key) >= 0) }

        SectionTitle { text: I18n.t("Monochrome"); sub: I18n.t("Black, white and quiet greys.") }
        Tiles { list: page.group("mono") }
    }
}
