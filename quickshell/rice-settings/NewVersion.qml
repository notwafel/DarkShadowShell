import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

// Update Center > What's new in my version opens the optional walkthrough. A version without slides opens the changelog.
Item {
    id: nv
    anchors.fill: parent
    z: 90
    property var info: ({ version: "", show: false, items: [] })
    property var slides: []
    property bool open: false
    property bool wait: false                // it is due, as soon as the window is on the screen
    property int at: 0                       // 0: the welcome, then the slides
    property int dir: 1
    readonly property var cur: at > 0 && at <= slides.length ? slides[at - 1] : null
    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: nv.open ? 520 : 320; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] } }
    visible: t > 0.001
    signal list()

    Process {
        id: infoP
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-update\" whatsnew 2>/dev/null; echo; tr -d '\\n' < \"$1\"; echo; \"$HOME/.local/bin/rice-sddm\" state 2>/dev/null", "_", Quickshell.shellDir + "/whatsnew.json"]
        stdout: StdioCollector { onStreamFinished: {
            const l = text.split("\n").filter(function(x) { return x.trim() !== "" })
            let d = {}
            try { nv.info = JSON.parse(l[0]) } catch (e) { return }
            try { d = JSON.parse(l[1]) } catch (e) { }
            let sd = {}; try { sd = JSON.parse(l[2]) } catch (e) { }
            // the login screen only where SDDM is
            nv.slides = d.version === nv.info.version ? d.slides.filter(function(x) { return x.need !== "sddm" || (sd.sddm === true && sd.nixos !== true) }) : []
            if (nv.slides.length === 0) { nv.list(); return }
            if (Prefs.shown) nv.start(); else nv.wait = true
        } }
    }
    Connections { target: Prefs; function onShownChanged() { if (Prefs.shown && nv.wait) { nv.wait = false; nv.start() } } }
    function start() { at = 0; dir = 1; open = true; atom.replay(); hello.restart(); keys.forceActiveFocus(); Sfx.play("intro/tip") }
    function showNow() { infoP.running = true }
    function go(i) { if (i < 0 || i === at) return; if (i > slides.length) { close(); return } dir = i > at ? 1 : -1; at = i; tick = 0; Sfx.play("intro/tip"); swap.restart() }
    function close() { if (!open) return; open = false; Sfx.play("done"); Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-update", "whatsnew-seen"]) }
    function tryIt(s) {
        if (s.page !== undefined) { close(); Prefs.win.page = s.page; return }
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/\"" + s["try"]])
        if (s.art === "widgets") { close(); Prefs.win.closeNow() }
    }
    // the words of a part come in after the picture has turned
    property real w: 1
    SequentialAnimation { id: swap; PropertyAction { target: nv; property: "w"; value: 0 } NumberAnimation { target: nv; property: "w"; to: 1; duration: 620; easing.type: Easing.OutCubic } }
    property real h: 0
    SequentialAnimation { id: hello; PropertyAction { target: nv; property: "h"; value: 0 } PauseAnimation { duration: 650 } NumberAnimation { target: nv; property: "h"; to: 1; duration: 900; easing.type: Easing.OutCubic } }
    function part(v, a, b) { return Math.max(0, Math.min(1, (v - a) / (b - a))) }

    Rectangle { anchors.fill: parent; color: M3.surfaceLowest; opacity: nv.t; MouseArea { anchors.fill: parent; hoverEnabled: true; onWheel: function(e) { } } }
    RollShapes { running: nv.open; opacity: nv.t; from: 0; big: 0.55; strong: 0.6 }
    Item { id: keys; focus: nv.open
        Keys.onRightPressed: nv.go(nv.at + 1); Keys.onLeftPressed: nv.go(nv.at - 1); Keys.onReturnPressed: nv.go(nv.at + 1); Keys.onEnterPressed: nv.go(nv.at + 1); Keys.onEscapePressed: nv.close() }

    Item {
        id: stage
        anchors.fill: parent
        opacity: nv.t; scale: 0.96 + 0.04 * nv.t

        // ---------- the atom: big in the middle, then small in the corner ----------
        AtomLogo {
            id: atom
            size: 330; intro: true; running: nv.open
            readonly property real k: nv.at === 0 ? 1 : 0.24
            transformOrigin: Item.TopLeft
            scale: k; x: nv.at === 0 ? (stage.width - 330) / 2 : 30; y: nv.at === 0 ? stage.height * 0.5 - 330 + 20 : 22
            Behavior on scale { NumberAnimation { duration: 700; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
            Behavior on x { enabled: nv.open; NumberAnimation { duration: 700; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
            Behavior on y { enabled: nv.open; NumberAnimation { duration: 700; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
        }
        // ---------- hello ----------
        Column {
            visible: opacity > 0.01
            opacity: nv.at === 0 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 260 } }
            anchors.horizontalCenter: parent.horizontalCenter; y: stage.height * 0.5 + 34; width: Math.min(parent.width - 80, 720); spacing: 12
            T { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; kind: "title"; text: I18n.t("Welcome to a new Reimagined version of DarkShadowShell!"); font.pixelSize: 34; font.weight: Font.DemiBold; opacity: nv.part(nv.h, 0, 0.5); transform: Translate { y: (1 - nv.part(nv.h, 0, 0.5)) * 24 } }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; spacing: 8; topPadding: 4
                Repeater {
                    model: [["", "V" + nv.info.version], ["speed", I18n.t("Performance")], ["brush", I18n.t("Looks")], ["auto_awesome", I18n.t("New features")]]
                    delegate: Rectangle { id: hc; required property var modelData; required property int index; readonly property real q: nv.part(nv.h, 0.25 + index * 0.1, 0.6 + index * 0.1)
                        width: hr.width + 28; height: 34; radius: M3.sq ? 0 : M3.rk * 17; color: index === 0 ? M3.primary : M3.secondaryContainer; opacity: q; scale: 0.7 + 0.3 * q
                        Row { id: hr; anchors.centerIn: parent; spacing: 7
                            Icon { visible: hc.modelData[0] !== ""; anchors.verticalCenter: parent.verticalCenter; size: 16; name: hc.modelData[0]; glyph: ""; color: M3.inkSecondaryC }
                            T { anchors.verticalCenter: parent.verticalCenter; text: hc.modelData[1]; font.pixelSize: 13; font.weight: Font.DemiBold; color: hc.index === 0 ? M3.inkPrimary : M3.inkSecondaryC } } }
                }
            }
            Item { width: 1; height: 8 }
            Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 10; opacity: nv.part(nv.h, 0.65, 1)
                Btn { text: I18n.t("Skip"); variant: "text"; onClicked: nv.close() }
                Btn { text: I18n.t("Show me what is new"); sym: "arrow_forward"; icon: "\uf061"; primary: true; onClicked: nv.go(1) } }
        }
        // ---------- a part ----------
        Item {
            id: pg
            visible: nv.at > 0
            anchors.fill: parent; anchors.topMargin: 112; anchors.bottomMargin: 96; anchors.leftMargin: 44; anchors.rightMargin: 44
            readonly property var s: nv.cur || ({ kind: "", title: "", body: "", points: [], art: "" })
            Rectangle {
                id: pic
                width: Math.round(parent.width * 0.5); height: parent.height; radius: M3.sq ? 0 : M3.rk * 36; color: M3.primaryContainer
                // round corners for what is drawn in it too
                layer.enabled: !M3.sq
                layer.effect: MultiEffect { maskEnabled: true; maskSource: picM; maskThresholdMin: 0.5; maskSpreadAtMin: 1; autoPaddingEnabled: false }
                opacity: nv.part(nv.w, 0, 0.4); transform: Translate { x: (1 - nv.part(nv.w, 0, 0.7)) * 70 * nv.dir }
                Loader { anchors.centerIn: parent; active: nv.at > 0 && nv.visible; sourceComponent: ({ scroll: aScroll, bar: aBar, ws: aWs, glass: aGlass, lock: aLock, widgets: aWidgets, login: aLogin, trans: aTrans, hud: aHud, keys: aKeys, emoji: aEmoji, find: aFind, eq: aEq, time: aTime })[pg.s.art] || null }
            }
            Rectangle { id: picM; width: pic.width; height: pic.height; radius: pic.radius; visible: false; layer.enabled: true }
            Column {
                anchors.left: pic.right; anchors.leftMargin: 40; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 14
                component Rise: Item { default property alias it: rh.data; property int nth: 0; readonly property real q: nv.part(nv.w, 0.16 + nth * 0.07, 0.58 + nth * 0.07); width: parent.width; height: rh.childrenRect.height; opacity: q; transform: Translate { y: (1 - q) * 22 } Item { id: rh; width: parent.width; height: childrenRect.height } }
                Rise { nth: 0; Rectangle { width: kr.width + 26; height: 32; radius: M3.sq ? 0 : M3.rk * 16; color: M3.primary
                    Row { id: kr; anchors.centerIn: parent; spacing: 7
                        Icon { anchors.verticalCenter: parent.verticalCenter; size: 15; glyph: ""; color: M3.inkPrimary; name: ({ Performance: "speed", Looks: "brush" })[pg.s.kind] || "auto_awesome" }
                        T { anchors.verticalCenter: parent.verticalCenter; text: I18n.t(pg.s.kind); font.pixelSize: 12; font.weight: Font.Bold; color: M3.inkPrimary } } } }
                Rise { nth: 1; T { width: parent.width; wrapMode: Text.WordWrap; kind: "title"; text: I18n.t(pg.s.title); font.pixelSize: 32; font.weight: Font.DemiBold; lineHeight: 1.02 } }
                Rise { nth: 2; T { width: parent.width; wrapMode: Text.WordWrap; kind: "reading"; text: I18n.t(pg.s.body); font.pixelSize: 15; color: M3.inkDim; lineHeight: 1.25 } }
                Repeater { model: pg.s.points || []
                    delegate: Rise { id: po; required property string modelData; required property int index; nth: 3 + index
                        Row { spacing: 11; Rectangle { width: 24; height: 24; radius: M3.sq ? 0 : M3.rk * 12; color: M3.secondaryContainer; Icon { anchors.centerIn: parent; name: "check"; glyph: "\uf00c"; size: 14; color: M3.inkSecondaryC } }
                            T { anchors.verticalCenter: parent.verticalCenter; text: I18n.t(po.modelData); font.pixelSize: 14 } } } }
                Rise { nth: 6; visible: pg.s.page !== undefined || pg.s["try"] !== undefined; Btn { text: I18n.t("Try it"); sym: "play_circle"; icon: "\uf04b"; onClicked: nv.tryIt(pg.s) } }
            }
        }
        // ---------- the way through ----------
        Row {
            visible: nv.at > 0; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 46; spacing: 7
            Repeater { model: nv.slides.length
                delegate: Rectangle { required property int index; readonly property bool on: nv.at === index + 1; width: on ? 34 : 10; height: 10; radius: M3.sq ? 0 : M3.rk * 5; color: on ? M3.primary : (index + 1 < nv.at ? M3.primaryContainer : M3.surfaceHighest)
                    Behavior on width { NumberAnimation { duration: 340; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 200 } }
                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: nv.go(index + 1) } } }
        }
        Btn { visible: nv.at > 0; x: 44; anchors.bottom: parent.bottom; anchors.bottomMargin: 32; variant: "text"; text: I18n.t("Skip"); onClicked: nv.close() }
        Row { visible: nv.at > 0; anchors.right: parent.right; anchors.rightMargin: 44; anchors.bottom: parent.bottom; anchors.bottomMargin: 32; spacing: 8
            Btn { text: I18n.t("Back"); sym: "arrow_back"; icon: "\uf060"; onClicked: nv.go(nv.at - 1) }
            Btn { primary: true; text: nv.at === nv.slides.length ? I18n.t("Have fun") : I18n.t("Next"); sym: nv.at === nv.slides.length ? "celebration" : "arrow_forward"; icon: "\uf061"; onClicked: nv.go(nv.at + 1) } }
    }

    // ---------- the pictures ----------
    property int tick: 0
    Timer { interval: 1500; repeat: true; running: nv.open && nv.at > 0; onTriggered: nv.tick++ }
    // a list that glides, notch by notch
    Component { id: aScroll; Item { width: pic.width * 0.66; height: pic.height * 0.8; clip: true
        Column { id: sc; width: parent.width; spacing: 10; y: -((nv.tick % 4) * 128) + 10; Behavior on y { SpringAnimation { spring: 2.2; damping: 0.42; epsilon: 0.3 } }
            Repeater { model: 14; delegate: Rectangle { required property int index; width: sc.width; height: 54; radius: M3.sq ? 0 : M3.rk * 27; color: M3.alpha(M3.surface, 0.62)
                Blob { x: 9; y: 9; width: 36; height: 36; kind: index % 3 ? "circle" : Prefs.accentShape; color: index % 3 ? M3.alpha(M3.primary, 0.4) : M3.primary }
                Rectangle { x: 58; y: 15; width: sc.width * (0.3 + (index * 37 % 30) / 100); height: 9; radius: 4.5; color: M3.alpha(M3.ink, 0.75) }
                Rectangle { x: 58; y: 31; width: sc.width * (0.2 + (index * 53 % 24) / 100); height: 7; radius: 3.5; color: M3.alpha(M3.ink, 0.3) } } } } } }
    // the bar, and a card that pours out of it
    Component { id: aBar; Item { id: ab; width: pic.width; height: pic.height
        readonly property int k: Math.floor(nv.tick / 4) % 3; readonly property bool out: nv.tick % 4 !== 3
        readonly property real mx: width * [0.3, 0.52, 0.72][k]
        Rectangle { width: parent.width; height: 44; color: M3.surface
            Repeater { model: ["graphic_eq", "wifi", "battery_full"]; delegate: Icon { required property string modelData; required property int index; x: ab.width * [0.3, 0.52, 0.72][index] - width / 2; anchors.verticalCenter: parent.verticalCenter; name: modelData; glyph: ""; size: 20; color: ab.k === index ? M3.primary : M3.ink } } }
        Ear { r: 22; turn: 0; y: 44; fill: M3.surface } Ear { r: 22; turn: 1; x: ab.width - 22; y: 44; fill: M3.surface }
        Rectangle { id: cd; readonly property real f: ab.out ? 1 : 0; property real g: f; Behavior on g { NumberAnimation { duration: ab.out ? 760 : 320; easing.type: ab.out ? Easing.OutBack : Easing.InCubic; easing.overshoot: 0.9 } }
            width: 60 + (ab.width * 0.52 - 60) * Math.max(0, g); height: Math.max(0, ab.height * 0.56 * g); x: Math.max(30, Math.min(ab.width - width - 30, ab.mx - width / 2)); y: 44; color: M3.surface; bottomLeftRadius: M3.sq ? 0 : M3.rk * Math.min(28, height / 2); bottomRightRadius: bottomLeftRadius; clip: true
            Column { anchors.horizontalCenter: parent.horizontalCenter; y: 20; width: ab.width * 0.52 - 40; spacing: 12; opacity: Math.max(0, cd.g * 2 - 1)
                Rectangle { width: parent.width * 0.72; height: 30; radius: M3.sq ? 0 : M3.rk * 15; color: M3.primary }
                WavyBar { width: parent.width; height: 20; value: 0.62; running: nv.open }
                Repeater { model: 3; Rectangle { required property int index; width: parent.width; height: 36; radius: M3.sq ? 0 : M3.rk * 18; color: index === 0 ? M3.primaryContainer : M3.surfaceHigh; Rectangle { x: 6; y: 6; width: 24; height: 24; radius: M3.sq ? 0 : M3.rk * 12; color: index === 0 ? M3.primary : M3.secondaryContainer } } } } }
        Ear { visible: cd.height > 20; r: 20; turn: 1; x: cd.x - 20; y: 44; fill: M3.surface } Ear { visible: cd.height > 20; r: 20; turn: 0; x: cd.x + cd.width; y: 44; fill: M3.surface } } }
    // the three workspaces
    Component { id: aWs; Column { id: wsC; spacing: 34; readonly property int a: [0, 2, 1, 4, 3][nv.tick % 5]; readonly property var o: [true, true, false, true, true]
        component Pill2: Rectangle { default property alias it: hold2.data; width: hold2.childrenRect.width + 44; height: 78; radius: M3.sq ? 0 : M3.rk * 39; color: M3.surfaceLowest; anchors.horizontalCenter: parent.horizontalCenter; Item { id: hold2; anchors.centerIn: parent; width: childrenRect.width; height: childrenRect.height } }
        Pill2 { WsNumbers { u: 46; act: wsC.a; occ: wsC.o; acc: M3.primary; ink: M3.inkPrimary; fg: M3.ink; dim: M3.inkDim; cont: M3.surfaceHighest; sq: M3.sq; rk: M3.rk; shape: Prefs.accentShape; family: Fonts.main; dur: 420 } }
        Pill2 { WsLetters { u: 46; act: wsC.a; occ: wsC.o; acc: M3.primary; ink: M3.inkPrimary; fg: M3.ink; dim: M3.inkDim; cont: M3.surfaceHighest; sq: M3.sq; rk: M3.rk; family: Fonts.main; dur: 420 } }
        Pill2 { WsPac { u: 48; act: wsC.a; occ: wsC.o; acc: M3.primary; ink: M3.inkPrimary; fg: M3.ink; dim: M3.inkDim; sq: M3.sq; rk: M3.rk; dur: 420 } } } }
    // glass that slides over shapes
    Component { id: aGlass; Item { id: ag; width: pic.width; height: pic.height
        Item { id: agB; anchors.fill: parent
            Rectangle { anchors.fill: parent; color: M3.primaryContainer }
            Blob { x: ag.width * 0.1; y: ag.height * 0.12; width: ag.width * 0.42; height: width; kind: Prefs.accentShape; color: M3.primary; RotationAnimator on rotation { from: 0; to: 360; duration: 26000; loops: Animation.Infinite; running: nv.open } }
            Rectangle { x: ag.width * 0.5; y: ag.height * 0.46; width: ag.width * 0.34; height: width; radius: M3.sq ? 0 : M3.rk * 50; rotation: 18; color: M3.tertiary } }
        MultiEffect { id: agS; anchors.fill: parent; visible: false; source: agB; blurEnabled: true; blurMax: 64; blur: 0.9; autoPaddingEnabled: false; layer.enabled: true }
        Item { id: agG; width: ag.width * 0.56; height: ag.height * 0.42; property real f: nv.tick % 2; Behavior on f { NumberAnimation { duration: 1400; easing.type: Easing.InOutCubic } }
            x: ag.width * (0.08 + 0.3 * f); y: ag.height * (0.2 + 0.24 * f)
            Rectangle { id: agM; anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * 34; visible: false; layer.enabled: true }
            ShaderEffectSource { id: agC; anchors.fill: parent; visible: false; sourceItem: agS; sourceRect: Qt.rect(agG.x, agG.y, agG.width, agG.height) }
            MultiEffect { anchors.fill: parent; source: agC; maskEnabled: true; maskSource: agM; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
            Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * 34; color: M3.alpha(M3.surface, 0.42); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.16)
                Column { x: 24; y: 24; spacing: 12; Rectangle { width: agG.width * 0.5; height: 12; radius: 6; color: M3.ink } Rectangle { width: agG.width * 0.7; height: 9; radius: 4.5; color: M3.alpha(M3.ink, 0.45) } Rectangle { width: agG.width * 0.6; height: 9; radius: 4.5; color: M3.alpha(M3.ink, 0.45) } } } } } }
    // the drawn clock and who wrote
    Component { id: aLock; Item { id: al; width: pic.width; height: pic.height
        property date d: new Date()
        Timer { interval: 1500; repeat: true; running: nv.open; onTriggered: al.d = new Date(al.d.getTime() + 60000 * 7) }
        function two(v) { return (v < 10 ? "0" : "") + v }
        Digits { anchors.horizontalCenter: parent.horizontalCenter; y: al.height * 0.12; text: al.two(al.d.getHours()) + al.two(al.d.getMinutes()); look: "line"; tall: 2.6; size: Math.round(Math.min(al.height * 0.36, al.width * 0.42)); colA: M3.primary; colB: M3.ink }
        Column { x: 26; anchors.bottom: parent.bottom; anchors.bottomMargin: 28; spacing: 8
            Repeater { model: 3; delegate: Rectangle { required property int index; width: al.width * 0.5; height: 42; radius: M3.sq ? 0 : M3.rk * 21; color: M3.alpha(M3.surface, 0.6); Blob { x: 7; y: 7; width: 28; height: 28; kind: "circle"; color: index ? M3.secondaryContainer : M3.primary } Rectangle { x: 46; y: 16; width: al.width * (0.2 - index * 0.03); height: 9; radius: 4.5; color: M3.alpha(M3.ink, 0.8) } } } } } }
    // the login screen: the clock, a face, the field that opens and what you type
    Component { id: aLogin; Item { id: ag2; width: pic.width; height: pic.height; readonly property int st: nv.tick % 4; readonly property bool inn: st > 0
        Blob { x: ag2.width * 0.5; y: ag2.height * 0.42; width: ag2.width * 0.7; height: width; kind: "puffy"; color: M3.alpha(M3.primary, 0.16) }
        Digits { id: ld; text: Qt.formatTime(new Date(), "HHmm"); look: "line"; tall: 2; size: Math.round(ag2.height * 0.3); colA: M3.primary; colB: M3.ink; x: (ag2.width - width) / 2; y: ag2.height * (ag2.inn ? 0.02 : 0.2); scale: ag2.inn ? 0.26 : Math.min(1, ag2.width * 0.8 / width)
            Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutExpo } } Behavior on scale { NumberAnimation { duration: 620; easing.type: Easing.OutExpo } } }
        Item { width: 92; height: 92; anchors.horizontalCenter: parent.horizontalCenter; y: ag2.height * 0.38; opacity: ag2.inn ? 1 : 0; scale: ag2.inn ? 1 : 0.6; Behavior on opacity { NumberAnimation { duration: 300 } } Behavior on scale { NumberAnimation { duration: 520; easing.type: Easing.OutBack } }
            Blob { anchors.fill: parent; kind: Prefs.accentShape; color: M3.primary } Icon { anchors.centerIn: parent; name: "person"; glyph: "\uf007"; size: 40; color: M3.inkPrimary } }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: ag2.height * 0.64; height: 50; width: ag2.inn ? ag2.width * 0.62 : 50; radius: M3.sq ? 0 : M3.rk * 25; color: M3.alpha(M3.surface, 0.62); opacity: ag2.inn ? 1 : 0; Behavior on width { NumberAnimation { duration: 560; easing.type: Easing.OutExpo } } Behavior on opacity { NumberAnimation { duration: 260 } }
            Row { anchors.verticalCenter: parent.verticalCenter; anchors.horizontalCenter: parent.horizontalCenter; anchors.horizontalCenterOffset: -20; spacing: 7
                Repeater { model: ["cookie6", "clover", "verysunny", "pentagon", "heart"]; Blob { required property string modelData; required property int index; width: 17; height: 17; kind: modelData; color: index % 3 === 1 ? M3.ink : M3.primary; scale: ag2.st > 1 ? 1 : 0; Behavior on scale { SequentialAnimation { PauseAnimation { duration: index * 110 } NumberAnimation { duration: 380; easing.type: Easing.OutBack } } } } } }
            Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; radius: M3.sq ? 0 : M3.rk * (ag2.st > 1 ? 19 : 13); color: ag2.st > 1 ? M3.primary : M3.surfaceHigh; Behavior on color { ColorAnimation { duration: 240 } } Icon { anchors.centerIn: parent; name: "arrow_forward"; glyph: "\uf061"; size: 18; color: ag2.st > 1 ? M3.inkPrimary : M3.ink } } } } }
    // our own wallpaper animations, one after another
    Component { id: aTrans; Item { id: tw; width: pic.width; height: pic.height
        readonly property var ways: [[5, "Atom"], [3, "Drops"], [4, "Water"], [1, "Curtain"], [2, "Clock hand"], [0, "Blades"], [6, "Ink"]]
        property int n: 0
        property real t: 0
        component Hills: Item { id: hi; property color sky: "#000"; property color sun: "#fff"; property color hill: "#888"; property real sx: 0.7; width: tw.width; height: tw.height; clip: true
            Rectangle { anchors.fill: parent; color: hi.sky }
            Rectangle { width: hi.width * 0.26; height: width; radius: width / 2; x: hi.width * hi.sx; y: hi.height * 0.2; color: hi.sun }
            Blob { width: hi.width * 1.2; height: width; x: -hi.width * 0.4; y: hi.height * 0.56; kind: "circle"; color: Qt.darker(hi.hill, 1.25) }
            Blob { width: hi.width * 1.3; height: width; x: hi.width * 0.22; y: hi.height * 0.68; kind: "circle"; color: hi.hill } }
        Hills { id: h0; visible: false; sky: M3.primaryContainer; sun: M3.primary; hill: M3.secondaryContainer }
        Hills { id: h1; visible: false; sky: M3.tertiary; sun: M3.surfaceLowest; hill: M3.primary; sx: 0.16 }
        ShaderEffectSource { id: s0; sourceItem: h0; visible: false; width: 1; height: 1 }
        ShaderEffectSource { id: s1; sourceItem: h1; visible: false; width: 1; height: 1 }
        ShaderEffectSource { anchors.fill: parent; sourceItem: tw.n % 2 ? h1 : h0 }
        ShaderEffect { anchors.fill: parent; fragmentShader: Qt.resolvedUrl("wallfx.frag.qsb")
            property var source: tw.n % 2 ? s0 : s1
            property real t: tw.t; property real style: tw.ways[tw.n % 7][0]; property real asp: width / Math.max(1, height); property real seed: 0.37 + tw.n
            property point at: Qt.point(0.5, 0.45); property color glow: M3.primary; property real rnd: 0; property point sc: Qt.point(1, 1) }
        SequentialAnimation { running: nv.open; loops: Animation.Infinite
            NumberAnimation { target: tw; property: "t"; from: 0; to: 1; duration: 1700 }
            PauseAnimation { duration: 700 }
            ScriptAction { script: { tw.n++; tw.t = 0 } } }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 26; width: an.width + 32; height: 36; radius: M3.sq ? 0 : M3.rk * 18; color: M3.surface
            T { id: an; anchors.centerIn: parent; text: I18n.t(tw.ways[tw.n % 7][1]); font.pixelSize: 14; font.weight: Font.DemiBold } } } }
    // the performance overlay, with numbers that live
    Component { id: aHud; Item { id: ah; width: pic.width; height: pic.height
        readonly property int f: 141 + (nv.tick * 7) % 11
        Blob { anchors.centerIn: parent; width: parent.width * 0.92; height: width; kind: "cookie6"; color: M3.alpha(M3.primary, 0.2) }
        HudPerf { anchors.centerIn: parent; size: 1.25; back: 0.86; accent: M3.primary; font: Fonts.main; numFont: Fonts.numbers; sharp: M3.sq; rk: M3.rk
            items: ["fps", "graph", "gpu", "gtemp", "cpu", "ctemp", "vram", "ram"]
            d: ({ fps: ah.f, gpu: 92 + nv.tick % 5, gtemp: 64 + nv.tick % 3, cpu: 31 + (nv.tick * 5) % 9, ctemp: 58 + nv.tick % 4, vram: 5.8, vramt: 8, ram: 11.2, ramt: 32 })
            frames: { const o = []; for (let i = 0; i < 60; i++) o.push(6.9 + 1.1 * Math.sin((i + nv.tick * 6) * 0.7) + ((i + nv.tick * 6) % 23 === 0 ? 5 : 0)); return o } } } }
    // the keys, pressed in a little rhythm
    Component { id: aKeys; Item { id: ak; width: pic.width; height: pic.height
        Blob { anchors.centerIn: parent; width: parent.width * 0.92; height: width; kind: "clover"; color: M3.alpha(M3.primary, 0.2) }
        HudKeys { id: akk; anchors.centerIn: parent; size: 1.15; back: 0.86; accent: M3.primary; inkOn: M3.inkPrimary; font: Fonts.main; numFont: Fonts.numbers; sharp: M3.sq; rk: M3.rk; stats: ["kps", "total"]
            keys: [{ c: 32, l: "D", x: 0, y: 0, w: 1 }, { c: 33, l: "F", x: 1, y: 0, w: 1 }, { c: 36, l: "J", x: 2, y: 0, w: 1 }, { c: 37, l: "K", x: 3, y: 0, w: 1 }] }
        property int n: 0
        Timer { interval: 170; repeat: true; running: nv.open; onTriggered: { const s = [32, 36, 33, 37, 33, 36, 32, 37, 36, 33]; akk.feed(s[ak.n % 10], false); ak.n++; akk.feed(s[ak.n % 10], true) } } } }
    // the rope of the equalizer, pulled into another curve again and again
    Component { id: aEq; Item { id: aq; width: pic.width; height: pic.height
        readonly property var sets: [[6, 5.5, 4, 1.5, 0, 0, 0, 0, 0, 0], [-6, -4, -1.5, 0.5, 2, 3, 3.5, 2.5, 0, -1.5], [5, 4.5, 2.5, 0, -2, -2, 0, 2.5, 4, 4.5], [-9, -3, 3, 4, 2, 0, 1, 2, 2.5, 1.5]]
        readonly property var goal: sets[Math.floor(nv.tick / 2) % 4]
        property var from: sets[0]
        property var to: sets[0]
        property real k: 1
        onGoalChanged: { const n = []; for (let i = 0; i < 10; i++) n.push(at(i)); qa.stop(); from = n; to = goal; qa.start() }
        NumberAnimation { id: qa; target: aq; property: "k"; from: 0; to: 1; duration: 900; easing.type: Easing.OutElastic; easing.amplitude: 1; easing.period: 0.62 }
        function at(i) { return from[i] + (to[i] - from[i]) * k }
        readonly property real x0: width * 0.13
        readonly property real st: (width - 2 * x0) / 9
        readonly property var rope: { const o = []; for (let i = 0; i <= 72; i++) { const p = i / 8, a = Math.min(8, Math.floor(p)), t = p - a, s = t * t * (3 - 2 * t); o.push(Qt.point(x0 + p * st, height / 2 - (at(a) + (at(a + 1) - at(a)) * s) * height * 0.032)) } return o }
        Blob { anchors.centerIn: parent; width: parent.width * 0.92; height: width; kind: "sun"; color: M3.alpha(M3.primary, 0.2); rotation: aq.k * 6 }
        Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeWidth: 7; strokeColor: M3.primary; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: aq.rope } } }
        Repeater { model: 10; Rectangle { required property int index; width: 20; height: 20; radius: M3.sq ? 0 : M3.rk * 10; color: M3.primaryContainer; border.width: 5; border.color: M3.primary; x: aq.x0 + index * aq.st - 10; y: aq.height / 2 - aq.at(index) * aq.height * 0.032 - 10 } } } }
    // a week of screen time, day after day
    Component { id: aTime; Item { id: at; width: pic.width; height: pic.height
        readonly property var w: [0.55, 0.8, 0.4, 0.68, 0.95, 0.72, 0.3]
        readonly property int here: nv.tick % 7
        Blob { anchors.centerIn: parent; width: parent.width * 0.92; height: width; kind: "cookie"; color: M3.alpha(M3.primary, 0.2) }
        Row { anchors.centerIn: parent; spacing: at.width * 0.025
            Repeater { model: 7; Item { id: tc; required property int index; readonly property bool on: index === at.here; width: at.width * 0.085; height: at.height * 0.46
                Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * width / 2; color: M3.alpha(M3.surface, 0.6) }
                Rectangle { width: parent.width; height: parent.height * at.w[tc.index] * (tc.on ? 1.05 : 0.94); y: parent.height - height; radius: M3.sq ? 0 : M3.rk * width / 2; color: tc.on ? M3.primary : M3.alpha(M3.primary, 0.42)
                    Behavior on height { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2 } } Behavior on color { ColorAnimation { duration: 260 } } } } } } } }
    // emoji that pop up, another crowd each time
    Component { id: aEmoji; Item { id: ae; width: pic.width; height: pic.height
        readonly property var all: ["😀", "🎉", "🦊", "🍕", "🚀", "🌊", "🎮", "🐧", "🌙", "🍓", "🎧", "🪴", "⚡", "🐸", "🍩", "🧩", "🏔️", "💜", "🦉", "🥐", "🎨", "🛸", "🌻", "🐙", "☕", "🔥", "🍉"]
        Grid { anchors.centerIn: parent; columns: 3; spacing: 16
            Repeater { model: 9; delegate: Rectangle { id: ec; required property int index; readonly property string e: ae.all[(Math.floor(nv.tick / 2) * 9 + index) % 27]; property string now: ""
                width: ae.width * 0.23; height: width; radius: M3.sq ? 0 : M3.rk * width * 0.32; color: M3.alpha(M3.surface, 0.62)
                onEChanged: ep.restart(); Component.onCompleted: ep.restart()
                T { id: et; anchors.centerIn: parent; text: ec.now; font.pixelSize: Math.round(ec.width * 0.5); font.family: "Noto Color Emoji" }
                SequentialAnimation { id: ep; PauseAnimation { duration: ec.index * 45 } NumberAnimation { target: et; property: "scale"; to: 0; duration: 140; easing.type: Easing.InCubic } ScriptAction { script: ec.now = ec.e } NumberAnimation { target: et; property: "scale"; to: 1; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2 } } } } } } }
    // you type keys, and what they do comes up
    Component { id: aFind; Item { id: af; width: pic.width; height: pic.height
        readonly property var qs: [["super + w", "Wallpapers", "wallpaper"], ["super + .", "Emoji", "mood"], ["super + e", "Files", "folder"]]
        readonly property var q: qs[Math.floor(nv.tick / 3) % 3]
        readonly property bool found: nv.tick % 3 > 0
        Column { anchors.centerIn: parent; width: parent.width * 0.76; spacing: 16
            Rectangle { width: parent.width; height: 58; radius: M3.sq ? 0 : M3.rk * 29; color: M3.surface
                Icon { x: 20; anchors.verticalCenter: parent.verticalCenter; name: "search"; glyph: ""; size: 22; color: M3.inkDim }
                T { id: ft; x: 54; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 18; property int c: 0; text: af.q[0].slice(0, c)
                    NumberAnimation on c { id: fc; from: 0; to: 9; duration: 900; running: nv.open }
                    Connections { target: af; function onQChanged() { fc.restart() } } } }
            Rectangle { width: parent.width; height: 112; radius: M3.sq ? 0 : M3.rk * 30; color: M3.primary; opacity: af.found ? 1 : 0; scale: af.found ? 1 : 0.86
                Behavior on opacity { NumberAnimation { duration: 220 } } Behavior on scale { NumberAnimation { duration: 460; easing.type: Easing.OutBack } }
                Row { anchors.centerIn: parent; spacing: 16
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: af.q[2]; glyph: ""; size: 38; color: M3.inkPrimary }
                    T { anchors.verticalCenter: parent.verticalCenter; text: I18n.t(af.q[1]); font.pixelSize: 26; font.weight: Font.DemiBold; color: M3.inkPrimary } } } } } }
    // a few widgets that breathe
    Component { id: aWidgets; Item { id: aw; width: pic.width; height: pic.height
        component Bob: Item { id: bo; property real ph: 0; property real v: 0; transform: Translate { y: 7 * Math.sin(bo.v * Math.PI * 2 + bo.ph) } NumberAnimation on v { from: 0; to: 1; duration: 5200; loops: Animation.Infinite; running: nv.open } }
        Bob { x: aw.width * 0.08; y: aw.height * 0.08; width: aw.width * 0.4; height: width
            Blob { anchors.fill: parent; kind: Prefs.accentShape; color: M3.primary } T { anchors.centerIn: parent; text: "24"; font.pixelSize: Math.round(aw.width * 0.15); font.weight: Font.Bold; color: M3.inkPrimary } }
        Bob { ph: 2; x: aw.width * 0.55; y: aw.height * 0.16; width: aw.width * 0.36; height: width; Blob { anchors.fill: parent; kind: "clover"; color: M3.tertiary } Icon { anchors.centerIn: parent; name: "image"; glyph: "\uf03e"; size: Math.round(aw.width * 0.11); color: M3.surfaceLowest } }
        Bob { ph: 4; x: aw.width * 0.08; y: aw.height * 0.6; width: aw.width * 0.84; height: 84
            Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * 30; color: M3.alpha(M3.surface, 0.66)
                Row { id: awr; x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 6; readonly property int d: nv.tick % 7; readonly property real sm: (parent.width - 28 - 36) / 8.4
                    Repeater { model: 7; Rectangle { required property int index; readonly property bool on: awr.d === index; width: on ? awr.sm * 2.4 : awr.sm; height: 56; radius: M3.sq ? 0 : M3.rk * (on ? 24 : width / 2); color: on ? M3.primary : M3.alpha(M3.ink, 0.1); Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 240 } } T { anchors.centerIn: parent; text: index + 21; font.pixelSize: on ? 22 : 13; font.weight: Font.Bold; color: parent.on ? M3.inkPrimary : M3.ink } } } } } }
    } }
}
