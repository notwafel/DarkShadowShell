import Quickshell
import Quickshell.Io
import QtQuick

// V10, the wallpaper menu's gallery: what the wallpaper you look at is, its colors, and what to do with it.
Rectangle {
    id: wi
    required property var picker
    required property var colors
    readonly property var w: picker.shown.length > 0 ? picker.shown[Math.min(picker.sel, picker.shown.length - 1)] : null
    readonly property bool inUse: w !== null && picker.isNow(w)
    readonly property bool fav: w !== null && picker.isFav(w.path)
    visible: w !== null
    height: col.implicitHeight + 40; radius: Look.sq ? 0 : Look.rk * 30; color: Qt.rgba(colors.surface.r, colors.surface.g, colors.surface.b, Math.max(0.9, colors.surface.a))
    Behavior on height { NumberAnimation { duration: Look.ms(240); easing.type: Easing.OutCubic } }
    Frame { }
    MouseArea { anchors.fill: parent }

    // how big the file is: asked when you stay on one
    property string size: ""
    onWChanged: { size = ""; sizeT.restart() }
    Timer { id: sizeT; interval: 260; running: true; onTriggered: if (wi.w && wi.w.path[0] === "/" && !wi.w.path.endsWith("project.json")) { sizeP.command = ["stat", "-Lc", "%s", wi.w.path]; sizeP.running = true } }
    Process { id: sizeP; stdout: StdioCollector { onStreamFinished: { const n = parseInt(text); wi.size = n > 0 ? (n >= 1e9 ? (n / 1e9).toFixed(1) + " GB" : n >= 1e6 ? (n / 1e6).toFixed(1) + " MB" : Math.round(n / 1e3) + " kB") : "" } } }
    // another wallpaper by itself (rice-walls every)
    property var every: ({ on: false, min: 30, what: "pics" })
    FileView { path: Quickshell.env("HOME") + "/.config/rice/wallpapers.json"; watchChanges: true; printErrors: false; onFileChanged: reload()
        onLoaded: { try { wi.every = Object.assign({ on: false, min: 30, what: "pics" }, JSON.parse(text()).every || {}) } catch (e) { } } }
    function ev(k, v) { const n = Object.assign({}, every); n[k] = v; every = n; Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-walls", "every", k === "on" ? (v ? "on" : "off") : String(v)]) }

    readonly property var facts: {
        if (!w) return []
        const o = []
        if (w.shop) { o.push([Tr.t("From"), "Steam Workshop"]); return o }
        if (w.mine) {
            o.push([Tr.t("Kind"), w.mine.type === "video" ? Tr.t("Video") : w.mine.type === "scene" ? Tr.t("Scene") : Tr.t("Web page")])
            if (w.mine.tags.length) o.push([Tr.t("Tags"), w.mine.tags.join(", ")])
            if (size !== "") o.push([Tr.t("File"), size])
            return o
        }
        o.push([Tr.t("Kind"), w.live === true ? Tr.t("Video") : Tr.t("Picture")])
        if (w.w > 0) o.push([Tr.t("Size"), w.w + " × " + w.h])
        if (w.w > 0) { const r = w.w / w.h; let b = "", d = 9; for (const x of [[16, 9], [16, 10], [21, 9], [32, 9], [4, 3], [3, 2], [1, 1], [9, 16]]) if (Math.abs(x[0] / x[1] - r) < d) { d = Math.abs(x[0] / x[1] - r); b = x[0] + ":" + x[1] } if (d < 0.06) o.push([Tr.t("Ratio"), b]) }
        if (size !== "") o.push([Tr.t("File"), size])
        if (!w.net) { const p = w.path.replace(Quickshell.env("HOME"), "~"); o.push([Tr.t("Folder"), p.slice(0, p.lastIndexOf("/"))]) }
        return o
    }

    component Big: Rectangle {
        id: bb
        property string text: ""
        property string icon: ""
        property bool filled: false
        signal hit()
        width: parent.width; height: 48; radius: Look.sq ? 0 : Look.rk * (bm.pressed ? 14 : 24)
        color: filled ? wi.colors.primary : bm.containsMouse ? wi.colors.cardHi : wi.colors.card
        Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
        Behavior on color { ColorAnimation { duration: 180 } }
        Row { anchors.centerIn: parent; spacing: 8
            MIcon { anchors.verticalCenter: parent.verticalCenter; size: 19; name: bb.icon; glyph: ""; color: bb.filled ? wi.colors.inkPrimary : wi.colors.fg }
            Text { anchors.verticalCenter: parent.verticalCenter; text: bb.text; color: bb.filled ? wi.colors.inkPrimary : wi.colors.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold } }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bb.hit() }
    }
    component Small: Rectangle {
        id: sm
        property string text: ""
        property bool on: false
        signal hit()
        width: st.implicitWidth + 20; height: 28; radius: Look.sq ? 0 : Look.rk * (on ? 10 : 14); color: on ? wi.colors.primary : wi.colors.card
        Behavior on radius { NumberAnimation { duration: 180 } }
        Text { id: st; anchors.centerIn: parent; text: sm.text; color: sm.on ? wi.colors.inkPrimary : wi.colors.fg; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sm.hit() }
    }

    Column {
        id: col
        x: 20; y: 20; width: parent.width - 40; spacing: 14
        Text { width: parent.width; text: wi.w ? wi.picker.nice(wi.w) : ""; color: wi.colors.fg; font.family: Fonts.title; font.pixelSize: 24; font.weight: Font.Bold; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight }
        Text { text: (wi.picker.sel + 1) + " / " + wi.picker.shown.length; color: wi.colors.dim; font.family: Fonts.numbers; font.pixelSize: 13 }
        Column { width: parent.width; spacing: 7; visible: wi.facts.length > 0
            Repeater { model: wi.facts
                Item { width: col.width; height: Math.max(17, vT.implicitHeight)
                    Text { text: modelData[0]; color: wi.colors.dim; font.family: Fonts.main; font.pixelSize: 13 }
                    Text { id: vT; anchors.right: parent.right; width: parent.width - 86; horizontalAlignment: Text.AlignRight; elide: Text.ElideMiddle; maximumLineCount: 2; wrapMode: Text.Wrap; text: modelData[1]; color: wi.colors.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium } } } }
        Row { visible: wi.w !== null && !!wi.w.cols && wi.w.cols.length > 0; spacing: -8
            Repeater { model: wi.w && wi.w.cols ? wi.w.cols : []
                Rectangle { width: 38; height: 38; radius: Look.sq ? 0 : Look.rk * 19; color: modelData; border.width: 3; border.color: Qt.rgba(wi.colors.surface.r, wi.colors.surface.g, wi.colors.surface.b, 1) } } }
        Text { visible: wi.w !== null && !!wi.w.mine && !wi.w.mine.ok; width: parent.width; wrapMode: Text.WordWrap; color: wi.colors.dim; font.family: Fonts.main; font.pixelSize: 12
            text: Tr.t("This one is a scene, not a video: it needs the program linux-wallpaperengine") }
        Big { filled: !wi.inUse; icon: wi.w && wi.w.shop ? "open_in_new" : wi.inUse ? "check_circle" : "wallpaper"
            text: wi.w && wi.w.shop ? Tr.t("Subscribe in Steam") : wi.inUse ? Tr.t("In use") : wi.picker.net ? (wi.picker.netKey !== "" ? Tr.t("Fetching ...") + " " + Math.round(wi.picker.netPart * 100) + "%" : Tr.t("Fetch and set")) : wi.picker.many && wi.picker.target !== "" ? Tr.t("Set on") + " " + wi.picker.targetName : Tr.t("Set as wallpaper")
            onHit: if (!wi.inUse) wi.picker.take(wi.w) }
        Big { visible: wi.w !== null && !wi.w.net && !wi.w.shop; filled: false; icon: "star"; text: wi.fav ? Tr.t("A favourite") : Tr.t("Keep in favourites"); onHit: wi.picker.toggleFav(wi.w.path)
            border.width: wi.fav ? 2 : 0; border.color: wi.colors.primary }
        Big { visible: wi.picker.shop && !(wi.w && wi.w.shop); icon: "storefront"; text: Tr.t("Find more"); onHit: wi.picker.shopFind = true }
        // by itself
        Column { width: parent.width; spacing: 9; visible: !wi.picker.net && !wi.picker.shop
            Rectangle { width: parent.width; height: 1; color: wi.colors.line }
            Item { width: parent.width; height: 26
                Text { anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Change by itself"); color: wi.colors.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
                Small { anchors.right: parent.right; text: wi.every.on ? Tr.t("On") : Tr.t("Off"); on: wi.every.on; onHit: { Sfx.play(wi.every.on ? "switch-off" : "switch-on"); wi.ev("on", !wi.every.on) } } }
            Flow { visible: wi.every.on; width: parent.width; spacing: 6
                Repeater { model: [10, 30, 60, 180]; Small { text: modelData < 60 ? modelData + " min" : modelData / 60 + " h"; on: wi.every.min === modelData; onHit: wi.ev("min", modelData) } }
                Repeater { model: [["pics", "Pictures"], ["favs", "Favourites"], ["live", "Live"]]; Small { text: Tr.t(modelData[1]); on: wi.every.what === modelData[0]; onHit: wi.ev("what", modelData[0]) } } }
        }
    }
}
