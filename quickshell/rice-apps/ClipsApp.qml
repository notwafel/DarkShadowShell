import Quickshell
import Quickshell.Io
import QtQuick

// V9.2.5 Clips: your recordings as big pictures. A click opens one in the editor (ClipEdit): keep a part, change the shape,
// the size and the speed, make it small enough to send, or a GIF. rice-clips does the work, the original always stays.
// "The last moments": gpu-screen-recorder keeps the last seconds of your screen in memory, a key writes them down.
Item {
    id: app
    objectName: "app"
    focus: true
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rice-clips"
    readonly property string title: edit.item && edit.active ? "Clips — " + edit.item.clip.name : "Clips"
    property var clips: []
    property string dir: ""
    property bool ffmpeg: true
    property var replay: ({ have: false, on: false, seconds: 30 })
    property bool loading: true
    property string only: "all"          // all, star, gif
    property string want: ""             // open this one when the list is there
    property string mark: ""             // the clip that was just made
    readonly property var shown: {
        const q = find.text.toLowerCase()
        return clips.filter(function(c) { return (only === "all" || (only === "star" ? c.star : c.gif)) && (q === "" || c.name.toLowerCase().indexOf(q) >= 0) })
    }
    readonly property real total: { let s = 0; for (let i = 0; i < clips.length; i++) s += clips[i].mb; return s }

    function start(args) { if (args && args.length > 0) want = args[0]; load() }
    function load() { listP.running = true }
    function run(a, done) { const p = runC.createObject(app, { command: [bin].concat(a), done: done || null }); p.running = true }
    Component {
        id: runC
        Process {
            property var done: null
            property string out: ""
            property string err: ""
            stdout: StdioCollector { onStreamFinished: out = text.trim() }
            stderr: StdioCollector { onStreamFinished: err = text.trim() }
            onExited: function(code) { Qt.callLater(function() { if (done) done(code === 0, out, err); destroy() }) }
        }
    }
    Process {
        id: listP
        command: [app.bin, "list"]
        stdout: StdioCollector { onStreamFinished: {
            app.loading = false
            try { const j = JSON.parse(text); app.clips = j.clips; app.dir = j.dir; app.ffmpeg = j.ffmpeg; app.replay = j.replay } catch (e) { return }
            if (app.want !== "") { const c = app.clips.find(function(x) { return x.path === app.want }); app.want = ""; if (c) app.open(c) }
        } }
    }
    function mb(v) { return v >= 1000 ? (v / 1000).toFixed(1) + " GB" : (v < 10 ? v.toFixed(1) : Math.round(v)) + " MB" }
    function open(c) {
        if (c.gif) { Sys.open(c.path); return }
        edit.active = true
        edit.setSource("ClipEdit.qml", { clip: c, app: app })
        edit.forceActiveFocus()
    }
    function back() { edit.setSource(""); edit.active = false; load(); app.forceActiveFocus() }
    function copy(p) { run(["copy", p]); Ui.snack("Copied: paste it into a chat, a mail or a folder") }
    function star(c) { run(["star", c.path], function() { app.load() }) }
    function rename(c) {
        Ui.ask({ title: "A new name", field: c.name, ok: "Rename", onOk: function(v) {
            app.run(["rename", c.path, v], function(ok, out, err) { if (!ok) Ui.snack(err.replace("ERROR ", "") || "It did not work"); app.load() }) } })
    }
    function trash(c) { run(["trash", c.path], function(ok) { Ui.snack(ok ? "In the trash" : "It did not work"); app.load() }) }
    function menu(c, src, mx, my) {
        Ui.menu([c.gif ? null : { icon: "content_cut", text: "Trim, resize, GIF", act: function() { app.open(c) } },
                 { icon: "play_arrow", text: "Play", act: function() { Sys.open(c.path) } },
                 { icon: "content_copy", text: "Copy it, to send it", act: function() { app.copy(c.path) } },
                 { icon: "star", text: c.star ? "Take the star away" : "Star", act: function() { app.star(c) } },
                 { icon: "edit", text: "Rename", act: function() { app.rename(c) } },
                 { icon: "folder", text: "Show in Files", act: function() { Sys.app("files", [app.dir]) } },
                 { sep: true },
                 { icon: "delete", text: "To the trash", danger: true, act: function() { app.trash(c) } }], src, mx, my)
    }
    function setReplay(a) { run(["replay"].concat(a), function(ok, out, err) { if (!ok) Ui.snack(err || "It did not start"); app.load() }) }

    Keys.onPressed: function(e) {
        if (edit.active) return
        if (e.key === Qt.Key_F5) { load(); e.accepted = true }
        else if (e.key === Qt.Key_F && (e.modifiers & Qt.ControlModifier)) { find.forceActiveFocus(); e.accepted = true }
    }

    // ---------------------------------------------------------------- the library
    Flickable {
        id: flick
        anchors.fill: parent
        visible: !edit.active
        contentHeight: page.height + 40
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        SmoothWheel { flick: flick }
        Column {
            id: page
            x: 24; y: 20
            width: flick.width - 48
            spacing: 18

            // ---- the head, with your shapes floating in it
            Rectangle {
                id: hero
                width: parent.width; height: 172
                radius: Theme.sq ? 0 : Theme.rk * Theme.rXL
                color: Theme.surfaceC
                clip: true
                Floats { anchors.fill: parent; on: flick.visible && flick.contentY < 200 }
                Row {
                    x: 28; anchors.verticalCenter: parent.verticalCenter
                    spacing: 20
                    Item {
                        width: 84; height: 84; anchors.verticalCenter: parent.verticalCenter
                        Shape { anchors.fill: parent; kind: "clover8"; color: Theme.primary
                            NumberAnimation on rotation { from: 0; to: 360; duration: 60000; loops: Animation.Infinite; running: flick.visible } }
                        Ic { anchors.centerIn: parent; name: "movie_edit"; size: 38; color: Theme.inkPrimary }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        T { text: "Clips"; role: "display" }
                        T { text: app.clips.length === 0 ? "Your recordings come here" : app.clips.length + (app.clips.length === 1 ? " recording" : " recordings") + "  ·  " + app.mb(app.total)
                            color: Theme.inkVar }
                    }
                }
                // the last moments
                Rectangle {
                    anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    visible: hero.width > 760
                    width: 372; height: 132
                    radius: Theme.sq ? 0 : Theme.rk * Theme.rL
                    color: Theme.alpha(Theme.surfaceHighest, 0.86)
                    Row {
                        x: 16; y: 14; spacing: 10
                        Rectangle { width: 10; height: 10; radius: 5; anchors.verticalCenter: parent.verticalCenter; color: app.replay.on ? Theme.error : Theme.outline
                            SequentialAnimation on opacity { running: app.replay.on && flick.visible; loops: Animation.Infinite; alwaysRunToEnd: true
                                NumberAnimation { to: 0.3; duration: 800 } NumberAnimation { to: 1; duration: 800 } } }
                        T { text: "The last moments"; role: "title" }
                    }
                    T { x: 16; y: 40; width: parent.width - 32; role: "small"; color: Theme.inkVar; wrapMode: Text.WordWrap; maximumLineCount: 2
                        text: !app.replay.have ? "Something great just happened? This keeps the end of your screen. It needs gpu-screen-recorder."
                              : (app.replay.on ? "SUPER + SHIFT + X saves the last " + app.replay.seconds + " seconds of your screen." : "Keeps the end of your screen in memory. A key saves it, after it happened.") }
                    Row {
                        x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 14
                        spacing: 8
                        visible: app.replay.have
                        Btn { height: 36; kind: app.replay.on ? "tonal" : "filled"; text: app.replay.on ? "Turn off" : "Turn on"; onClicked: app.setReplay([app.replay.on ? "off" : "on"]) }
                        Seg { value: String(app.replay.seconds); options: [{ key: "30", text: "30 s" }, { key: "60", text: "1 min" }, { key: "120", text: "2 min" }]
                            visible: !app.replay.on; onPicked: function(k) { app.replay = Object.assign({}, app.replay, { seconds: Number(k) }); app.setReplay(["length", k]) } }
                        Btn { height: 36; visible: app.replay.on; icon: "save"; text: "Save now"; onClicked: app.run(["replay", "save"], function(ok, o, e) { if (!ok) Ui.snack(e || "It did not work"); app.load() }) }
                    }
                    Btn { x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 14; height: 36; visible: !app.replay.have; kind: "tonal"; icon: "content_copy"; text: "Copy the command"
                        onClicked: { Quickshell.clipboardText = "sudo pacman -S gpu-screen-recorder"; Ui.snack("Copied: sudo pacman -S gpu-screen-recorder") } }
                }
            }

            // ---- which ones
            Item {
                width: parent.width; height: 40
                visible: app.clips.length > 0
                Row {
                    spacing: 8; anchors.verticalCenter: parent.verticalCenter
                    Chip { text: "All"; on: app.only === "all"; onClicked: app.only = "all" }
                    Chip { text: "Starred"; icon: "star"; on: app.only === "star"; onClicked: app.only = "star" }
                    Chip { text: "GIFs"; icon: "gif_box"; on: app.only === "gif"; onClicked: app.only = "gif" }
                }
                Rectangle {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(260, parent.width - 300); height: 40; radius: Theme.sq ? 0 : Theme.rk * 20
                    color: Theme.surfaceC
                    border.width: find.activeFocus ? 2 : 0; border.color: Theme.primary
                    Ic { x: 14; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 20; color: Theme.inkVar }
                    TextInput { id: find; x: 42; width: parent.width - 56; anchors.verticalCenter: parent.verticalCenter; clip: true
                        color: Theme.ink; font.family: Theme.font; font.pixelSize: 14; selectionColor: Theme.primary; selectedTextColor: Theme.inkPrimary
                        Keys.onEscapePressed: { text = ""; app.forceActiveFocus() }
                        T { visible: find.text === ""; text: "Search"; color: Theme.inkVar; anchors.verticalCenter: parent.verticalCenter } }
                }
            }

            // ---- the clips
            Grid {
                id: grid
                width: parent.width
                columns: Math.max(1, Math.floor((width + 16) / 300))
                spacing: 16
                readonly property real cw: (width - (columns - 1) * 16) / columns
                Repeater {
                    model: app.shown
                    Rectangle {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property bool hot: cm.containsMouse || more.hov || st.hov
                        width: grid.cw; height: width * 9 / 16 + 62
                        radius: Theme.sq ? 0 : Theme.rk * Theme.rL
                        color: hot ? Theme.surfaceHigh : Theme.surfaceC
                        border.width: app.mark === modelData.path ? 2 : 0; border.color: Theme.primary
                        Behavior on color { ColorAnimation { duration: 160 } }
                        scale: cm.pressed ? 0.98 : 1
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        Rectangle { x: 6; y: 6; width: parent.width - 12; height: width * 9 / 16 - 4; radius: Theme.sq ? 0 : Theme.rk * Theme.rM; color: Theme.surfaceHighest
                            Ic { anchors.centerIn: parent; name: "movie"; size: 34; color: Theme.outline }
                            Pic { anchors.fill: parent; radius: parent.radius; res: 480; source: Theme.url(card.modelData.thumb) }
                            Shape { anchors.centerIn: parent; width: 58; height: 58; kind: "cookie"; color: Theme.primary; visible: opacity > 0.01
                                opacity: card.hot ? 1 : 0; scale: card.hot ? 1 : 0.6; rotation: card.hot ? 0 : -60
                                Behavior on opacity { NumberAnimation { duration: 160 } }
                                Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                                Behavior on rotation { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                                Ic { anchors.centerIn: parent; rotation: -parent.rotation; name: card.modelData.gif ? "play_arrow" : "content_cut"; size: 26; color: Theme.inkPrimary } }
                            Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 8; height: 24; width: len.implicitWidth + 16
                                radius: Theme.sq ? 0 : Theme.rk * 12; color: Qt.rgba(0, 0, 0, 0.62)
                                T { id: len; anchors.centerIn: parent; role: "small"; color: "white"; text: card.modelData.gif ? "GIF" : Theme.clock(Math.round(card.modelData.sec)) } }
                        }
                        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton; cursorShape: Qt.PointingHandCursor
                            onClicked: function(m) { if (m.button === Qt.RightButton) app.menu(card.modelData, card, m.x, m.y); else app.open(card.modelData) } }
                        T { x: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 30; width: parent.width - 100; text: card.modelData.name; role: "label" }
                        T { x: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 11; width: parent.width - 100; role: "small"; color: Theme.inkVar
                            text: Theme.when(card.modelData.when * 1000) + "  ·  " + app.mb(card.modelData.mb) + (card.modelData.h ? "  ·  " + card.modelData.h + "p" : "") }
                        Row {
                            anchors.right: parent.right; anchors.rightMargin: 8; anchors.bottom: parent.bottom; anchors.bottomMargin: 9
                            IconBtn { id: st; property bool hov: sh.hovered; HoverHandler { id: sh } icon: "star"; iconSize: 20; ink: card.modelData.star ? Theme.tertiary : Theme.outline; onClicked: app.star(card.modelData) }
                            IconBtn { id: more; property bool hov: mh.hovered; HoverHandler { id: mh } icon: "more_vert"; iconSize: 20; onClicked: app.menu(card.modelData, more) }
                        }
                    }
                }
            }
            // ---- nothing here
            Column {
                width: parent.width; spacing: 10; topPadding: 50
                visible: !app.loading && app.shown.length === 0
                Item { width: 96; height: 96; anchors.horizontalCenter: parent.horizontalCenter
                    Shape { anchors.fill: parent; kind: "cookie7"; color: Theme.secondaryContainer }
                    Ic { anchors.centerIn: parent; name: app.clips.length ? "search_off" : "videocam"; size: 40; color: Theme.inkSecondaryC } }
                T { anchors.horizontalCenter: parent.horizontalCenter; role: "title"; text: app.clips.length ? "Nothing like that" : "No recordings yet" }
                T { anchors.horizontalCenter: parent.horizontalCenter; color: Theme.inkVar; visible: app.clips.length === 0; text: "SUPER + SHIFT + R records your screen, or a part of it" }
            }
        }
    }
    VScroll { flick: flick; enabled: !edit.active; anchors { right: parent.right; top: parent.top; bottom: parent.bottom } }

    // ---------------------------------------------------------------- the editor
    Loader {
        id: edit
        anchors.fill: parent
        active: false
        focus: active
        onStatusChanged: if (status === Loader.Error) { Qt.callLater(app.back); Ui.snack("The editor needs Qt Multimedia: sudo pacman -S qt6-multimedia") }
    }
}
