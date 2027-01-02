import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import QtQuick

// The control center grows from the bell on the bar. Where no bar can carry it (none is there, it stands at a side, a film covers it) the
// same card comes out of the edge of the screen by itself. (The tall panel at the right side is gone since V10.)
// V8.10: your tiles on top (CcGrid.qml: the pencil lets you move, stretch, add and remove them), your notifications below.
// (The calendar, the weather and the system are cards of the bar now.)
// It reads anything only while it is open.
PanelWindow {
    screen: Mon.screen
    id: cc
    readonly property var panelRoot: cc       // (for the grid, whose own property has the same name)
    property var shortcutBar: null
    property var nf: null                      // Notifs.qml
    property var attachBar: null
    readonly property bool attached: attachBar !== null
    readonly property var attachedCard: attached ? attachBar.controlCard : null
    readonly property Item hostedPage: attachedCard ? attachedCard.controlLeaf : null
    property var pendingBar: null
    readonly property bool queued: !!pendingBar && !!pendingBar.popNext && pendingBar.popNext.key === "control"
    readonly property bool busy: queued || pre || t > 0.01 || hostedPage !== null
    readonly property rect shelfRect: Qt.rect(side.x, side.y, side.visible ? side.width : 0, side.height)

    function toggleFrom(bar, x) {
        if (!(x >= 0)) x = 0                 // (never "not a number": then no part of the bar was the nearest, and the panel of the past opened)
        if (queued) {
            const sameBar = pendingBar === bar
            hide()
            if (sameBar) return
        }
        if (open && (!attached || attachBar === bar)) { hide(); return }
        if (attached) {
            hide()
            releaseBar()
        }
        const full = Wm.fullOn(bar ? bar.screen : null)
        if (bar && bar.unifiedCards && bar.hostAt(x) && !full) {
            pendingBar = bar
            bar.switchCard(bar.controlCard, "control", function() {
                cc.pendingBar = null
                cc.attachBar = bar
                bar.controlCenter = cc
                bar.toggleControlCard(x)
                cc.syncCard()
            })
            return
        }
        show()
    }
    function syncCard() {
        if (!attachedCard) return
        const active = attachedCard.open && attachedCard.kind === "control"
        open = active
        pre = active
        if (!active && !hostedPage) releaseBar()
    }
    function releaseBar() {
        if (!attachBar) return
        const previous = attachBar
        attachBar = null
        if (previous.controlCenter === cc) previous.controlCenter = null
    }
    Connections {
        target: cc.attachedCard
        function onOpenChanged() { Qt.callLater(cc.syncCard) }
        function onKindChanged() { Qt.callLater(cc.syncCard) }
        function onControlLeafChanged() { Qt.callLater(cc.syncCard) }
    }
    Component.onDestruction: releaseBar()
    // V5.03: the notifications in groups (one per app, the app with the newest first); the groups you opened
    property var openGroups: ({})
    readonly property var groups: {
        if (!nf || !nf.shellMode) return []
        const l = nf.list.slice().reverse()
        const by = {}, out = []
        for (const n of l) {
            const a = String(n.appName || "") || Tr.t("Other")
            if (!by[a]) { by[a] = { app: a, items: [] }; out.push(by[a]) }
            by[a].items.push(n)
        }
        return out
    }
    property bool open: false
    property bool edit: false
    onEditChanged: if (edit) fl.contentY = 0
    property real t: 0
    // t runs evenly in time; every part eases on its own (quick start, long soft landing, like Material 3's
    // emphasized-decelerate), so the panel opens in one smooth wave and closes with a quick, accelerating fade
    // Light mode (slower computers): a quicker opening (fewer frames to draw)
    Behavior on t { NumberAnimation { duration: Look.ms(cc.open ? 720 : 260); easing.type: Easing.Linear } }
    function ease(p) { return 1 - Math.pow(1 - p, 4) }
    readonly property real et: ease(t)
    // each part of the panel comes in a little after the one above it (i = its place, from the top)
    function stg(i) { if (attached) return 1; return ease(Math.max(0, Math.min(1, (cc.t - i * 0.035) / 0.615))) }   // i up to 11
    onOpenChanged: {
        if (!attached) { Look.hush(open ? 760 : 300); t = open ? 1 : 0 }
        if (open) lateT.restart()
        else edit = false
    }
    Timer { id: lateT; interval: 420; onTriggered: cc.refresh() }
    // The standalone catcher maps before the window. An attached card is driven by BarPop.
    property bool pre: false
    function show() {
        if (pre) return
        covered = Wm.fullOn(screen)
        pre = true
        Qt.callLater(function() { if (cc.pre) cc.open = true })
    }
    function hide() {
        if (queued) pendingBar.popNext = null
        pendingBar = null
        if (attached && attachedCard.kind === "control") { attachedCard.close(); return }
        pre = false
        open = false
    }
    onPreChanged: if (!pre && open) open = false
    function away() { if (edit) edit = false; else hide() }
    // V9.1.2: the window is as wide as the panel, not as the screen: this is the screen
    readonly property real sw: screen ? screen.width : 1920

    // ---------- colors: Settings > Notifications > Theme and Transparency ----------
    NPal { id: pal; theme: cc.nf ? cc.nf.theme : "shell"; alpha: cc.nf ? Math.min(1, cc.nf.ccAlpha + 0.04) : 0.9; cardAlpha: Look.tiles }
    readonly property color primary: pal.primary
    readonly property color inkPrimary: pal.inkPrimary
    readonly property color container: pal.container
    readonly property color inkContainer: pal.inkContainer
    readonly property color surface: pal.surface
    readonly property color card: pal.card
    readonly property color cardHi: pal.cardHi
    readonly property color fg: pal.fg
    readonly property color dim: pal.dim

    // ---------- data ----------
    property var sv: ({})
    property string ssid: ""
    property string btDev: ""
    // V9.4.1: the one that asks if there is a screen to dim. This one took any lamp brightnessctl knows (a keyboard light), so on a
    // desktop computer the slider came and went and the tiles under it jumped
    readonly property int bright: Bright.pct
    property bool recording: false
    // V8.40: Clear all: the cards leave one after another, then the list is empty and "All caught up" pops in
    property bool sweep: false
    function clearAll() {
        if (sweep || !nf) return
        sweep = true; sweepT.interval = 330 + Math.min(7, Math.max(0, groups.length - 1)) * 60; sweepT.restart()
    }
    Timer { id: sweepT; onTriggered: { cc.nf.clearAll(); cc.sweep = false } }
    property real recStart: 0
    property var now: new Date()
    readonly property var batt: UPower.displayDevice
    readonly property bool hasBatt: !!batt && batt.isPresent && batt.isLaptopBattery
    readonly property int battPct: batt ? Math.round(batt.percentage * 100) : 0
    readonly property bool charging: !!batt && (batt.state === UPowerDeviceState.Charging || batt.state === UPowerDeviceState.FullyCharged)
    readonly property var wx: BarSvc.wx
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [cc.sink, cc.source] }
    function two(n) { return n < 10 ? "0" + n : "" + n }
    readonly property string recTime: {
        const s = Math.max(0, Math.floor(now.getTime() / 1000 - recStart))
        return two(Math.floor(s / 3600)) + ":" + two(Math.floor(s / 60) % 60) + ":" + two(s % 60)
    }
    Process {
        id: svProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-services\" state 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { try { cc.sv = JSON.parse(text) } catch (e) { } } }
    }
    Process {
        id: netProc
        command: ["bash", "-c", [
            "echo \"ssid=$(nmcli -t -f active,ssid dev wifi 2>/dev/null | sed -n 's/^yes://p' | head -1)\"",
            "echo \"bt=$(bluetoothctl devices Connected 2>/dev/null | head -1 | cut -d' ' -f3-)\""
        ].join("; ")]
        stdout: StdioCollector {
            onStreamFinished: {
                text.split("\n").forEach(function(l) {
                    const i = l.indexOf("="); if (i < 0) return
                    const k = l.substring(0, i), v = l.substring(i + 1).trim()
                    if (k === "ssid") cc.ssid = v
                    else if (k === "bt") cc.btDev = v
                })
            }
        }
    }
    Trigger {
        path: Quickshell.env("HOME") + "/.cache/rice/record.json"
        every: 2000
        onContent: function(t) {
            let j = null
            try { j = t.trim() !== "" ? JSON.parse(t) : null } catch (e) { j = null }
            cc.recording = j !== null
            if (j) cc.recStart = j.start || Date.now() / 1000
        }
    }
    function refresh() { if (!svProc.running) svProc.running = true; if (!netProc.running) netProc.running = true; Bright.read(); now = new Date() }
    Timer { interval: 4000; running: cc.open; repeat: true; onTriggered: cc.refresh() }
    Timer { interval: 1000; running: cc.open; repeat: true; onTriggered: cc.now = new Date() }
    Timer { id: again; interval: 900; onTriggered: cc.refresh() }
    function bin(a) { Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/" + a[0] + "\" \"${@}\"", "_"].concat(a.slice(1))) }
    function sh(c) { Quickshell.execDetached(["bash", "-c", c]) }
    function flip(key) {
        const n = Object.assign({}, sv); n[key] = !sv[key]; sv = n
        if (key === "dnd" && nf && nf.shellMode) nf.setDnd(n.dnd)
        else bin(["rice-services", "set", key, n[key] ? "on" : "off"])
        again.restart()
    }

    function shotSoon() { shotT.restart() }
    Timer { id: shotT; interval: 450; onTriggered: cc.bin(["rice-hotcorner", "shot", "region"]) }
    function nextProfile() {
        const p = sv.profile || "", next = p === "power-saver" ? "balanced" : (p === "balanced" ? "performance" : "power-saver")
        const n = Object.assign({}, sv); n.profile = next; sv = n
        bin(["rice-services", "profile", next]); again.restart()
    }

    Trigger {
        name: "cc-open"; fresh: true
        onFired: function(o) {
            const w = o.split(" ")[1] || "toggle"
            if (w === "close" || (w === "toggle" && (cc.open || cc.queued))) { cc.hide(); return }
            if (!cc.open && !cc.queued) cc.toggleFrom(cc.shortcutBar, cc.shortcutBar ? cc.shortcutBar.controlOrigin : 0)
            if (w === "edit") cc.edit = true
        }
    }

    // ---------- the window ----------
    visible: !attached && (open || (t > 0.01 && !closeT.done))
    // if the closing animation ever stalls (the compositor sent no frames for a moment), it still goes away
    Timer { id: closeT; property bool done: false; interval: 900; running: !open; onRunningChanged: if (running) done = false; onTriggered: done = true }
    // V9.1.3: (the timer is still "done" from the last time: the window went away and came back at the start of every close)
    Connections { target: cc; function onOpenChanged() { if (cc.open) closeT.done = false } }
    // niri: blur behind it (Hyprland blurs this layer with its own rule)
    NiriBlur { win: cc; items: [sideGlass] }
    color: "transparent"
    // (the whole screen: a click beside the card closes it, and while you edit the rest steps back)
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-cc"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    Rectangle { anchors.fill: parent; visible: opacity > 0.01; color: "#000000"; opacity: !cc.attached && cc.open && cc.edit ? 0.45 : 0; Behavior on opacity { NumberAnimation { duration: 240 } } }
    MouseArea { anchors.fill: parent; onClicked: cc.away() }
    Item { focus: cc.open; Keys.onEscapePressed: cc.away() }

    // on its own: where the bar would carry it, from the same edge
    readonly property var wall: shortcutBar && shortcutBar.bc && shortcutBar.bc.enabled !== false ? shortcutBar : null
    readonly property bool low: !!wall && !wall.vertical && wall.atBottom
    property bool covered: false               // (asked once, when it opens: with the keyboard in the card no window is the active one any more)
    readonly property real drop: wall && !wall.vertical && !covered && !wall.hideOn ? wall.pourEdge + 6 : 10
    readonly property real origin: wall && !wall.vertical && wall.controlOrigin > 0 ? wall.controlOrigin + wall.gap : width / 2
    readonly property real panelW: attached && attachedCard ? attachedCard.cardW("control") : Math.min(580, Math.max(1, width - 16))
    readonly property real panelH: Math.max(1, attached
        ? Math.min(436, (attachBar.screen ? attachBar.screen.height : 1080) - attachBar.pourEdge - 12)
        : Math.min(436, height - drop - 12))
    Item {
        id: presentation
        parent: cc.attached ? cc.attachBar.cardRoot : cc.contentItem
        width: parent ? parent.width : 0
        height: parent ? parent.height : 0
        visible: cc.open || cc.t > 0.01
        z: 50
    }
    Loader {
        parent: presentation
        z: 5; x: shape.x; y: shape.y; width: shape.width; opacity: shape.opacity
        active: Fest.caps && cc.visible && !Look.sq
        sourceComponent: SnowCap { r: 32 }
    }
    Shadow {
        parent: presentation
        x: shape.x; y: shape.y; width: shape.width; height: shape.height
        radius: Look.sq ? 0 : Look.rk * 28
        opacity: shape.opacity
        on: !cc.attached && Look.shadows && Look.shadowPanels
    }
    Item {
        id: shape
        parent: presentation
        // it pours out of the edge like the cards of the bar: wider and longer at once, what stands in it stays where it is
        readonly property real kw: 0.5 + 0.5 * Math.min(1, cc.et * 1.15)
        width: cc.panelW * kw; height: Math.max(1, cc.panelH * cc.et)
        x: Math.max(8, Math.min(cc.width - cc.panelW - 8, cc.origin - cc.panelW / 2)) + (cc.panelW - width) / 2
        y: cc.low ? cc.height - cc.drop - height : cc.drop
        visible: !cc.attached
        opacity: Math.min(1, cc.et * 2.5)
        Item { id: viewport; anchors.fill: parent; clip: true }
    }
    Item {
        id: panel
        parent: cc.hostedPage || viewport
        width: cc.panelW; height: cc.panelH
        x: cc.attached ? 0 : (shape.width - width) / 2; y: cc.attached || !cc.low ? 0 : shape.height - height
        Rectangle {
            id: sideGlass
            parent: viewport
            z: -1
            anchors.fill: parent
            visible: !cc.attached
            radius: Look.sq ? 0 : Look.rk * Math.min(28, width / 2, height / 2)
            color: cc.surface
            border.width: 1; border.color: pal.line
            Fog { under: parent }
            Skin { r: parent.radius; live: true }
            Frame { }
        }
        MouseArea { anchors.fill: parent }

        // header: you, and three buttons (edit, Settings, power)
        Item {
            id: head
            x: 16; y: 16; width: parent.width - 32; height: 46
            opacity: cc.stg(0); transform: Translate { y: (1 - cc.stg(0)) * -10 }
            ShapeImage { id: me; width: 46; height: 46; kind: Look.shape; source: "file://" + Quickshell.env("HOME") + "/.face"; empty: cc.container; fallbackIcon: "person"; fallbackColor: cc.inkContainer }
            Column {
                x: 58; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 58 - btns.width - 10
                Text { width: parent.width; elide: Text.ElideRight; color: cc.fg; font.family: Fonts.main; font.pixelSize: 17; font.weight: Font.DemiBold
                    text: { if (cc.edit) return Tr.t("Your tiles"); const n = Quickshell.env("USER") || ""; return n.charAt(0).toUpperCase() + n.slice(1) } }
                Text { width: parent.width; elide: Text.ElideRight; color: cc.dim; font.family: Fonts.main; font.pixelSize: 12
                    text: cc.edit ? Tr.t("Drag them, pull a corner") : Tr.day(cc.now.getDay()) + ", " + cc.now.getDate() + " " + Tr.month(cc.now.getMonth(), true) }
            }
            Row {
                id: btns
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Repeater {
                    model: [["edit", 0], ["settings", 1], ["power_settings_new", 2]]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool on: modelData[1] === 0 && cc.edit
                        width: on ? 62 : 42; height: 42; radius: Look.sq ? 0 : Look.rk * (hm.pressed ? 12 : (on ? 15 : 21)); color: on ? cc.primary : (hm.containsMouse ? cc.cardHi : cc.card)
                        Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }
                        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                        Behavior on color { ColorAnimation { duration: 160 } }
                        MIcon { anchors.centerIn: parent; size: 19; name: parent.on ? "check" : modelData[0]; glyph: ""; color: parent.on ? cc.inkPrimary : cc.fg }
                        MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { Sfx.play("click"); if (modelData[1] === 0) { cc.edit = !cc.edit; return } cc.hide()
                                if (modelData[1] === 1) cc.bin(["rice-settings", "10"]); else cc.bin(["rice-power", String(Math.round(cc.sw - 200))]) } }
                    }
                }
            }
        }

        Flickable {
            SmoothWheel { flick: fl }
            id: fl
            x: 6; y: head.y + head.height + 6
            width: parent.width - 12; height: parent.height - y - 16
            contentHeight: ctl.implicitHeight + 8
            interactive: !cc.edit || cc.attached
            boundsBehavior: Flickable.StopAtBounds
            clip: !cc.edit

            Column {
                id: ctl
                x: 10; width: fl.width - 20
                topPadding: 8
                spacing: 10

                CcGrid { id: grid; width: parent.width; cc: panelRoot; edit: cc.edit }

                // ---- notifications
                Item {
                    width: parent.width; height: 40
                    opacity: cc.stg(6); transform: Translate { y: (1 - cc.stg(6)) * 22 }
                    Row {
                        anchors.verticalCenter: parent.verticalCenter; spacing: 8
                        MIcon { size: 17; name: "notifications"; glyph: ""; color: cc.fg; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: Tr.t("Notifications"); color: cc.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                        Text { visible: cc.nf && cc.nf.shellMode; text: cc.nf ? cc.nf.count + (cc.nf.count === 1 ? Tr.t(" notification") : Tr.t(" notifications")) : ""; color: cc.dim; font.family: Fonts.main; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Rectangle {
                        visible: cc.nf && cc.nf.shellMode && cc.nf.count > 0
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        width: ca.implicitWidth + 26; height: 32; radius: Look.sq ? 0 : Look.rk * (cam.pressed ? 10 : 16); scale: cc.sweep ? 0.9 : 1; opacity: cc.sweep ? 0 : 1
                        Behavior on scale { NumberAnimation { duration: 260 } } Behavior on opacity { NumberAnimation { duration: 260 } } Behavior on radius { NumberAnimation { duration: 160 } }
                        color: cam.containsMouse ? cc.cardHi : cc.card
                        Row { id: ca; anchors.centerIn: parent; spacing: 5
                            MIcon { size: 15; name: "clear_all"; glyph: ""; color: cc.fg; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: Tr.t("Clear all"); color: cc.fg; font.family: Fonts.main; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter } }
                        MouseArea { id: cam; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("remove"); cc.clearAll() } }
                    }
                }
                // V5.03: one group per app, newest first. A group of more than one shows its newest card on a stack
                // (the others peek out under it) and a header: how many, Show all, and an X that clears the group.
                Repeater {
                    model: cc.edit ? [] : cc.groups
                    delegate: Column {
                        id: grp
                        required property var modelData
                        required property int index
                        readonly property bool many: modelData.items.length > 1
                        readonly property bool opened: cc.openGroups[modelData.app] === true
                        width: ctl.width
                        spacing: 6
                        opacity: cc.stg(7 + Math.min(index, 4)) * (1 - go)
                        transform: Translate { y: (1 - cc.stg(7 + Math.min(index, 4))) * 26; x: grp.go * (grp.width + 40) }
                        // on its way out: to the side, and (its own X) what is under it closes up
                        property real go: 0
                        property real fold: 1
                        height: fold < 1 ? Math.max(0.01, implicitHeight * fold) : implicitHeight
                        Connections { target: cc; function onSweepChanged() { if (cc.sweep) sweepA.start() } }
                        SequentialAnimation { id: sweepA; PauseAnimation { duration: Math.min(7, grp.index) * 60 } NumberAnimation { target: grp; property: "go"; to: 1; duration: 320; easing.type: Easing.InCubic } }
                        SequentialAnimation { id: goneA
                            NumberAnimation { target: grp; property: "go"; to: 1; duration: 260; easing.type: Easing.InCubic }
                            NumberAnimation { target: grp; property: "fold"; to: 0; duration: 220; easing.type: Easing.OutCubic }
                            ScriptAction { script: { const l = grp.modelData.items.slice(); for (const n of l) cc.nf.dismiss(n) } } }
                        Item {
                            visible: grp.many
                            width: parent.width; height: 32
                            Row {
                                x: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                                Text { anchors.verticalCenter: parent.verticalCenter; text: grp.modelData.app; color: cc.fg
                                    font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold
                                    width: Math.min(implicitWidth, grp.width - 190); elide: Text.ElideRight }
                                Rectangle { anchors.verticalCenter: parent.verticalCenter; height: 20; width: Math.max(20, gn.implicitWidth + 12); radius: Look.sq ? 0 : Look.rk * 10
                                    color: cc.container
                                    Text { id: gn; anchors.centerIn: parent; text: grp.modelData.items.length; color: cc.inkContainer
                                        font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.Bold } }
                            }
                            Row {
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                Rectangle {
                                    height: 30; width: gsr.implicitWidth + 22; radius: Look.sq ? 0 : Look.rk * 15
                                    color: gsm.containsMouse ? cc.cardHi : cc.card
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                    Row { id: gsr; anchors.centerIn: parent; spacing: 4
                                        Text { anchors.verticalCenter: parent.verticalCenter; text: grp.opened ? Tr.t("Show less") : Tr.t("Show all")
                                            color: cc.fg; font.family: Fonts.main; font.pixelSize: 12 }
                                        MIcon { anchors.verticalCenter: parent.verticalCenter; size: 16; name: "expand_more"; glyph: ""; color: cc.fg
                                            rotation: grp.opened ? 180 : 0; Behavior on rotation { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } } }
                                    MouseArea { id: gsm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: { const o = Object.assign({}, cc.openGroups); o[grp.modelData.app] = !grp.opened; cc.openGroups = o } }
                                }
                                Rectangle {
                                    width: 30; height: 30; radius: Look.sq ? 0 : Look.rk * 15
                                    color: gxm.containsMouse ? cc.cardHi : cc.card
                                    MIcon { anchors.centerIn: parent; size: 16; name: "close"; glyph: ""; color: cc.fg }
                                    MouseArea { id: gxm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: { Sfx.play("remove"); goneA.start() } }
                                }
                            }
                        }
                        Repeater {
                            model: grp.many && !grp.opened ? [grp.modelData.items[0]] : grp.modelData.items
                            delegate: NotifCard {
                                id: one
                                width: grp.width; n: modelData; nf: cc.nf
                                property real go: 0
                                property real fold: 1
                                height: fold < 1 ? Math.max(0.01, implicitHeight * fold) : implicitHeight
                                opacity: 1 - go; transform: Translate { x: one.go * (one.width + 40) }
                                onClosed: oneA.start()
                                SequentialAnimation { id: oneA
                                    NumberAnimation { target: one; property: "go"; to: 1; duration: 240; easing.type: Easing.InCubic }
                                    NumberAnimation { target: one; property: "fold"; to: 0; duration: 220; easing.type: Easing.OutCubic }
                                    ScriptAction { script: cc.nf.dismiss(modelData) } }
                            }
                        }
                        // the stack: the cards under the newest one peek out at its bottom
                        Item {
                            visible: grp.many && !grp.opened
                            width: parent.width; height: grp.modelData.items.length > 2 ? 12 : 4
                            z: -1
                            Rectangle { visible: grp.modelData.items.length > 2; x: 28; y: -6; width: parent.width - 56; height: 18; radius: Look.sq ? 0 : Look.rk * 12
                                color: Qt.rgba(cc.cardHi.r, cc.cardHi.g, cc.cardHi.b, 0.35) }
                            Rectangle { x: 14; y: -14; width: parent.width - 28; height: 18; radius: Look.sq ? 0 : Look.rk * 12
                                color: Qt.rgba(cc.cardHi.r, cc.cardHi.g, cc.cardHi.b, 0.6) }
                        }
                    }
                }
                // nothing new
                Column {
                    id: calm
                    visible: cc.nf && cc.nf.shellMode && cc.nf.count === 0
                    width: parent.width
                    property real p: 1
                    onVisibleChanged: if (visible && cc.open) calmA.restart()
                    NumberAnimation { id: calmA; target: calm; property: "p"; from: 0; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                    opacity: Math.min(1, p * 1.4); scale: 0.7 + 0.3 * p
                    topPadding: 18; bottomPadding: 18
                    spacing: 8
                    Blob { anchors.horizontalCenter: parent.horizontalCenter; width: 64; height: 64; kind: Look.shape; color: cc.card
                        MIcon { anchors.centerIn: parent; size: 24; name: "notifications_paused"; glyph: ""; color: cc.dim } }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.t("All caught up"); color: cc.dim; font.family: Fonts.main; font.pixelSize: 13 }
                }
                // swaync shows them
                Rectangle {
                    visible: !(cc.nf && cc.nf.shellMode)
                    width: parent.width; height: 120; radius: Look.sq ? 0 : Look.rk * (22); color: cc.card
                    Column {
                        x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 32; spacing: 8
                        Text { width: parent.width; wrapMode: Text.WordWrap; text: Tr.t("swaync shows your notifications now. Let the shell show them here, with its own pop-ups?"); color: cc.dim; font.family: Fonts.main; font.pixelSize: 12 }
                        Row { spacing: 8
                            Rectangle { width: u1.implicitWidth + 28; height: 36; radius: Look.sq ? 0 : Look.rk * (18); color: cc.primary
                                Text { id: u1; anchors.centerIn: parent; text: Tr.t("Use the shell"); color: cc.inkPrimary; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cc.bin(["rice-cc", "engine", "shell"]) } }
                            Rectangle { width: u2.implicitWidth + 28; height: 36; radius: Look.sq ? 0 : Look.rk * (18); color: cc.cardHi
                                Text { id: u2; anchors.centerIn: parent; text: Tr.t("Open swaync"); color: cc.fg; font.family: Fonts.main; font.pixelSize: 13 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { cc.hide(); cc.sh("swaync-client -t -sw") } } } }
                    }
                }
            }
        }
    }

    // ---------- editing: what else there is, how many columns ----------
    Rectangle {
        id: side
        parent: presentation
        z: 1
        readonly property real e: cc.edit ? 1 : 0
        property real p: e
        Behavior on p { NumberAnimation { duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
        visible: p > 0.01
        opacity: p
        width: 300; height: sc.implicitHeight + 40
        x: cc.attached ? Math.max(8, Math.min(presentation.width - width - 8,
            cc.attachedCard.x >= width + 14 ? cc.attachedCard.x - width - 14 : cc.attachedCard.x + panel.width + 14))
            : shape.x >= width + 22 ? shape.x - width - 14 + 40 * (1 - p) : shape.x + shape.width + 14 - 40 * (1 - p)
        y: cc.attached ? (!cc.attachBar.atBottom ? cc.attachBar.barH : -Math.min(height, cc.panelH)) : shape.y
        radius: Look.sq ? 0 : Look.rk * 30; color: Qt.rgba(cc.surface.r, cc.surface.g, cc.surface.b, Math.max(0.96, cc.surface.a)); border.width: 1; border.color: pal.line
        Frame { }
        MouseArea { anchors.fill: parent }
        Column {
            id: sc
            x: 20; y: 20; width: parent.width - 40; spacing: 14
            Text { text: Tr.t("Add a tile"); color: cc.fg; font.family: Fonts.main; font.pixelSize: 17; font.weight: Font.DemiBold }
            Flow {
                width: parent.width; spacing: 8
                Repeater {
                    model: grid.spare
                    delegate: Rectangle {
                        required property string modelData
                        height: 40; width: cr.implicitWidth + 28; radius: Look.sq ? 0 : Look.rk * (cm.pressed ? 12 : 20); color: cm.containsMouse ? cc.primary : cc.card
                        Behavior on color { ColorAnimation { duration: 160 } } Behavior on radius { NumberAnimation { duration: 200 } }
                        Row { id: cr; anchors.centerIn: parent; spacing: 7
                            MIcon { anchors.verticalCenter: parent.verticalCenter; size: 17; name: grid.defs[modelData][1]; glyph: ""; color: cm.containsMouse ? cc.inkPrimary : cc.primary }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: Tr.t(grid.defs[modelData][0]); color: cm.containsMouse ? cc.inkPrimary : cc.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium } }
                        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); grid.add(modelData) } }
                    }
                }
                Text { visible: grid.spare.length === 0; text: Tr.t("Everything is there already"); color: cc.dim; font.family: Fonts.main; font.pixelSize: 13 }
            }
            Text { text: Tr.t("Columns"); color: cc.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
            Row { spacing: 6
                Repeater { model: [3, 4, 5, 6]
                    delegate: Rectangle { required property int modelData; readonly property bool on: grid.cols === modelData
                        width: 60; height: 40; radius: Look.sq ? 0 : Look.rk * (on ? 14 : 20); color: on ? cc.primary : cc.card; Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                        Text { anchors.centerIn: parent; text: modelData; color: parent.on ? cc.inkPrimary : cc.fg; font.family: Fonts.numbers; font.pixelSize: 15; font.weight: Font.Bold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); grid.setCols(modelData) } } } } }
            Row { spacing: 8
                Repeater { model: [["restart_alt", Tr.t("Start over")], ["check", Tr.t("Done")]]
                    delegate: Rectangle { required property var modelData; required property int index
                        width: (sc.width - 8) / 2; height: 44; radius: Look.sq ? 0 : Look.rk * 22; color: index === 1 ? cc.primary : cc.card
                        Row { anchors.centerIn: parent; spacing: 7
                            MIcon { anchors.verticalCenter: parent.verticalCenter; size: 17; name: modelData[0]; glyph: ""; color: index === 1 ? cc.inkPrimary : cc.fg }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; color: index === 1 ? cc.inkPrimary : cc.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold } }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); if (index === 1) cc.edit = false; else grid.reset() } } } } }
        }
    }
}
