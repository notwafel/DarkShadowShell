import Quickshell
import Quickshell.Io
import QtQuick

// Settings > Wallpaper: the wallpaper you have, the colors it gives the shell, and all your wallpapers to pick from.
// Live (video) wallpapers and the folders they come from (yours, Waypaper's): rice-walls.
Item {
    id: page
    // V10
    readonly property string shopBin: Quickshell.env("HOME") + "/.local/bin/rice-workshop"
    property var shop: ({ steam: true, engine: false, player: false, scenes: true, items: [] })
    Process { command: [page.shopBin, "list"]; running: page.part === "live"; stdout: StdioCollector { onStreamFinished: { try { page.shop = JSON.parse(text) } catch (e) { } } } }
    property var every: ({})
    FileView { path: Quickshell.env("HOME") + "/.config/rice/wallpapers.json"; watchChanges: true; printErrors: false; onFileChanged: reload(); onLoaded: { try { page.every = JSON.parse(text()).every || {} } catch (e) { } } }
    function ev(k, v) { const n = Object.assign({}, every); n[k] = v; every = n; Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-walls", "every", k === "on" ? (v ? "on" : "off") : String(v)]) }
    property var ctl: Prefs.win
    // V9.2.7: this file is several pages (Settings > Wallpaper and what is under it): the window says which part it wants, and only
    // that one is made
    property string part: "pics"
    component Part: Loader { property string of: ""; active: page.part === of; visible: active; width: parent ? parent.width : 0 }
    readonly property var lives: (w.walls || []).filter(function(x) { return x.live === true })
    property var w: ({ dir: "", current: "", still: "", walls: [] })
    property var st: ({ dirs: [], folders: [], waypaper: true, waypaper_found: false, waypaper_hook: false,
                        live: { sound: false, now: "" }, have: {} })
    Process {
        id: stProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-walls\" state 2>/dev/null"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { page.st = JSON.parse(text) } catch (e) { } } }
    }
    Process {
        id: rw
        property string msg: ""
        onExited: function(code) { if (page.ctl) page.ctl.status = code === 0 ? rw.msg : I18n.t("That did not work"); stProc.running = true; wallsProc.running = true }
    }
    // rice-walls ARGS, then everything is read again
    function walls(args, msg) {
        if (rw.running) return
        rw.msg = msg || ""
        rw.command = ["bash", "-c", "\"$HOME/.local/bin/rice-walls\" \"$@\"", "_"].concat(args)
        rw.running = true
    }
    // the folder picker (zenity), then the folder is added
    Process {
        id: pick
        stdout: StdioCollector { onStreamFinished: { const d = text.trim(); if (d) page.walls(["folder", "add", d], I18n.t("Folder added")) } }
    }
    function home(p) { return (p || "").replace(Quickshell.env("HOME"), "~") }
    readonly property bool liveOn: (st.live && st.live.now) ? true : false
    Process {
        id: wallsProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-walls\" list 2>/dev/null"]
        running: true
        stdout: StdioCollector { onStreamFinished: { if (text === page.wText) return; try { page.w = JSON.parse(text); page.wText = text } catch (e) { } } }
    }
    property string wText: ""
    Timer { id: again; interval: 2500; onTriggered: wallsProc.running = true }
    // V8.50: 60 at a time (a folder with a thousand pictures took gigabytes), and previews that are still being made are
    // looked for again
    property int cap: 60
    readonly property bool missing: (w.walls || []).slice(0, cap).some(function(x) { return !x.thumb })
    Timer { interval: 3000; repeat: true; running: page.visible && page.missing; onTriggered: if (!wallsProc.running) wallsProc.running = true }
    onVisibleChanged: if (visible) { wallsProc.running = true; stProc.running = true }
    // V9.5.0: two screens or more: which one the next wallpaper is for ("" = all of them)
    readonly property var screens: w.screens || []
    property string target: ""
    property bool aimed: false
    onScreensChanged: {
        const l = screens
        if (!aimed && l.length > 0) { aimed = true; const m = l.find(function(x) { return x.main }); if (m && l.some(function(x) { return x.own })) target = m.name }
        if (target !== "" && !l.some(function(x) { return x.name === target })) target = ""
    }
    // the one that is marked in the list
    readonly property string mine: {
        if (target === "") return screens.some(function(x) { return x.own }) ? "" : (w.current || "")
        const s = screens.find(function(x) { return x.name === target }); return s ? s.current : ""
    }
    function thumbOf(p) { const x = (w.walls || []).find(function(y) { return y.path === p }), f = x && x.thumb ? x.thumb : (/\.(png|jpe?g|webp)$/i.test(p) ? p : ""); return f ? "file://" + f.split("/").map(encodeURIComponent).join("/") : "" }
    function setWall(p) {
        const n = Object.assign({}, w); wText = ""
        const many = screens.length > 1
        if (many) n.screens = screens.map(function(x) { return page.target === "" ? Object.assign({}, x, { current: p, own: false }) : x.name === page.target ? Object.assign({}, x, { current: p, own: !x.main }) : Object.assign({}, x, { own: !x.main }) })
        const main = many && target !== "" ? screens.find(function(x) { return x.main }) : null
        if (!main || main.name === target) n.current = p
        w = n
        Quickshell.execDetached(many ? [Quickshell.env("HOME") + "/.local/bin/rice-walls", "set", p, "--on", target === "" ? "all" : target]
            : ["bash", "-c", "\"$HOME/.local/bin/rice-dashboard\" wall \"$1\"", "_", p])
        page.ctl.status = main && main.name !== target ? I18n.t("Wallpaper set on ") + target : I18n.t("Wallpaper set, colors follow in a moment")
        again.restart()
        stAgain.restart()
    }
    readonly property string over: (st.over || {}).style || "off"
    readonly property real overAmount: (st.over || {}).amount === undefined ? 60 : Number(st.over.amount)
    function setOver(o) { const n = Object.assign({}, st); n.over = Object.assign({}, st.over || {}, o); st = n }
    Timer { id: stAgain; interval: 3000; onTriggered: stProc.running = true }
    function randomWall() { const l = (w.walls || []).filter(function(x) { return !x.live }); if (l.length) setWall(l[Math.floor(Math.random() * l.length)].path) }
    function themeName() {
        const l = page.ctl ? page.ctl.schemes || [] : []
        for (let i = 0; i < l.length; i++) if (l[i].key === page.ctl.colorMode) return l[i].name
        return page.ctl ? page.ctl.colorMode : ""
    }

    // the pictures as a wall; a click sets one
    component Walls: Grid {
        id: grid
        property var list: []
        width: parent ? parent.width : 0
        columns: width > 760 ? 4 : 3
        spacing: 10
        Repeater {
            // V9.6.1 (#89): numbers, not the wallpapers themselves: every new preview made all sixty of them again, every three seconds,
            // and with thousands of pictures Settings stood still most of the time
            model: Math.min(grid.list.length, page.cap)
            delegate: Item {
                id: wt
                required property int index
                readonly property var modelData: grid.list[index] || ({ path: "", thumb: "", live: false })
                readonly property bool on: page.mine === modelData.path
                width: (grid.width - (grid.columns - 1) * 10) / grid.columns
                height: width * 0.62
                Rectangle {
                    anchors.fill: parent
                    radius: M3.sq ? 0 : M3.rk * (wm.pressed ? M3.rS : M3.rL)
                    color: M3.surfaceHigh
                    border.width: wt.on ? 3 : 0
                    border.color: M3.primary
                    Behavior on radius { NumberAnimation { duration: M3.d(180) } }
                }
                RoundImage {
                    anchors.fill: parent
                    anchors.margins: wt.on ? 6 : 0
                    cornerRadius: wt.on ? M3.rM : M3.rL
                    res: 480
                    source: modelData.thumb ? "file://" + modelData.thumb : ""
                    scale: wm.containsMouse && !wt.on ? 1.03 : 1
                    Behavior on scale { NumberAnimation { duration: M3.d(220); easing.type: Easing.OutCubic } }
                    Behavior on anchors.margins { NumberAnimation { duration: M3.d(220); easing.type: M3.springy; easing.overshoot: 1.6 * Prefs.bounce } }
                }
                Rectangle {
                    visible: wt.on
                    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 12
                    width: 26; height: 26; radius: M3.sq ? 0 : M3.rk * (13); color: M3.primary
                    Icon { anchors.centerIn: parent; name: "check"; glyph: ""; size: 15; color: M3.inkPrimary }
                }
                Icon { visible: modelData.live && !modelData.thumb; anchors.centerIn: parent; name: "movie"; glyph: ""; size: 28; color: M3.inkDim }
                Rectangle {
                    visible: modelData.live === true
                    anchors.left: parent.left; anchors.top: parent.top; anchors.margins: 12
                    width: lvt.implicitWidth + 28; height: 22; radius: M3.sq ? 0 : M3.rk * (11); color: Qt.rgba(0, 0, 0, 0.6)
                    Rectangle { x: 9; anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: M3.sq ? 0 : M3.rk * (3.5); color: "#ff5a5a" }
                    T { id: lvt; x: 21; anchors.verticalCenter: parent.verticalCenter; text: "LIVE"; font.pixelSize: 10; font.weight: Font.Bold; color: "#ffffff" }
                }
                MouseArea { id: wm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.setWall(modelData.path) }
            }
        }
        }

    PageScroll {
        anchors.fill: parent

        Part { of: "pics"; sourceComponent: Component { FoldColumn { foldId: "wall-" + page.part
                // ---------- what you have now ----------
                Rectangle {
                    id: now
                    width: parent.width
                    height: Math.max(230, Math.min(300, width * 0.32))
                    radius: M3.sq ? 0 : M3.rk * (M3.rXL)
                    color: M3.card
                    Rectangle {
                        id: frame
                        x: 12; y: 12
                        width: Math.min(parent.width * 0.56, (parent.height - 24) * 16 / 9)
                        height: parent.height - 24
                        radius: M3.sq ? 0 : M3.rk * (M3.rL)
                        color: M3.surfaceHigh
                        RoundImage {
                            anchors.fill: parent
                            cornerRadius: M3.rL
                            fallback: ""
                            res: 1280
                            source: (page.w.still || page.w.current) ? "file://" + (page.liveOn ? page.w.still : (page.w.current || page.w.still)) : ""
                        }
                        Rectangle {
                            anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 10
                            width: nt.implicitWidth + 20; height: 26; radius: M3.sq ? 0 : M3.rk * (13)
                            color: Qt.rgba(0, 0, 0, 0.55)
                            visible: page.w.current !== ""
                            T { id: nt; anchors.centerIn: parent; text: (page.w.current || "").split("/").pop(); font.pixelSize: 11; color: "#ffffff"
                                width: Math.min(implicitWidth, frame.width - 40); elide: Text.ElideMiddle }
                        }
                    }
                    Column {
                        x: frame.x + frame.width + 20
                        y: 18
                        width: parent.width - x - 18
                        spacing: 10
                        T { text: I18n.t("COLORS FROM YOUR WALLPAPER"); font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 1.1; color: M3.primary }
                        Flow {
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: [M3.primary, M3.tertiary, M3.primaryContainer, M3.secondaryContainer, M3.surfaceHighest, M3.surfaceHigh, M3.surfaceC, M3.inkPrimaryC]
                                delegate: Rectangle { width: 30; height: 30; radius: M3.sq ? 0 : M3.rk * (15); color: modelData; border.width: 1; border.color: M3.alpha("#ffffff", 0.08) }
                            }
                        }
                        Rectangle {
                            width: tn.implicitWidth + 26; height: 30; radius: M3.sq ? 0 : M3.rk * (15); color: M3.secondaryContainer
                            T { id: tn; anchors.centerIn: parent; text: I18n.t("Theme · ") + page.themeName(); font.pixelSize: 12; color: M3.inkSecondaryC }
                        }
                        Flow {
                            width: parent.width
                            spacing: 8
                            Btn { text: I18n.t("Surprise me"); sym: "shuffle"; icon: ""; primary: true; onClicked: page.randomWall() }
                            Btn { text: I18n.t("Theme"); sym: "palette"; icon: ""; onClicked: page.ctl.page = 8 }
                            Btn { text: I18n.t("Folder"); sym: "folder_open"; icon: ""; onClicked: if (page.w.dir) Quickshell.execDetached(["xdg-open", page.w.dir]) }
                        }
                    }
                    // a live wallpaper plays now
                    Rectangle {
                        visible: page.liveOn
                        x: frame.x + 10; y: frame.y + 10
                        width: lvn.implicitWidth + 30; height: 26; radius: M3.sq ? 0 : M3.rk * (13); color: Qt.rgba(0, 0, 0, 0.6)
                        Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: M3.sq ? 0 : M3.rk * (4); color: "#ff5a5a" }
                        T { id: lvn; x: 23; anchors.verticalCenter: parent.verticalCenter; text: "LIVE"; font.pixelSize: 11; font.weight: Font.Bold; color: "#ffffff" }
                    }
                }
                // ---------- your screens ----------
                SectionTitle { visible: page.screens.length > 1; topPadding: 14; sym: "monitor"; text: I18n.t("Your screens"); sub: I18n.t("Choose where the next wallpaper goes. The colors come from the main screen.") }
                Flow {
                    visible: page.screens.length > 1
                    width: parent.width; spacing: 10
                    ScreenTile { name: I18n.t("All screens"); what: I18n.t("The same on each"); on: page.target === ""
                        pics: page.screens.slice(0, 2).reverse().map(function(x) { return page.thumbOf(x.current) }); onPicked: page.target = "" }
                    Repeater { model: page.screens
                        ScreenTile { required property var modelData; name: modelData.label || modelData.name; what: modelData.main ? I18n.t("Main screen") : modelData.own ? I18n.t("Its own wallpaper") : I18n.t("Like the main screen")
                            on: page.target === modelData.name; pics: [page.thumbOf(modelData.current)]; onPicked: page.target = modelData.name } }
                }
                // ---------- what moves over it ----------
                SectionTitle { topPadding: 14; sym: "rainy"; text: I18n.t("Over your wallpaper"); sub: I18n.t("Rain, snow or shooting stars on the empty desktop. Off, it costs nothing.") }
                Grid {
                    id: skyG
                    width: parent.width; spacing: 8
                    columns: width > 860 ? 8 : 4
                    Repeater {
                        model: [["off", "Nothing", "block"], ["stars", "Shooting stars", "auto_awesome"], ["rain", "Rain", "rainy"], ["storm", "Storm", "thunderstorm"], ["snow", "Snow", "ac_unit"], ["petals", "Petals", "local_florist"], ["fireflies", "Fireflies", "flare"], ["fireworks", "Fireworks", "celebration"]]
                        delegate: SkyTile {
                            required property var modelData
                            width: (skyG.width - (skyG.columns - 1) * skyG.spacing) / skyG.columns
                            kind: modelData[0]; name: I18n.t(modelData[1]); sym: modelData[2]
                            pic: page.thumbOf(page.w.still || page.w.current || "")
                            amount: page.overAmount / 100
                            on: page.over === modelData[0]
                            onPicked: { page.setOver({ style: modelData[0] }); page.walls(["over", modelData[0]], modelData[0] === "off" ? I18n.t("Nothing moves over it") : I18n.t(modelData[1])) }
                        }
                    }
                }
                SliderRow {
                    visible: page.over !== "off"
                    label: I18n.t("How much"); desc: I18n.t("It rests while windows cover the desktop")
                    from: 0; to: 100; step: 5; unit: "%"; dflt: 60; value: page.overAmount
                    onCommitted: function(x) { page.setOver({ amount: x }); page.walls(["over", "amount", String(Math.round(x))], I18n.t("Saved")) }
                }
                // ---------- all wallpapers ----------
                SectionTitle { topPadding: 14; sym: "grid_view"
                    text: I18n.t("All of them")
                    sub: page.w.dir ? (page.w.walls.length + " " + I18n.t("in") + " " + ((page.w.dirs || []).length > 1 ? (page.w.dirs.length + " " + I18n.t("folders")) : page.home(page.w.dir)) + ". " + I18n.t("Click one to use it.")) : I18n.t("No wallpaper folder found (~/Pictures/Wallpapers).")
                }
                Walls { list: page.w.walls || [] }
                Btn { visible: (page.w.walls || []).length > page.cap; anchors.horizontalCenter: parent.horizontalCenter
                    text: I18n.t("Show more"); sym: "expand_more"; onClicked: page.cap += 60 }
        } } }
        Part { of: "live"; sourceComponent: Component { FoldColumn { foldId: "wall-" + page.part
                // ---------- live wallpapers ----------
                T { kind: "reading"; width: parent.width; leftPadding: 6; rightPadding: 6; bottomPadding: 4; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim; text: I18n.t("Put videos (.mp4, .webm, .mkv) in a wallpaper folder: they show LIVE in your wallpapers. Pick one and it plays as your wallpaper; it pauses under full-screen apps.") }
                Rectangle {
                    visible: page.st.have !== undefined && page.st.have.mpvpaper === false
                    width: parent.width; height: miss.implicitHeight + 26; radius: M3.sq ? 0 : M3.rk * (M3.rM); color: M3.alpha(M3.tertiary, 0.12)
                    T { id: miss; x: 18; y: 13; width: parent.width - 36; wrapMode: Text.WordWrap; font.pixelSize: 13
                        text: I18n.t("Live wallpapers need mpvpaper (and ffmpeg for the previews). Install them with your package manager (NixOS: pkgs.mpvpaper, pkgs.ffmpeg).") }
                }
                ToggleRow {
                    label: I18n.t("Sound")
                    desc: I18n.t("Live wallpapers play their sound too")
                    checked: page.st.live.sound === true
                    onToggled: function(v) { const n = Object.assign({}, page.st); n.live = Object.assign({}, page.st.live, { sound: v }); page.st = n
                        page.walls(["live", "sound", v ? "on" : "off"], I18n.t("Saved")) }
                }
                SettingRow {
                    visible: page.liveOn
                    label: I18n.t("Playing now")
                    desc: (page.st.live.now || "").split("/").pop()
                    reserved: 200
                    Btn { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                        text: I18n.t("Stop it"); sym: "stop"; icon: ""
                        onClicked: if (page.w.still) page.walls(["set", page.w.still], I18n.t("A still picture of it stays")) }
                }
                // V10: another wallpaper by itself
                SectionTitle { topPadding: 14; sym: "autoplay"; text: I18n.t("Change by itself"); sub: I18n.t("Another wallpaper every so often, with its colors.") }
                ToggleRow { sym: "autoplay"; label: I18n.t("Change by itself"); checked: page.every.on === true; onToggled: function(v) { page.ev("on", v) } }
                SegRow { visible: page.every.on === true; sym: "timer"; label: I18n.t("Every"); options: [{ label: "10 min", value: "10" }, { label: "30 min", value: "30" }, { label: "1 h", value: "60" }, { label: "3 h", value: "180" }, { label: "12 h", value: "720" }]; current: String(page.every.min || 30); onChosen: function(v) { page.ev("min", Number(v)) } }
                SegRow { visible: page.every.on === true; sym: "photo_library"; label: I18n.t("Out of"); options: [{ label: I18n.t("Pictures"), value: "pics" }, { label: I18n.t("Favourites"), value: "favs" }, { label: I18n.t("Live"), value: "live" }]; current: page.every.what || "pics"; onChosen: function(v) { page.ev("what", v) } }
                // V10: Wallpaper Engine's, from Steam (rice-workshop)
                SectionTitle { topPadding: 14; sym: "storefront"; text: I18n.t("Steam Workshop"); sub: I18n.t("Live wallpapers of Wallpaper Engine. You need to own it on Steam.") }
                SettingRow { sym: "storefront"; label: page.shop.items.length > 0 ? I18n.t("%1 from the Workshop on this computer").replace("%1", page.shop.items.length) : !page.shop.steam ? I18n.t("Steam is not on this computer") : I18n.t("Nothing from the Workshop yet"); desc: I18n.t("Subscribe in Steam, and they are in the menu (Super + W, Workshop)"); reserved: 330
                    Row { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                        Btn { text: I18n.t("The menu"); sym: "wallpaper"; onClicked: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-dashboard", "wallpaper"]) }
                        Btn { text: I18n.t("Open the Workshop"); sym: "open_in_new"; onClicked: Quickshell.execDetached([page.shopBin, "open"]) } } }
                ToggleRow { sym: "deployed_code"; label: I18n.t("Show scenes too"); desc: page.shop.player ? I18n.t("linux-wallpaperengine is here: scenes and pages play") : I18n.t("Videos just work. Scenes need the program linux-wallpaperengine (Arch: AUR)"); checked: page.shop.scenes !== false
                    onToggled: function(v) { const n = Object.assign({}, page.shop); n.scenes = v; page.shop = n; Quickshell.execDetached([page.shopBin, "scenes", v ? "on" : "off"]) } }
                SectionTitle { visible: page.lives.length > 0; text: I18n.t("Your videos"); sym: "movie"; sub: I18n.t("Click one and it plays as your wallpaper") }
                Walls { list: page.lives }
                Btn { visible: page.lives.length > page.cap; anchors.horizontalCenter: parent.horizontalCenter
                    text: I18n.t("Show more"); sym: "expand_more"; onClicked: page.cap += 60 }
                Rectangle { visible: page.w.dir !== "" && page.lives.length === 0; width: parent.width; height: 120; radius: M3.sq ? 0 : M3.rk * M3.rL; color: M3.card
                    Icon { x: 28; anchors.verticalCenter: parent.verticalCenter; name: "movie"; glyph: "\uf03d"; size: 34; color: M3.inkDim }
                    T { x: 84; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 180; wrapMode: Text.WordWrap; font.pixelSize: 14; text: I18n.t("No videos yet. Put one into a wallpaper folder and it is here.") }
                    Btn { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("Folder"); sym: "folder_open"; icon: "\uf07c"; onClicked: Quickshell.execDetached(["xdg-open", page.w.dir]) } }
        } } }
        Part { of: "folders"; sourceComponent: Component { FoldColumn { foldId: "wall-" + page.part
                // ---------- folders ----------
                T { kind: "reading"; width: parent.width; leftPadding: 6; rightPadding: 6; bottomPadding: 4; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim; text: I18n.t("Every picture and video in these folders (and one level of folders in them) is in the list.") }
                Repeater {
                    model: page.st.dirs || []
                    delegate: SettingRow {
                        label: page.home(modelData.path)
                        desc: modelData.from === "waypaper" ? I18n.t("From Waypaper") : (modelData.from === "default" ? I18n.t("The default folder") : I18n.t("Added by you"))
                        reserved: 230
                        Row {
                            anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            Btn { text: I18n.t("Open"); sym: "folder_open"; icon: ""; variant: "text"; onClicked: Quickshell.execDetached(["xdg-open", modelData.path]) }
                            Btn { visible: modelData.from === "yours"; text: I18n.t("Remove"); sym: "close"; icon: ""
                                onClicked: page.walls(["folder", "remove", modelData.path], I18n.t("Folder removed")) }
                        }
                    }
                }
                SettingRow {
                    label: I18n.t("Add a folder")
                    desc: I18n.t("Type its path and press Enter, or choose it")
                    reserved: 430
                    Row {
                        anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Field { id: addF; width: 270; placeholder: "~/Pictures/Walls"
                            onAccepted: { const d = text.trim().replace(/^~/, Quickshell.env("HOME")); if (d) { page.walls(["folder", "add", d], I18n.t("Folder added")); text = "" } } }
                        Btn { text: I18n.t("Choose"); sym: "create_new_folder"; icon: ""
                            onClicked: { pick.command = ["bash", "-c", "zenity --file-selection --directory --title=\"$1\" 2>/dev/null || kdialog --getexistingdirectory ~ 2>/dev/null", "_", I18n.t("Wallpaper folder")]; pick.running = true } }
                    }
                }
                ToggleRow {
                    visible: page.st.waypaper_found === true
                    label: I18n.t("Waypaper's folder")
                    desc: I18n.t("The wallpapers you have in Waypaper are in this list too")
                    checked: page.st.waypaper !== false
                    onToggled: function(v) { page.walls(["waypaper", v ? "on" : "off"], I18n.t("Saved")) }
                }
                ToggleRow {
                    visible: page.st.waypaper_found === true
                    label: I18n.t("Colors follow Waypaper")
                    desc: I18n.t("When you pick a wallpaper in the Waypaper app, the shell takes its colors too")
                    checked: page.st.waypaper_hook === true
                    onToggled: function(v) { page.walls(["waypaper-hook", v ? "on" : "off"], I18n.t("Saved")) }
                }
        } } }
        Part { of: "change"; sourceComponent: Component { FoldColumn { foldId: "wall-" + page.part
                // ---------- animation: how a new wallpaper comes in ----------
                T { kind: "reading"; width: parent.width; leftPadding: 6; rightPadding: 6; bottomPadding: 4; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim; text: I18n.t("How a new wallpaper comes in. Point at one to see it; many start where your pointer is (Hyprland; niri: the middle).") }
                Grid {
                    id: tg
                    width: parent.width
                    columns: Math.max(2, Math.floor(width / 172))
                    spacing: 8
                    readonly property var pics: {
                        const l = (page.w.walls || []).filter(function(x) { return x.thumb }), n = l.length
                        if (n < 2) return []
                        return [l[Math.floor(n * 0.3)], l[Math.floor(n * 0.3) + Math.max(1, Math.floor(n * 0.12))]].map(function(x) {
                            return "file://" + x.thumb.split("/").map(encodeURIComponent).join("/") })
                    }
                    Repeater {
                        model: [
                            { k: "atom", n: "Atom", f: 5 }, { k: "drops", n: "Drops", f: 3 }, { k: "water", n: "Water", f: 4 },
                            { k: "curtain", n: "Curtain", f: 1 }, { k: "clock", n: "Clock hand", f: 2 }, { k: "blades", n: "Blades", f: 0 },
                            { k: "ink", n: "Ink", f: 6 },
                            { k: "ripple", n: "Ripple", f: 10 }, { k: "wave", n: "Wave", f: 11 }, { k: "wipe", n: "Wipe", f: 12 },
                            { k: "portal", n: "Portal", f: 13 }, { k: "fade", n: "Fade", f: 14 }, { k: "slide", n: "Slide", f: 15 },
                            { k: "pixel", n: "Dissolve", f: 16 }, { k: "random", n: "Surprise me", f: -1, s: "shuffle" },
                            { k: "none", n: "None", f: -1, s: "block" }
                        ]
                        delegate: TransTile {
                            required property var modelData
                            width: (tg.width - (tg.columns - 1) * tg.spacing) / tg.columns
                            name: I18n.t(modelData.n); sym: modelData.s || ""; fx: modelData.f
                            from: tg.pics[0] || ""; to: tg.pics[1] || ""
                            on: ((page.st.transition || {}).style || "ripple") === modelData.k
                            onPicked: {
                                const n = Object.assign({}, page.st); n.transition = Object.assign({}, page.st.transition || {}, { style: modelData.k }); page.st = n
                                page.walls(["transition", modelData.k], I18n.t("Animation: ") + I18n.t(modelData.n))
                            }
                        }
                    }
                }
                SliderRow {
                    visible: ((page.st.transition || {}).style || "ripple") !== "none"
                    label: I18n.t("Animation speed"); desc: I18n.t("Lower is faster")
                    from: 0.4; to: 2.5; step: 0.1; decimals: 1; unit: "×"
                    value: Number((page.st.transition || {}).speed || 1)
                    onCommitted: function(x) { page.walls(["transition", "speed", x.toFixed(1)], I18n.t("Saved")) }
                }
        } } }
        Part { of: "options"; sourceComponent: Component { FoldColumn { foldId: "wall-" + page.part
                // ---------- whether the shell sets the wallpaper at all, and the picker ----------
                T { kind: "reading"; width: parent.width; leftPadding: 6; rightPadding: 6; bottomPadding: 4; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim; text: I18n.t("Use your own wallpaper tool, or turn off the wallpaper picker.") }
                ToggleRow {
                    label: I18n.t("Wallpapers from the shell")
                    desc: page.st.manage === false ? I18n.t("Off: the shell sets no wallpaper (no pictures, no live wallpapers). Your own tool can do it")
                                                   : I18n.t("On: the shell sets your wallpaper and takes its colors")
                    checked: page.st.manage !== false
                    onToggled: function(v) { const n = Object.assign({}, page.st); n.manage = v; page.st = n
                        page.walls(["manage", v ? "on" : "off"], v ? I18n.t("Wallpapers on") : I18n.t("Wallpapers off")) }
                }
                ToggleRow {
                    enabled: page.st.manage !== false
                    opacity: enabled ? 1 : 0.5
                    label: I18n.t("Wallpaper picker")
                    desc: I18n.t("SUPER + W and All in the desktop menu open it")
                    checked: page.st.picker !== false && page.st.manage !== false
                    onToggled: function(v) { const n = Object.assign({}, page.st); n.picker = v; page.st = n
                        page.walls(["picker", v ? "on" : "off"], I18n.t("Saved")) }
                }

                ToggleRow {
                    label: I18n.t("Keep the wallpaper at login")
                    desc: I18n.t("Use your last wallpaper. Turn off to pick a random picture when you sign in.")
                    checked: page.st.login_random !== true
                    onToggled: function(v) { const n = Object.assign({}, page.st); n.login_random = !v; page.st = n
                        page.walls(["login-random", v ? "off" : "on"], v ? I18n.t("The wallpaper stays at login") : I18n.t("A new wallpaper at every login")) }
                }
        } } }
    }
}
