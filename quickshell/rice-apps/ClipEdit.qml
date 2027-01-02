import Quickshell
import Quickshell.Io
import QtQuick
import QtMultimedia

// V9.2.5 Clips, the editor: the video as it will come out (its shape, speed and sound are what you see and hear), a strip of
// its pictures with two handles for the part to keep, and what to make of it. rice-clips writes a new file, the original stays.
// Space plays, I and O set the start and the end, the arrows go a second (with CTRL: a picture), Esc goes back.
Item {
    id: ed
    property var clip: ({ path: "", name: "", sec: 1, w: 16, h: 9, fps: 30, mb: 0 })
    property var app: null
    focus: true

    // ---------------------------------------------------------------- what to make
    property real a: 0
    property real b: clip.sec
    property string shape: ""
    property bool fill: false
    property int size: 0
    property real speed: 1
    property bool mute: false
    property int fit: 0
    property bool gif: false
    readonly property real sec: (b - a) / speed
    readonly property real aspect: shape === "wide" ? 16 / 9 : (shape === "tall" ? 9 / 16 : (shape === "square" ? 1 : clip.w / Math.max(1, clip.h)))
    readonly property bool other: Math.abs(aspect - clip.w / Math.max(1, clip.h)) > 0.01
    readonly property int outH: Math.min(size > 0 ? size : (gif ? 480 : clip.h), clip.h)
    // a guess from the size of the original, only to have an idea
    readonly property real guess: Math.max(0.1, clip.mb * (sec / Math.max(0.1, clip.sec)) * Math.pow(outH * outH * aspect / Math.max(1, clip.w * clip.h), 0.8))
    readonly property string about: gif ? "a GIF, " + sec.toFixed(1) + " s" : sec.toFixed(1) + " s  ·  " + (fit > 0 && guess > fit * 0.9 ? "under " + fit + " MB" : "about " + app.mb(guess))

    // ---------------------------------------------------------------- the work
    property int pct: -1
    property string made: ""
    property real madeMb: 0
    property string why: ""
    Process {
        id: work
        stdout: SplitParser { onRead: function(l) {
            if (l.indexOf("PROGRESS ") === 0) ed.pct = parseInt(l.substring(9))
            else if (l.indexOf("DONE ") === 0) { ed.made = l.substring(5); ed.app.mark = ed.made; sizeP.running = true }
        } }
        stderr: StdioCollector { onStreamFinished: ed.why = text.trim().replace(/^ERROR /, "") }
        onExited: function(code) { ed.pct = -1; if (code !== 0 && !ed.stopped) Qt.callLater(function() { Ui.snack(ed.why || "It did not work") }) }
    }
    Process { id: sizeP; command: ["stat", "-c", "%s", ed.made]; stdout: StdioCollector { onStreamFinished: ed.madeMb = parseInt(text) / 1e6 } }
    property bool stopped: false
    function make() {
        if (work.running) { stopped = true; work.running = false; return }
        stopped = false; why = ""; made = ""; madeMb = 0; pct = 0
        mp.pause()
        const c = [app.bin, "make", clip.path, "--from", a.toFixed(3), "--to", b.toFixed(3), "--speed", String(speed)]
        if (shape !== "") c.push("--shape", shape)
        if (fill && shape !== "") c.push("--fill")
        if (size > 0) c.push("--size", String(size))
        if (fit > 0) c.push("--mb", String(fit))
        if (mute) c.push("--mute")
        if (gif) c.push("--gif")
        work.command = c
        work.running = true
    }
    onAChanged: made = ""
    onBChanged: made = ""

    // ---------------------------------------------------------------- the video
    property var frames: []
    Process { command: [ed.app ? ed.app.bin : "true", "strip", ed.clip.path]; running: true
        stdout: StdioCollector { onStreamFinished: { try { ed.frames = JSON.parse(text).frames } catch (e) { } } } }
    readonly property bool playing: mp.playbackState === MediaPlayer.PlayingState
    readonly property real pos: mp.position / 1000
    function seek(s) { mp.position = Math.round(Math.max(0, Math.min(clip.sec - 0.05, s)) * 1000) }
    function toggle() { if (playing) mp.pause(); else { if (pos >= b - 0.08 || pos < a - 0.08) seek(a); mp.play() } }
    MediaPlayer {
        id: mp
        source: Theme.url(ed.clip.path)
        playbackRate: ed.speed
        audioOutput: AudioOutput { muted: ed.mute || ed.gif }
        videoOutput: vo
        onPositionChanged: if (ed.playing && ed.pos >= ed.b) ed.seek(ed.a)       // the part goes round
        onMediaStatusChanged: { if (mediaStatus === MediaPlayer.EndOfMedia) { ed.seek(ed.a); play() } }
        Component.onCompleted: play()
    }
    Keys.onPressed: function(e) {
        const one = (e.modifiers & Qt.ControlModifier) ? 1 / Math.max(10, clip.fps) : 1
        if (e.key === Qt.Key_Space) toggle()
        else if (e.key === Qt.Key_Escape) app.back()
        else if (e.key === Qt.Key_Left) { mp.pause(); seek(pos - one) }
        else if (e.key === Qt.Key_Right) { mp.pause(); seek(pos + one) }
        else if (e.key === Qt.Key_I) a = Math.max(0, Math.min(b - 0.2, pos))
        else if (e.key === Qt.Key_O) b = Math.min(clip.sec, Math.max(a + 0.2, pos))
        else return
        e.accepted = true
    }

    readonly property bool wide: width > 860
    // ---- the head
    IconBtn { id: bk; x: 16; y: 14; icon: "arrow_back"; tip: "Back (Esc)"; onClicked: ed.app.back() }
    T { x: 64; anchors.verticalCenter: bk.verticalCenter; width: parent.width - 90; text: ed.clip.name; role: "title" }

    // ---- the picture
    Rectangle {
        id: stage
        x: 20; y: 64
        width: ed.wide ? parent.width - side.width - 56 : parent.width - 40
        height: ed.wide ? parent.height - y - 172 : Math.min(parent.height * 0.42, width * 0.56)
        radius: Theme.sq ? 0 : Theme.rk * Theme.rL
        color: Theme.surfaceLowest
        clip: true
        Item {
            id: fr
            anchors.centerIn: parent
            readonly property real mw: stage.width - 24
            readonly property real mh: stage.height - 24
            width: Math.min(mw, mh * ed.aspect); height: width / ed.aspect
            Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            clip: true
            // what is missing at the sides: the picture itself, soft (a tiny copy, drawn big)
            ShaderEffectSource {
                anchors.centerIn: parent
                visible: ed.other && !ed.fill
                readonly property real k: ed.clip.w / Math.max(1, ed.clip.h)
                width: Math.max(fr.width, fr.height * k); height: width / k
                sourceItem: visible ? vo : null
                sourceRect: vo.contentRect
                textureSize: Qt.size(28, 28 / k)
                smooth: true
                Rectangle { anchors.fill: parent; color: "black"; opacity: 0.18 }
            }
            VideoOutput { id: vo; anchors.fill: parent; fillMode: ed.fill && ed.other ? VideoOutput.PreserveAspectCrop : VideoOutput.PreserveAspectFit }
        }
        Rectangle { anchors.fill: fr; color: "transparent"; border.width: ed.other ? 2 : 0; border.color: Theme.primary; radius: Theme.sq ? 0 : Theme.rk * 4 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { ed.forceActiveFocus(); ed.toggle() } }
        Shape { anchors.centerIn: parent; width: 84; height: 84; kind: "cookie"; color: Theme.primary; opacity: ed.playing ? 0 : 0.94; visible: opacity > 0.01
            scale: ed.playing ? 0.7 : 1; Behavior on opacity { NumberAnimation { duration: 160 } } Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
            Ic { anchors.centerIn: parent; name: "play_arrow"; size: 40; color: Theme.inkPrimary } }
    }

    // ---- the strip
    Item {
        id: tl
        x: stage.x; y: stage.y + stage.height + 22
        width: stage.width; height: 64
        readonly property real px: width / Math.max(0.1, ed.clip.sec)
        Rectangle {
            anchors.fill: parent; radius: Theme.sq ? 0 : Theme.rk * Theme.rM; color: Theme.surfaceC; clip: true
            Row { anchors.fill: parent
                Repeater { model: ed.frames
                    Image { required property string modelData; width: tl.width / Math.max(1, ed.frames.length); height: 64; fillMode: Image.PreserveAspectCrop; asynchronous: true; source: Theme.url(modelData) } } }
            Rectangle { width: ed.a * tl.px; height: parent.height; color: Theme.alpha(Theme.surface, 0.78) }
            Rectangle { x: ed.b * tl.px; width: parent.width - x; height: parent.height; color: Theme.alpha(Theme.surface, 0.78) }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; preventStealing: true
            onPressed: function(m) { ed.forceActiveFocus(); ed.seek(m.x / tl.px) }
            onPositionChanged: function(m) { if (pressed) { mp.pause(); ed.seek(m.x / tl.px) } } }
        Rectangle { x: ed.a * tl.px; width: (ed.b - ed.a) * tl.px; height: parent.height; color: "transparent"; border.width: 3; border.color: Theme.primary; radius: Theme.sq ? 0 : Theme.rk * Theme.rM }
        Rectangle { x: ed.pos * tl.px - 1.5; y: -5; width: 3; height: parent.height + 10; radius: 1.5; color: Theme.ink }
        component Grip: Rectangle {
            id: g
            property bool end: false
            width: 16; height: tl.height + 12; y: -6
            x: Math.round((end ? ed.b : ed.a) * tl.px - width / 2)
            radius: Theme.sq ? 0 : Theme.rk * 8; color: Theme.primary
            scale: gm.pressed ? 1.12 : (gm.containsMouse ? 1.06 : 1)
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
            Rectangle { anchors.centerIn: parent; width: 3; height: 20; radius: 1.5; color: Theme.inkPrimary; opacity: 0.7 }
            Rectangle { visible: gm.pressed; anchors.horizontalCenter: parent.horizontalCenter; y: -30; width: gt.implicitWidth + 16; height: 24; radius: Theme.sq ? 0 : Theme.rk * 12; color: Theme.primary
                T { id: gt; anchors.centerIn: parent; role: "small"; color: Theme.inkPrimary; text: ed.at(g.end ? ed.b : ed.a) } }
            MouseArea {
                id: gm; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; cursorShape: Qt.SizeHorCursor; preventStealing: true
                onPressed: { ed.forceActiveFocus(); mp.pause() }
                onPositionChanged: function(m) {
                    if (!pressed) return
                    const s = Math.max(0, Math.min(ed.clip.sec, gm.mapToItem(tl, m.x, 0).x / tl.px))
                    if (g.end) ed.b = Math.max(ed.a + 0.2, s); else ed.a = Math.min(ed.b - 0.2, s)
                    ed.seek(g.end ? ed.b : ed.a)
                }
            }
        }
        Grip { }
        Grip { end: true }
    }
    function at(s) { const m = Math.floor(s / 60), x = s - m * 60; return m + ":" + (x < 10 ? "0" : "") + x.toFixed(1) }
    Item {
        id: keysRow
        x: stage.x; y: tl.y + tl.height + 14; width: stage.width; height: 48
        Row { spacing: 6
            PlayBtn { size: 44; playing: ed.playing; onClicked: ed.toggle() }
            IconBtn { anchors.verticalCenter: parent.verticalCenter; icon: "first_page"; tip: "Start here (I)"; onClicked: ed.a = Math.max(0, Math.min(ed.b - 0.2, ed.pos)) }
            IconBtn { anchors.verticalCenter: parent.verticalCenter; icon: "last_page"; tip: "End here (O)"; onClicked: ed.b = Math.min(ed.clip.sec, Math.max(ed.a + 0.2, ed.pos)) }
            T { anchors.verticalCenter: parent.verticalCenter; leftPadding: 6; text: ed.at(ed.pos); role: "label"; font.features: ({ "tnum": 1 }) } }
        T { anchors.right: parent.right; y: 12; role: "label"; color: Theme.inkVar; font.features: ({ "tnum": 1 }); text: ed.at(ed.a) + "  –  " + ed.at(ed.b) + "   (" + (ed.b - ed.a).toFixed(1) + " s)" }
    }

    // ---------------------------------------------------------------- the side
    component Opt: Column {
        property string name: ""
        property string note: ""
        default property alias kids: inner.data
        width: opts.width
        spacing: 8
        T { text: parent.name; role: "label"; color: Theme.inkVar }
        Flow { id: inner; width: parent.width; spacing: 6 }
        T { visible: text !== ""; text: parent.note; role: "small"; color: Theme.inkVar; width: parent.width; wrapMode: Text.WordWrap }
    }
    Rectangle {
        id: side
        readonly property bool under: !ed.wide
        x: under ? 20 : parent.width - width - 20
        y: under ? keysRow.y + keysRow.height + 14 : 64
        width: under ? parent.width - 40 : (ed.width > 1100 ? 372 : 330)
        height: parent.height - y - 20
        radius: Theme.sq ? 0 : Theme.rk * Theme.rXL
        color: Theme.surfaceC
        clip: true
        Floats { anchors.fill: parent; opacity: 0.6; on: !ed.playing }
        Flickable {
            id: of
            anchors.fill: parent; anchors.margins: 20; anchors.bottomMargin: foot.height + 30
            contentHeight: opts.height; clip: true; boundsBehavior: Flickable.StopAtBounds
            SmoothWheel { flick: of }
            Column {
                id: opts
                width: of.width
                spacing: 20
                Opt { name: "Make"
                    Seg { value: ed.gif ? "gif" : "video"; options: [{ key: "video", icon: "movie", text: "A video" }, { key: "gif", icon: "gif_box", text: "A GIF" }]
                        onPicked: function(k) { ed.gif = k === "gif"; ed.made = "" } } }
                Opt { name: "Shape"
                    Repeater {
                        model: [{ k: "", n: "As it is", w: 26, h: 26 * ed.clip.h / Math.max(1, ed.clip.w) }, { k: "wide", n: "Wide", w: 28, h: 16 }, { k: "tall", n: "Tall", w: 15, h: 26 }, { k: "square", n: "Square", w: 22, h: 22 }]
                        Rectangle {
                            id: sh
                            required property var modelData
                            readonly property bool on: ed.shape === modelData.k
                            width: (opts.width - 18.1) / 4; height: 70; radius: Theme.sq ? 0 : Theme.rk * Theme.rM
                            color: on ? Theme.secondaryContainer : Theme.surfaceHigh
                            Behavior on color { ColorAnimation { duration: 160 } }
                            Layer { area: shm }
                            Item { width: 30; height: 30; anchors.horizontalCenter: parent.horizontalCenter; y: 9
                                Rectangle { anchors.centerIn: parent; width: sh.modelData.w; height: Math.min(28, sh.modelData.h); radius: 4; color: sh.on ? Theme.primary : "transparent"; border.width: 2; border.color: sh.on ? Theme.primary : Theme.outline } }
                            T { anchors.horizontalCenter: parent.horizontalCenter; y: 46; text: sh.modelData.n; role: "small"; color: sh.on ? Theme.inkSecondaryC : Theme.inkVar }
                            MouseArea { id: shm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { ed.shape = sh.modelData.k; ed.made = "" } }
                        }
                    }
                    Seg { visible: ed.other; value: ed.fill ? "fill" : "soft"; options: [{ key: "soft", text: "Soft sides" }, { key: "fill", text: "Cut off" }]; onPicked: function(k) { ed.fill = k === "fill"; ed.made = "" } }
                }
                Opt { name: "Size"
                    Repeater {
                        model: [0, 1080, 720, 480, 360].filter(function(h) { return h === 0 || h < ed.clip.h })
                        Chip { required property int modelData; text: modelData === 0 ? (ed.gif ? "480p" : ed.clip.h + "p") : modelData + "p"; visible: !(ed.gif && modelData === 480); on: ed.size === modelData; onClicked: { ed.size = modelData; ed.made = "" } }
                    } }
                Opt { name: "Fits in"; note: ed.fit === 10 ? "Discord takes 10 MB without Nitro" : ""
                    Repeater { model: [0, 10, 25, 50]
                        Chip { required property int modelData; text: modelData === 0 ? "Any" : modelData + " MB"; on: ed.fit === modelData; onClicked: { ed.fit = modelData; ed.made = "" } } } }
                Opt { name: "Speed"
                    Repeater { model: [0.25, 0.5, 1, 1.5, 2, 4]
                        Chip { required property real modelData; text: modelData + "×"; on: ed.speed === modelData; onClicked: { ed.speed = modelData; ed.made = "" } } } }
                Opt { name: "Sound"; visible: !ed.gif
                    Seg { value: ed.mute ? "off" : "on"; options: [{ key: "on", icon: "volume_up", text: "Keep" }, { key: "off", icon: "volume_off", text: "None" }]; onPicked: function(k) { ed.mute = k === "off"; ed.made = "" } } }
            }
        }
        VScroll { flick: of; anchors { right: parent.right; top: parent.top; topMargin: 20; bottom: foot.top; bottomMargin: 10 } }

        // ---- make it, how far it is, and what to do with it then
        Column {
            id: foot
            x: 20; width: parent.width - 40
            anchors.bottom: parent.bottom; anchors.bottomMargin: 18
            spacing: 10
            Rectangle { width: parent.width; height: 1; color: Theme.outlineVariant; opacity: 0.6 }
            Row { visible: ed.made !== ""; spacing: 12
                Shape { width: 36; height: 36; kind: "clover8"; color: Theme.tertiary
                    Ic { anchors.centerIn: parent; name: "check"; size: 20; color: Theme.dark ? Theme.surface : "white" } }
                Column { anchors.verticalCenter: parent.verticalCenter
                    T { text: "Ready" + (ed.madeMb > 0 ? "  ·  " + ed.app.mb(ed.madeMb) : ""); role: "label" }
                    T { width: foot.width - 50; role: "small"; color: Theme.inkVar; elide: Text.ElideMiddle; text: ed.made.split("/").pop() } } }
            T { visible: ed.made === ""; text: ed.pct >= 0 ? "Making it: " + ed.pct + " %" : ed.about; role: "small"; color: Theme.inkVar }
            Rectangle {
                id: go
                visible: ed.made === ""
                width: parent.width; height: 48
                radius: Theme.sq ? 0 : Theme.rk * (gom.pressed ? 14 : 24)
                Behavior on radius { NumberAnimation { duration: 180 } }
                color: ed.pct >= 0 ? Theme.secondaryContainer : Theme.primary
                clip: true
                Rectangle { visible: ed.pct >= 0; height: parent.height; radius: parent.radius; width: Math.max(parent.height, parent.width * ed.pct / 100); color: Theme.primary; opacity: 0.45; Behavior on width { NumberAnimation { duration: 250 } } }
                Layer { area: gom; ink: Theme.inkPrimary }
                Row { anchors.centerIn: parent; spacing: 8
                    Ic { anchors.verticalCenter: parent.verticalCenter; name: ed.pct >= 0 ? "close" : (ed.gif ? "gif_box" : "auto_awesome"); size: 20; color: ed.pct >= 0 ? Theme.inkSecondaryC : Theme.inkPrimary }
                    T { anchors.verticalCenter: parent.verticalCenter; role: "label"; text: ed.pct >= 0 ? "Stop" : "Make it"; color: ed.pct >= 0 ? Theme.inkSecondaryC : Theme.inkPrimary } }
                MouseArea { id: gom; anchors.fill: parent; hoverEnabled: true; enabled: !!ed.app && ed.app.ffmpeg; cursorShape: Qt.PointingHandCursor; onClicked: ed.make() }
            }
            Row {
                visible: ed.made !== ""; spacing: 8
                Btn { icon: "content_copy"; text: "Copy it"; onClicked: ed.app.copy(ed.made) }
                IconBtn { kind: "tonal"; icon: "play_arrow"; tip: "Play it"; onClicked: { mp.pause(); Sys.open(ed.made) } }
                IconBtn { kind: "tonal"; icon: "folder"; tip: "Show in Files"; onClicked: Sys.app("files", [ed.app.dir]) }
                IconBtn { kind: "tonal"; icon: "replay"; tip: "Make another one"; onClicked: ed.made = "" }
            }
        }
    }
}
