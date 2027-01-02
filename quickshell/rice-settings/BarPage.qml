import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Shapes

// Settings > Bar & launcher > Bar: the whole bar on one page (Reimagined: it was three, DarkShadow bar, Bar styles and
// Bar layout). Every look of the bar as a small picture of your screen with your
// wallpaper, every look of the workspaces moving as they do on the bar, and how they move. A click puts it on
// (rice-bar set). Then what sits where (BarModules.qml), the workspaces, size and behavior, and the launcher's icon.
Item {
    id: page
    property var ctl: Prefs.win
    property var qb: ({})
    property string wall: ""
    function v(k, d) { return qb[k] !== undefined ? qb[k] : d }
    function setv(key, value, msg) {
        const n = Object.assign({}, qb); n[key] = value === "on" ? true : (value === "off" && key !== "title_icon" ? false : value); qb = n
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-bar\" set \"$1\" \"$2\"", "_", key, String(value)])
        Sfx.play("toggle")
        page.ctl.status = msg || I18n.t("Applied")
        refresh.restart()
    }
    Process {
        id: stateP
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-bar\" state 2>/dev/null; echo; \"$HOME/.local/bin/rice-walls\" state 2>/dev/null"]
        running: true
        stdout: StdioCollector { onStreamFinished: {
            const l = text.split("\n").filter(function(x) { return x.trim() !== "" })
            try { page.qb = JSON.parse(l[0]) } catch (e) { }
            try { const w = JSON.parse(l[1]); page.wall = w.still || w.current || "" } catch (e) { }
        } }
    }
    property real rnd: 100
    Component.onCompleted: rnd = M3.round
    function setRound(x) { M3.round = Math.round(x); rnd = M3.round; Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-minimal", "round", String(M3.round)]) }
    Timer { id: refresh; interval: 900; onTriggered: stateP.running = true }
    onVisibleChanged: if (visible && !stateP.running) stateP.running = true

    readonly property string sty: { const s = v("style", "flow"); return s === "google" ? "dynamic" : s === "flat" ? "flow" : s }
    readonly property string wst: v("ws_style", "dots")
    readonly property string anim: v("ws_anim", "bouncy")
    readonly property int ease: anim === "bouncy" ? Easing.OutBack : (anim === "snappy" ? Easing.OutQuint : Easing.OutCubic)
    readonly property int dur: anim === "snappy" ? 150 : (anim === "smooth" ? 340 : 260)

    readonly property var styles: [
        { k: "flow", n: "Flow", d: "One calm bar, its cards pour out of it" },
        { k: "one", n: "One island", d: "Everything on one island that hangs from the edge" },
        { k: "capsule", n: "Capsule", d: "One round island just below the edge" },
        { k: "drops", n: "Drops", d: "Three islands that hang from the edge" },
        { k: "wings", n: "Wings", d: "One in each corner, the middle stays free" },
        { k: "dynamic", n: "Dynamic", d: "Tonal pills and an island that grows" },
        { k: "floating", n: "Floating", d: "The same bar as a rounded card below the edge" },
        { k: "notch", n: "Notch", d: "Three notches that open for their cards" },
        { k: "islands", n: "Islands", d: "A pill for each side" }
    ]
    readonly property var wsStyles: [
        { k: "dots", n: "Dots" }, { k: "lines", n: "Lines" }, { k: "squares", n: "Squares" }, { k: "rings", n: "Rings" },
        { k: "bubbles", n: "Bubbles" }, { k: "numpills", n: "Number pills" }, { k: "numbers", n: "Numbers" },
        { k: "letters", n: "Letters" }, { k: "pacman", n: "Pac-Man" }
    ]
    // the real level in the little pictures (a computer without a battery: 76)
    property bool laptop: false
    property int battPct: 76
    readonly property color battAccent: v("batt_tint", "theme") === "white" ? "#F6F5F4" : M3.primary
    Process {
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-battery\" 2>/dev/null"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { const m = JSON.parse(text).main; page.laptop = !!m; if (m && m.pct > 0) page.battPct = m.pct } catch (e) { } } }
    }
    function styleOf(k) { for (const s of styles) if (s.k === k) return s; return styles[0] }

    // the active workspace of every little picture walks along by itself, so you see the styles move
    property int tick: 0
    Timer { interval: 1300; running: page.visible && Prefs.moves; repeat: true; onTriggered: page.tick = (page.tick + 1) % 4 }

    readonly property var logos: [
        ["auto", "Auto", 0], ["apps", "Apps", 0xF003B], ["atom", "Atom", -1], ["moon", "Moon", -2], ["tux", "Linux", 0xF17C], ["arch", "Arch", 0xF303],
        ["gentoo", "Gentoo", 0xF30D], ["fedora", "Fedora", 0xF30A], ["debian", "Debian", 0xF306], ["ubuntu", "Ubuntu", 0xF31B],
        ["nixos", "NixOS", 0xF313], ["cachyos", "CachyOS", 0xF385], ["endeavouros", "Endeavour", 0xF322], ["manjaro", "Manjaro", 0xF312],
        ["linuxmint", "Mint", 0xF30E], ["opensuse", "openSUSE", 0xF314], ["void", "Void", 0xF32E], ["alpine", "Alpine", 0xF300],
        ["pop", "Pop!_OS", 0xF32A], ["kali", "Kali", 0xF327], ["centos", "CentOS", 0xF304], ["raspbian", "Raspberry", 0xF315],
        ["elementary", "elementary", 0xF309], ["zorin", "Zorin", 0xF32F], ["nobara", "Nobara", 0xF380], ["artix", "Artix", 0xF31F],
        ["slackware", "Slackware", 0xF318], ["mageia", "Mageia", 0xF310], ["rocky", "Rocky", 0xF32B]
    ]

    // ---------- the workspaces of a style, drawn small (u: the bar's height in the picture) ----------
    // V6.80: they move as on the bar: one marker slides (its front edge first), dots and number pills stretch,
    // numbers, letters and Pac-Man are the bar's own files
    component WsMini: Item {
        id: wm
        property string st: "dots"
        property real u: 20
        property int act: page.tick
        property color acc: M3.primary
        property color ink: M3.ink
        readonly property bool numbered: st === "bubbles" || st === "numpills"
        readonly property bool stretchy: st === "dots" || st === "numpills"
        readonly property bool slide: !stretchy && !special
        readonly property real cw: u * (st === "lines" ? 0.42 : (st === "bubbles" ? 1.04 : 0.86))
        readonly property real sp: st === "dots" ? u * 0.28 : (st === "numpills" ? u * 0.08 : 0)
        width: special ? (own.item ? own.item.width : u * 4) : wr.width; height: u
        // the marker (lines, squares, rings, bubbles, letters, numbers)
        readonly property real mw: st === "lines" ? u * 0.16 : (st === "squares" || st === "rings" ? u * 0.6 : u * 0.88)
        readonly property real mh: st === "lines" ? u * 0.95 : (st === "squares" || st === "rings" ? u * 0.6 : u * 0.88)
        property real lx: 0
        property real rx: 0
        property bool placed: false
        readonly property real tl: act * cw + (cw - mw) / 2
        function place() {
            if (!placed) { lx = tl; rx = tl + mw; placed = true; return }
            const right = tl > lx
            aL.stop(); aR.stop()
            aL.to = tl; aR.to = tl + mw
            aL.duration = right ? page.dur * 1.35 : page.dur; aR.duration = right ? page.dur : page.dur * 1.35
            aL.easing.type = right ? Easing.OutCubic : page.ease; aR.easing.type = right ? page.ease : Easing.OutCubic
            aL.start(); aR.start()
        }
        onTlChanged: place()
        Component.onCompleted: place()
        NumberAnimation { id: aL; target: wm; property: "lx"; easing.overshoot: 1.6 }
        NumberAnimation { id: aR; target: wm; property: "rx"; easing.overshoot: 1.6 }
        Rectangle {
            visible: wm.slide
            readonly property real k: Math.max(0, Math.min(1, (wm.rx - wm.lx - wm.mw) / wm.cw))
            x: wm.lx; width: Math.max(1, wm.rx - wm.lx); height: wm.mh * (1 - 0.22 * k)
            anchors.verticalCenter: parent.verticalCenter
            radius: M3.sq ? 0 : M3.rk * (wm.st === "squares" ? height * 0.28 : Math.min(width, height) / 2)
            color: wm.acc
        }
        Row {
            id: wr
            anchors.verticalCenter: parent.verticalCenter
            spacing: wm.sp
            visible: !wm.special
            Repeater {
                model: wm.special ? 0 : 4
                delegate: Item {
                    id: cl
                    readonly property bool on: index === wm.act
                    readonly property bool busy: index === 2 || index === 0
                    readonly property real s: wm.u
                    width: wm.st === "dots" ? (on ? s * 1.5 : s * 0.42) : (wm.st === "numpills" ? (on ? s * 1.4 : s * 0.9) : wm.cw)
                    height: s
                    Behavior on width { NumberAnimation { duration: page.dur; easing.type: page.ease; easing.overshoot: 1.4 } }
                    Rectangle {
                        anchors.centerIn: parent
                                                opacity: cl.on && wm.slide ? 0 : 1
                        width: wm.stretchy ? parent.width : (wm.st === "lines" ? cl.s * 0.16 : (wm.st === "bubbles" ? cl.s * 0.88 : cl.s * 0.5))
                        height: wm.st === "dots" ? (cl.on ? cl.s * 0.62 : cl.s * 0.42) : (wm.st === "lines" ? (cl.busy ? cl.s * 0.7 : cl.s * 0.5)
                              : (wm.st === "bubbles" || wm.st === "numpills" ? cl.s * 0.88 : width))
                        radius: M3.sq ? 0 : M3.rk * (wm.st === "squares" ? width * 0.28 : Math.min(width, height) / 2)
                        color: cl.on && wm.stretchy ? wm.acc
                             : (wm.st === "rings" ? "transparent" : (wm.st === "squares" ? (cl.busy ? Qt.rgba(wm.ink.r, wm.ink.g, wm.ink.b, 0.55) : "transparent")
                             : (wm.st === "bubbles" || wm.st === "numpills" ? Qt.rgba(wm.ink.r, wm.ink.g, wm.ink.b, cl.busy ? 0.16 : (wm.st === "bubbles" ? 0.06 : 0))
                             : Qt.rgba(wm.ink.r, wm.ink.g, wm.ink.b, cl.busy ? 0.6 : 0.25))))
                        border.width: wm.st === "rings" ? (cl.busy ? cl.s * 0.14 : cl.s * 0.07) : (wm.st === "squares" && !cl.busy ? cl.s * 0.07 : 0)
                        border.color: Qt.rgba(wm.ink.r, wm.ink.g, wm.ink.b, cl.busy ? 0.6 : 0.3)
                        Behavior on height { NumberAnimation { duration: page.dur; easing.type: page.ease } }
                        Behavior on opacity { NumberAnimation { duration: page.dur * 0.6 } }
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: wm.numbered
                        text: String(index + 1)
                        font.family: Fonts.main; font.pixelSize: Math.max(6, cl.s * 0.5); font.weight: cl.on ? Font.Bold : Font.Medium
                        color: cl.on ? M3.inkPrimary : Qt.rgba(wm.ink.r, wm.ink.g, wm.ink.b, cl.busy ? 0.9 : 0.45)
                        Behavior on color { ColorAnimation { duration: page.dur } }
                    }
                }
            }
        }
        // V8.30: numbers, letters and Pac-Man: the bar's own files
        readonly property bool special: st === "numbers" || st === "letters" || st === "pacman"
        Component { id: cNum; WsNumbers { n: 4; act: wm.act; occ: [true, false, true, true]; u: wm.u; acc: wm.acc; ink: M3.inkPrimary; fg: wm.ink; dim: Qt.rgba(wm.ink.r, wm.ink.g, wm.ink.b, 0.6); cont: M3.surfaceHighest; sq: M3.sq; rk: M3.rk; shape: Prefs.accentShape; family: Fonts.main; dur: page.dur; ease: page.ease } }
        Component { id: cLet; WsLetters { n: 4; act: wm.act; occ: [true, false, true, true]; u: wm.u; acc: wm.acc; ink: M3.inkPrimary; fg: wm.ink; dim: Qt.rgba(wm.ink.r, wm.ink.g, wm.ink.b, 0.6); cont: M3.surfaceHighest; sq: M3.sq; rk: M3.rk; family: Fonts.main; dur: page.dur; ease: page.ease } }
        Component { id: cPac; WsPac { n: 4; act: wm.act; occ: [true, false, true, true]; u: wm.u; acc: wm.acc; ink: M3.inkPrimary; fg: wm.ink; dim: Qt.rgba(wm.ink.r, wm.ink.g, wm.ink.b, 0.6); sq: M3.sq; rk: M3.rk; dur: page.dur; ease: page.ease } }
        Loader { id: own; active: wm.special; sourceComponent: wm.st === "numbers" ? cNum : (wm.st === "letters" ? cLet : cPac) }
    }

    // the three parts of a little bar (the modules): islands, notch and the tonal styles draw a pill behind each
    component Part: Rectangle {
        property var ms
        property real aw: 100
        property real px: 0
        property real pw: 10
        x: px; width: pw; height: ms.u
        anchors.verticalCenter: parent.verticalCenter
        radius: M3.sq ? 0 : M3.rk * height / 2
        color: ms.st === "islands" || ms.st === "dynamic" ? ms.barC : "transparent"
    }
    // a card that pours out of a part of the little bar (l, w: that part)
    component Drip: Item {
        id: dp
        property var ms
        property real l: 0
        property real w: 0
        property real cw: ms.width * 0.26
        readonly property real k: page.tick % 2 === 0 ? 1 : 0
        property real kA: k
        Behavior on kA { NumberAnimation { duration: 620; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
        readonly property real e: M3.sq ? 0 : M3.rk * ms.u * 0.4 * kA
        visible: kA > 0.02
        // a pill: a short neck; the others: straight out of the bar
        readonly property real nk: ms.roots ? 0 : ms.u * 0.26 * kA
        width: cw * (0.4 + 0.6 * kA); height: ms.height * 0.36 * kA; x: l + (w - width) / 2; y: ms.u + nk - 0.5
        Rectangle { anchors.fill: parent; color: ms.barC; radius: M3.sq ? 0 : M3.rk * Math.min(height / 2, ms.u * 0.6)
            topLeftRadius: ms.roots ? 0 : Math.min(radius, Math.max(0, (dp.width - dp.w) / 2 - dp.nk)); topRightRadius: topLeftRadius }
        Rectangle { visible: !ms.roots; x: Math.max(0, (dp.width - dp.w) / 2); y: -dp.nk; width: Math.min(dp.width, dp.w); height: dp.nk + 0.5; color: ms.barC }
        Ear { visible: ms.flow || ms.st === "floating"; r: dp.e; fill: ms.barC; turn: 1; x: -r; y: 0 }
        Ear { visible: ms.flow || ms.st === "floating"; r: dp.e; fill: ms.barC; x: parent.width; y: 0 }
        Item { anchors.fill: parent; clip: true; opacity: dp.kA
            Rectangle { x: parent.width * 0.1; y: ms.u * 0.5; width: parent.width * 0.5; height: ms.u * 0.5; radius: height / 2; color: M3.primary }
            Grid { x: parent.width * 0.1; y: ms.u * 1.4; columns: 5; spacing: ms.u * 0.22; Repeater { model: 10; Rectangle { width: ms.u * 0.2; height: width; radius: width / 2; color: Qt.rgba(1, 1, 1, 0.4) } } } }
    }

    // ---------- the bar of a style, on a small picture of the screen ----------
    component Mini: Rectangle {
        id: ms
        property string st: "dynamic"
        property string ws: page.wst
        readonly property real u: Math.max(8, height * 0.1)      // the bar's height in the picture
        readonly property bool flow: st === "flow"
        readonly property bool notch: ["notch", "one", "capsule", "drops", "wings"].indexOf(st) >= 0
        readonly property bool single: st === "one" || st === "capsule"
        readonly property bool roots: flow || notch || st === "floating"
        readonly property real g: flow || (notch && st !== "capsule") ? 0 : u * 0.28
        readonly property bool tonal: st !== "islands"
        readonly property color barC: tonal ? M3.surface : Qt.rgba(0.1, 0.1, 0.11, 0.94)
        radius: M3.sq ? 0 : M3.rk * 4
        color: M3.surfaceLowest
        clip: true
        Image {
            anchors.fill: parent
            source: page.wall ? "file://" + page.wall : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 480
            asynchronous: true
            opacity: 0.9
        }
        Rectangle { anchors.fill: parent; visible: !page.wall
            gradient: Gradient { GradientStop { position: 0; color: M3.stageTop } GradientStop { position: 1; color: M3.stageBottom } } }
        // a window
        Rectangle {
            x: ms.width * 0.12; y: ms.u + ms.g * 2 + ms.height * 0.1
            width: ms.width * 0.55; height: ms.height - y - ms.height * 0.12
            radius: M3.sq ? 0 : M3.rk * ms.u * 0.4
            color: Qt.rgba(M3.surfaceC.r, M3.surfaceC.g, M3.surfaceC.b, 0.92)
            border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.06)
            Column { x: parent.width * 0.08; y: parent.height * 0.14; spacing: ms.u * 0.22
                Rectangle { width: ms.width * 0.22; height: ms.u * 0.22; radius: height / 2; color: Qt.rgba(1, 1, 1, 0.3) }
                Rectangle { width: ms.width * 0.32; height: ms.u * 0.16; radius: height / 2; color: Qt.rgba(1, 1, 1, 0.14) }
                Rectangle { width: ms.width * 0.26; height: ms.u * 0.16; radius: height / 2; color: Qt.rgba(1, 1, 1, 0.14) } }
        }
        // the bar itself
        Item {
            id: barArea
            x: ms.g; y: ms.g; width: ms.width - 2 * ms.g; height: ms.u
            readonly property real p: ms.u * 0.16                       // padding inside a pill
            // one background: flow, floating
            Rectangle {
                anchors.fill: parent
                visible: ms.flow || ms.st === "floating"
                radius: M3.sq ? 0 : M3.rk * (ms.st === "floating" ? ms.u * 0.45 : 0)
                color: ms.barC
            }
            // round corners under the ends (flow, notch)
            Ear { visible: ms.flow || ms.st === "notch" || ms.st === "wings"; r: M3.rk * ms.u * 0.55; fill: ms.barC; x: 0; y: ms.u }
            Ear { visible: ms.flow || ms.st === "notch" || ms.st === "wings"; r: M3.rk * ms.u * 0.55; fill: ms.barC; turn: 1; x: parent.width - r; y: ms.u }
            // the notches: the middle one opens for its card
            Repeater {
                model: !ms.notch ? [] : ms.single ? [1] : ms.st === "wings" ? [0, 2] : [0, 1, 2]
                delegate: Rectangle {
                    id: nt
                    required property int modelData
                    readonly property bool sl: ms.st === "one" || ms.st === "drops"               // long slopes at its sides
                    readonly property bool lone: ms.single || ms.st === "drops"                    // it does not reach into a corner
                    readonly property real pad: ms.u * 0.45
                    readonly property bool mid: ms.single || modelData === 1
                    readonly property real a: ms.single ? pl.px - pad : modelData === 0 ? (lone ? pl.px - pad * 0.5 : 0) : modelData === 1 ? (ms.st === "notch" ? (barArea.width * 0.76) / 2 : pc.px - pad * 0.5) : pr.px - ms.u * 0.3
                    readonly property real b: ms.single ? pr.px + pr.pw + pad : modelData === 0 ? (ms.st === "wings" ? pc.px + pc.pw : pl.px + pl.pw + ms.u * 0.3) : modelData === 1 ? (ms.st === "notch" ? barArea.width * 0.62 : pc.px + pc.pw + pad * 0.5) : lone ? pr.px + pr.pw + pad * 0.5 : barArea.width
                    readonly property real grow: mid && drip.visible ? Math.max(0, drip.width - (b - a)) / 2 : 0
                    x: a - grow; width: b - a + 2 * grow
                    height: ms.u; color: ms.barC
                    readonly property real rr: M3.sq ? 0 : M3.rk * ms.u * 0.5 * (mid && !ms.single ? 1 - Math.min(1, drip.kA) : 1)
                    readonly property real tr: ms.st === "capsule" ? rr : 0
                    topLeftRadius: tr; topRightRadius: tr
                    bottomLeftRadius: modelData === 0 && !lone ? 0 : rr; bottomRightRadius: modelData === 2 && !lone ? 0 : rr
                    Ear { visible: ms.st !== "capsule" && (nt.lone || nt.modelData > 0); r: M3.rk * ms.u * (nt.sl ? 0.5 : 0.36); fill: ms.barC; turn: 1; x: -r; transform: Scale { origin.x: ms.u * 0.5; xScale: nt.sl ? 1.7 : 1 } }
                    Ear { visible: ms.st !== "capsule" && (nt.lone || nt.modelData < 2); r: M3.rk * ms.u * (nt.sl ? 0.5 : 0.36); fill: ms.barC; x: parent.width; transform: Scale { xScale: nt.sl ? 1.7 : 1 } }
                }
            }
            readonly property real solo: (width - pl.pw - pc.pw - pr.pw - ms.u * 0.8) / 2
            Part { ms: ms; aw: barArea.width; id: pl; px: ms.single ? barArea.solo : ms.st === "drops" ? barArea.width * 0.09 : ms.roots ? barArea.p : 0; pw: wsL.width + ms.u * 1.15 + barArea.p * 2 }
            Part { ms: ms; aw: barArea.width; id: pc; px: ms.single ? pl.px + pl.pw + ms.u * 0.4 : ms.st === "wings" ? pl.px + pl.pw : (barArea.width - pw) / 2; pw: barArea.width * 0.2 }
            Part { ms: ms; aw: barArea.width; id: pr; px: ms.single ? pc.px + pc.pw + ms.u * 0.4 : barArea.width - pw - (ms.st === "drops" ? barArea.width * 0.09 : ms.roots ? barArea.p : 0); pw: ms.u * 2.4 }
            Drip { id: drip; ms: ms; l: pc.px; w: pc.pw }
            // what sits on the parts: the launcher, the workspaces, the clock, three icons
            Rectangle { x: pl.px + barArea.p; anchors.verticalCenter: parent.verticalCenter
                width: ms.u * 0.56; height: width; radius: M3.sq ? 0 : M3.rk * width / 2; color: ms.tonal ? M3.primary : M3.ink }
            WsMini { id: wsL; x: pl.px + barArea.p + ms.u * 0.85; anchors.verticalCenter: parent.verticalCenter
                st: ms.ws; u: ms.u * 0.6; ink: M3.ink; acc: ms.tonal ? M3.primary : M3.ink }
            Rectangle { anchors.centerIn: pc; width: pc.width * 0.55; height: ms.u * 0.26; radius: height / 2; color: Qt.rgba(1, 1, 1, 0.7) }
            Row { x: pr.px + (pr.pw - width) / 2; anchors.verticalCenter: parent.verticalCenter; spacing: ms.u * 0.22
                Repeater { model: 3; Rectangle { width: ms.u * 0.3; height: width; radius: M3.sq ? 0 : M3.rk * width / 2; color: Qt.rgba(1, 1, 1, 0.65) } } }
        }
    }

    function goTo(it) {
        const y = it.mapToItem(ps.column, 0, 0).y
        ps.body.contentY = Math.max(0, Math.min(y - 4, ps.body.contentHeight - ps.body.height))
    }
    PageScroll {
        id: ps
        anchors.fill: parent

        // ---------- the hero: your bar as it looks now ----------
        Rectangle {
            width: parent.width; height: 300
            radius: M3.sq ? 0 : M3.rk * M3.rL
            gradient: Gradient { GradientStop { position: 0; color: M3.stageTop } GradientStop { position: 1; color: M3.stageBottom } }
            Mini {
                id: hero
                x: 24; anchors.verticalCenter: parent.verticalCenter
                width: Math.min(parent.width * 0.58, 470); height: width * 0.56
                st: page.sty
                SequentialAnimation on opacity { id: heroPop; running: false; NumberAnimation { to: 0.4; duration: 90 } NumberAnimation { to: 1; duration: 320; easing.type: Easing.OutCubic } }
            }
            Connections { target: page; function onStyChanged() { heroPop.restart() } }
            Column {
                anchors.left: hero.right; anchors.leftMargin: 28; anchors.right: parent.right; anchors.rightMargin: 24
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                T { text: I18n.t("Your bar"); font.pixelSize: 13; color: M3.primary; font.weight: Font.DemiBold }
                T { text: I18n.t(page.styleOf(page.sty).n); font.pixelSize: 34; font.weight: Font.Bold }
                T { width: parent.width; wrapMode: Text.WordWrap; text: I18n.t(page.styleOf(page.sty).d); font.pixelSize: 14; color: M3.inkDim }
                Item { width: 1; height: 8 }
                // straight to a part of this page
                Flow {
                    width: parent.width; spacing: 8
                    Repeater {
                        model: [{ s: "style", n: I18n.t("Bar style"), at: secStyle }, { s: "view_column", n: I18n.t("Modules"), at: secMods }, { s: "view_week", n: I18n.t("Workspaces"), at: secWs },
                                { s: "battery_full", n: I18n.t("Battery"), at: secBatt }, { s: "tune", n: I18n.t("Size and behavior"), at: secSize }, { s: "apps", n: I18n.t("Launcher icon"), at: secLogo }]
                        delegate: Rectangle {
                            id: jp
                            required property var modelData
                            width: jr.implicitWidth + 26; height: 34; radius: M3.sq ? 0 : M3.rk * (jm.pressed ? 10 : 17)
                            color: jm.containsMouse ? M3.surfaceHighest : M3.secondaryContainer
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on radius { NumberAnimation { duration: 160 } }
                            Row { id: jr; anchors.centerIn: parent; spacing: 7
                                Icon { anchors.verticalCenter: parent.verticalCenter; name: jp.modelData.s; glyph: ""; size: 15; color: M3.inkSecondaryC }
                                T { anchors.verticalCenter: parent.verticalCenter; text: jp.modelData.n; font.pixelSize: 13; font.weight: Font.Medium; color: M3.inkSecondaryC } }
                            MouseArea { id: jm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.goTo(jp.modelData.at) }
                        }
                    }
                }
            }
        }

        // ---------- the styles ----------
        // V10.02: from square to round, for everything in the shell. It turns while you drag (Settings at once, the rest a breath later)
        SliderRow {
            id: rndR
            label: I18n.t("Roundness")
            desc: M3.boxed ? I18n.t("Square now: Minimal mode or the style you picked has square corners") : I18n.t("0 is square, 100 is round: the bar and everything else in the shell")
            enabled: !M3.boxed; opacity: enabled ? 1 : 0.5
            from: 0; to: 100; step: 1; decimals: 0; unit: " %"
            dflt: 100; value: page.rnd
            onShownChanged: if (dragging) { M3.round = shown; rndT.start() }
            onCommitted: function(x) { rndT.stop(); page.setRound(x); Sfx.play("toggle") }
            Timer { id: rndT; interval: 140; onTriggered: page.setRound(M3.round) }
        }
        SectionTitle { id: secStyle; text: I18n.t("Bar style"); sub: I18n.t("Your wallpaper, a window and the bar on it: click one to put it on.") }
        Flow {
            id: grid
            width: parent.width
            spacing: 12
            readonly property int cols: width > 900 ? 3 : 2
            Repeater {
                model: page.styles
                delegate: Rectangle {
                    id: sc
                    required property var modelData
                    readonly property bool on: page.sty === modelData.k
                    width: Math.floor((grid.width - (grid.cols - 1) * grid.spacing) / grid.cols); height: (width - 20) * 0.5 + 76
                    radius: M3.sq ? 0 : M3.rk * M3.rL
                    color: on ? M3.secondaryContainer : (scM.containsMouse ? M3.cardHi : M3.card)
                    border.width: on ? 2 : 0; border.color: M3.primary
                    Behavior on color { ColorAnimation { duration: 160 } }
                    transform: Translate { y: scM.containsMouse && !scM.pressed ? -3 : 0; Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }
                    scale: scM.pressed ? 0.97 : 1
                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Mini { x: 10; y: 10; width: parent.width - 20; height: (parent.width - 20) * 0.5; st: sc.modelData.k }
                    Column {
                        x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 12; spacing: 2
                        width: parent.width - 60
                        T { text: I18n.t(sc.modelData.n); font.pixelSize: 15; font.weight: Font.DemiBold; color: sc.on ? M3.inkSecondaryC : M3.ink }
                        T { width: parent.width; elide: Text.ElideRight; text: I18n.t(sc.modelData.d); font.pixelSize: 12; color: M3.inkDim }
                    }
                    // the check of the one on
                    Rectangle {
                        anchors.right: parent.right; anchors.rightMargin: 14; anchors.bottom: parent.bottom; anchors.bottomMargin: 18
                        width: 26; height: 26; radius: M3.sq ? 0 : M3.rk * 13; color: M3.primary
                        scale: sc.on ? 1 : 0; opacity: sc.on ? 1 : 0
                        Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 2 } }
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                        Icon { anchors.centerIn: parent; name: "check"; glyph: ""; size: 16; color: M3.inkPrimary }
                    }
                    MouseArea { id: scM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: if (!sc.on) page.setv("style", sc.modelData.k, I18n.t("The bar is %1 now", I18n.t(sc.modelData.n))) }
                }
            }
        }
        SegRow {
            label: I18n.t("The clock")
            desc: I18n.t("How the island shows the time. Bubbles: one for the hours, one for the minutes")
            options: [{ label: I18n.t("One line"), value: "line" }, { label: I18n.t("Soft"), value: "soft" }, { label: I18n.t("Bubbles"), value: "bubbles" }, { label: I18n.t("Two lines"), value: "stack" }, { label: I18n.t("Big"), value: "big" }]
            dflt: "line"; current: page.v("clock_look", "line")
            onChosen: function(x) { page.setv("clock_look", x) }
        }

        // ---------- what sits where ----------
        BarModules { id: secMods; width: parent.width; ctl: page.ctl; scroller: ps.body }

        // ---------- the workspaces ----------
        SectionTitle { id: secWs; text: I18n.t("Workspaces"); sub: I18n.t("How the workspaces look on the bar. They move here as they do there.") }
        Flow {
            id: wgrid
            width: parent.width
            spacing: 10
            readonly property int cols: width > 900 ? 5 : 3
            Repeater {
                model: page.wsStyles
                delegate: Rectangle {
                    id: wc
                    required property var modelData
                    readonly property bool on: page.wst === modelData.k
                    width: Math.floor((wgrid.width - (wgrid.cols - 1) * wgrid.spacing) / wgrid.cols); height: 104
                    radius: M3.sq ? 0 : M3.rk * M3.rM
                    color: on ? M3.secondaryContainer : (wcM.containsMouse ? M3.cardHi : M3.card)
                    border.width: on ? 2 : 0; border.color: M3.primary
                    Behavior on color { ColorAnimation { duration: 160 } }
                    scale: wcM.pressed ? 0.95 : 1
                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    // a little bar with the workspaces on it
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter; y: 16
                        width: Math.min(parent.width - 16, wsl.width + 28); height: 42; radius: M3.sq ? 0 : M3.rk * 21
                        color: Qt.darker(M3.surface, 1.25)
                        WsMini { id: wsl; anchors.centerIn: parent; st: wc.modelData.k; u: 26; act: (page.tick + wc.index) % 4 }
                    }
                    T { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 12
                        text: I18n.t(wc.modelData.n); font.pixelSize: 13; font.weight: wc.on ? Font.DemiBold : Font.Normal
                        color: wc.on ? M3.inkSecondaryC : M3.ink }
                    required property int index
                    MouseArea { id: wcM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: if (!wc.on) page.setv("ws_style", wc.modelData.k) }
                }
            }
        }
        SegRow {
            label: I18n.t("Animation"); desc: I18n.t("How the workspaces move when you switch")
            options: [ { label: I18n.t("Bouncy"), value: "bouncy" }, { label: I18n.t("Smooth"), value: "smooth" }, { label: I18n.t("Snappy"), value: "snappy" } ]
            dflt: "bouncy"; current: page.anim
            onChosen: function(x) { page.setv("ws_anim", x) }
        }
        SegRow {
            label: I18n.t("How many")
            desc: I18n.t("How many are always shown (more appear when you use them)")
            options: [ { label: "4", value: "4" }, { label: "5", value: "5" }, { label: "6", value: "6" }, { label: "8", value: "8" } ]
            dflt: "5"; current: String(page.v("workspaces", 5))
            onChosen: function(x) { page.setv("workspaces", Number(x)) }
        }

        // ---------- size and behavior ----------
        // ---------- the battery ----------
        SectionTitle { id: secBatt; text: I18n.t("Battery"); sub: page.laptop ? I18n.t("How the battery looks on the bar and in the dock. A click on it opens its menu: power modes, brightness and more.") : I18n.t("How the battery looks on the bar. This computer has none, so it shows on laptops only.") }
        Grid {
            id: bg
            width: parent.width
            columns: width > 900 ? 4 : 3
            spacing: 10
            Repeater {
                model: [{ k: "pixel", n: "Number inside" }, { k: "capsule", n: "Capsule" }, { k: "ring", n: "Ring" }, { k: "upright", n: "Upright" },
                        { k: "outline", n: "Outline" }, { k: "segments", n: "Segments" }, { k: "number", n: "Number only" }]
                delegate: Rectangle {
                    id: bt
                    required property var modelData
                    readonly property bool on: page.v("batt_style", "pixel") === modelData.k
                    width: (bg.width - (bg.columns - 1) * 10) / bg.columns; height: 116
                    radius: M3.sq ? 0 : M3.rk * (btm.pressed ? M3.rM : M3.rL)
                    color: on ? M3.secondaryContainer : (btm.containsMouse ? M3.cardHi : M3.card)
                    border.width: on ? 2 : 0; border.color: M3.primary
                    Behavior on color { ColorAnimation { duration: 160 } }
                    Behavior on radius { NumberAnimation { duration: M3.d(200) } }
                    // on the bar: as it is now, and while it charges
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter; y: 16; width: bi1.width + bi2.width + 46; height: 42; radius: M3.sq ? 0 : M3.rk * 21; color: "#101314"
                        BattIcon { id: bi1; x: 15; anchors.verticalCenter: parent.verticalCenter; s: 19; kind: bt.modelData.k; pct: page.battPct; accent: page.battAccent; signs: page.v("batt_tint", "theme") === "signs" }
                        BattIcon { id: bi2; x: bi1.width + 31; anchors.verticalCenter: parent.verticalCenter; s: 19; kind: bt.modelData.k; pct: 45; charging: true; accent: page.battAccent; signs: page.v("batt_tint", "theme") === "signs" }
                    }
                    T { anchors.horizontalCenter: parent.horizontalCenter; y: 78; text: I18n.t(bt.modelData.n); font.pixelSize: 13; font.weight: Font.DemiBold; color: bt.on ? M3.inkSecondaryC : M3.ink }
                    MouseArea { id: btm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.setv("batt_style", bt.modelData.k) }
                }
            }
        }
        SegRow {
            label: I18n.t("Battery color")
            desc: I18n.t("In the color of your wallpaper, also while it charges. Nearly empty is always red")
            options: [{ label: I18n.t("Wallpaper"), value: "theme" }, { label: I18n.t("White"), value: "white" }, { label: I18n.t("Green while charging"), value: "signs" }]
            current: page.v("batt_tint", "theme")
            onChosen: function(x) { page.setv("batt_tint", x) }
        }

        SectionTitle { id: secSize; text: I18n.t("Size and behavior") }
        ToggleRow {
            label: I18n.t("Auto-hide")
            desc: I18n.t("The bar slides away and windows get the space; point at the screen edge to bring it back")
            dflt: false; checked: page.v("autohide", false) === true
            onToggled: function(x) { page.setv("autohide", x ? "on" : "off") }
        }
        ToggleRow {
            label: I18n.t("Shadow")
            desc: I18n.t("A soft shadow under the bar so it floats above the wallpaper")
            dflt: true; checked: page.v("shadow", true) !== false
            onToggled: function(x) { page.setv("shadow", x ? "on" : "off") }
        }
        SegRow {
            label: I18n.t("App icon by the title")
            desc: I18n.t("The icon of the window's app, next to its title (the Window title module)")
            options: [ { label: I18n.t("Left"), value: "left" }, { label: I18n.t("Right"), value: "right" }, { label: I18n.t("Off"), value: "off" } ]
            dflt: "right"; current: page.v("title_icon", "right")
            onChosen: function(x) { page.setv("title_icon", x) }
        }
        SegRow {
            label: I18n.t("Position")
            desc: I18n.t("Which edge of the screen. Left and right: a standing bar (it has no window title)")
            options: [ { label: I18n.t("Top"), value: "top" }, { label: I18n.t("Bottom"), value: "bottom" }, { label: I18n.t("Left"), value: "left" }, { label: I18n.t("Right"), value: "right" } ]
            dflt: "top"; current: page.v("position", "top")
            onChosen: function(x) { page.setv("position", x) }
        }
        SegRow {
            label: I18n.t("Size")
            desc: I18n.t("How tall the bar is")
            options: [ { label: I18n.t("Compact"), value: "32" }, { label: I18n.t("Normal"), value: "38" }, { label: I18n.t("Large"), value: "46" } ]
            current: String(page.v("height", 38))
            onChosen: function(x) { page.setv("height", x) }
        }
        SliderRow {
            label: I18n.t("Tray icon size")
            desc: I18n.t("How big the app icons in the tray are")
            from: 12; to: 28; step: 1; decimals: 0
            dflt: 18; value: page.v("tray_size", 18)
            onCommitted: function(x) { page.setv("tray_size", Math.round(x)) }
        }
        SliderRow {
            label: I18n.t("Transparency")
            desc: I18n.t("Lower is more see-through. Blur sits behind it when blur is on")
            from: 0.3; to: 1; step: 0.02; decimals: 2
            dflt: 0.72; value: page.v("opacity", 0.72)
            onCommitted: function(x) { page.setv("opacity", x.toFixed(2)) }
        }
        ToggleRow {
            label: I18n.t("Seconds")
            desc: I18n.t("Show seconds in the clock")
            dflt: false; checked: page.v("seconds", false) === true
            onToggled: function(x) { page.setv("seconds", x) }
        }

        // ---------- launcher icon ----------
        SectionTitle { id: secLogo; text: I18n.t("Launcher icon") }
        T { kind: "reading"; text: I18n.t("The button that opens the launcher. Auto picks the logo of the system you run."); color: M3.inkDim; font.pixelSize: 12 }
        Flow {
            width: parent.width
            spacing: 8
            Repeater {
                model: page.logos
                delegate: Rectangle {
                    readonly property bool sel: page.v("logo", "auto") === modelData[0]
                    width: 78; height: 72; radius: M3.sq ? 0 : M3.rk * (14)
                    color: sel ? M3.primary : (lgm.containsMouse ? M3.cardHi : M3.card)
                    border.width: 1; border.color: sel ? M3.primary : M3.outlineVariant
                    scale: lgm.pressed ? 0.94 : 1
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on scale { NumberAnimation { duration: 100 } }
                    AtomLogo { visible: modelData[2] === -1; hot: parent.sel ? M3.inkPrimary : Qt.lighter(M3.primary, 1.25); warm: parent.sel ? M3.inkPrimary : M3.primary; cool: hot; anchors.horizontalCenter: parent.horizontalCenter; y: 6; size: 40; running: lgm.containsMouse }
                    Item { visible: modelData[2] === -2; anchors.horizontalCenter: parent.horizontalCenter; y: 10; width: 34; height: 34
                        Canvas { anchors.fill: parent; onPaint: { const c = getContext("2d"); c.reset(); c.fillStyle = "#eef0fa"; c.beginPath(); c.arc(17, 17, 11, 0, Math.PI * 2); c.fill()
                            c.globalCompositeOperation = "destination-out"; c.beginPath(); c.arc(21.5, 14.5, 9.5, 0, Math.PI * 2); c.fill() } } }
                    T { visible: modelData[2] >= 0; scaled: false; kind: modelData[2] === 0 ? "" : "icon"; anchors.horizontalCenter: parent.horizontalCenter; y: 12
                        text: modelData[2] === 0 ? "AUTO" : (modelData[2] > 0 ? String.fromCodePoint(modelData[2]) : "")
                        font.pixelSize: modelData[2] === 0 ? 13 : 24; font.bold: modelData[2] === 0
                        color: parent.sel ? M3.inkPrimary : M3.ink }
                    T { anchors.horizontalCenter: parent.horizontalCenter; y: 48; text: I18n.t(modelData[1]); font.pixelSize: 10
                        color: parent.sel ? M3.inkPrimary : M3.inkDim; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight }
                    MouseArea { id: lgm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.setv("logo", modelData[0]) }
                }
            }
        }
        // the colors of the black hole / moon
        Column {
            visible: page.v("logo", "auto") === "atom" || page.v("logo", "auto") === "moon"
            width: parent.width
            spacing: 8
            topPadding: 6
            T { text: I18n.t("Logo color"); font.pixelSize: 14; font.weight: Font.Medium }
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: [["default", "Default", "#ffb35c", "#a46bff"], ["white", "White", "#ffffff", "#9c9caa"],
                            ["gold", "Gold", "#ffb35c", "#ff8a3d"], ["ice", "Ice", "#7fd0ff", "#3d6bff"],
                            ["rose", "Rose", "#ff7aa8", "#8a3dff"], ["violet", "Violet", "#b58cff", "#5b3dff"],
                            ["theme", "Theme", M3.primary, M3.primaryContainer]]
                    delegate: Rectangle {
                        readonly property bool sel: page.v("logo_color", "default") === modelData[0]
                        width: lc.implicitWidth + 48; height: 36; radius: M3.sq ? 0 : M3.rk * (18)
                        color: sel ? M3.primary : (lcm.containsMouse ? M3.cardHi : M3.card)
                        border.width: 1; border.color: sel ? M3.primary : M3.outlineVariant
                        Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; radius: M3.sq ? 0 : M3.rk * (9)
                            gradient: Gradient { GradientStop { position: 0; color: modelData[2] } GradientStop { position: 1; color: modelData[3] } } }
                        T { id: lc; x: 36; anchors.verticalCenter: parent.verticalCenter; text: I18n.t(modelData[1]); font.pixelSize: 12
                            color: parent.sel ? M3.inkPrimary : M3.ink }
                        MouseArea { id: lcm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.setv("logo_color", modelData[0]) }
                    }
                }
            }
        }
        ToggleRow {
            visible: page.v("logo", "auto") === "atom"
            label: I18n.t("The atom lives with your computer")
            desc: I18n.t("Its electrons run faster when the processor works, and its nucleus beats with your music")
            dflt: true; checked: page.v("logo_live", true) !== false
            onToggled: function(x) { page.setv("logo_live", x ? "on" : "off") }
        }
        ToggleRow {
            visible: ["atom", "moon"].indexOf(page.v("logo", "auto")) >= 0
            label: I18n.t("The logo moves all the time")
            desc: I18n.t("Off: the atom and the moon move while the pointer is on them. On, the bar is drawn again every frame of the screen")
            dflt: false; checked: page.v("logo_move", false) === true
            onToggled: function(x) { page.setv("logo_move", x ? "on" : "off") }
        }

    }
}
