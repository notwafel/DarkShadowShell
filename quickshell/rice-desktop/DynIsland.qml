import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import QtQuick
import "pour.js" as P

// The island of the Dynamic bar style: it sits where the clock is and grows into whatever happens right now.
//   idle    the time (and, while music plays, the cover in your shape and a small moving wave)
//   media   point at it (or click it): the player, with the cover in your shape, a wavy progress line you can
//           drag, and a play button that changes shape while it plays
//   volume  the volume or the microphone changed: a wavy level you can drag; V8.20: the brightness of the screen too
//   ws      you switched workspace: which one
//   notif   a notification came in (the shell shows notifications): its icon in your shape, the text, and a
//           wave that runs out while it stays
//   rec     the screen is being recorded: the time, the microphone and stop
// Everything moves on springs (Material 3 spatial motion); the content fades in after the shape has grown.
// The small things (time, volume, workspace, recording) change the island in the bar itself; the player and notifications pour
// out of the part of the bar it stands in, one piece with it (V9.1.7: Joint.qml, like the other cards), so the bar is never
// covered. A click opens the cards of the bar: the month, or what you chose in Settings (BarPop.qml).
Item {
    id: isl
    property var bar: null
    property var pal: null                     // NPal of the bar
    property var nf: null                      // Notifs.qml
    readonly property int bh: bar ? bar.barH : 38
    readonly property bool down: !bar || !bar.atBottom     // grows downwards (bar at the top)
    readonly property var cfg: bar ? bar.bc : ({})
    // Settings > Dynamic island > Dynamic island off: only the clock (it grows into nothing; a click still opens Today)
    readonly property bool dynamic: cfg.island_dynamic !== false
    function on(k) { return dynamic && cfg[k] !== false }

    readonly property bool waveVisible: playing && !ghost && on("island_audio_wave")
        && visible && bar && bar.shownBar && !Look.calm && !Look.locked && !Look.flat
        && !Wm.fullOn(bar.screen)
    readonly property bool idleBeat: waveVisible && !bar.extra && faceNow === "idle"
    readonly property bool playerBeat: waveVisible && big && cardMode === "media" && card.t >= 0.99
    readonly property bool meterVisible: beatWindow.visible || expandedBeatWindow.visible
    Instantiator {
        model: isl.meterVisible ? 1 : 0
        delegate: QtObject {
            Component.onCompleted: IslandBeat.users++
            Component.onDestruction: IslandBeat.users = Math.max(0, IslandBeat.users - 1)
        }
    }

    Instantiator { model: isl.visible && isl.cardShown && isl.cardMode === "media" && Player.has && !Look.locked ? 1 : 0; delegate: QtObject { Component.onCompleted: Player.hold(); Component.onDestruction: Player.release() } }
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [isl.source] }
    readonly property bool micMuted: source && source.audio ? source.audio.muted : false
    readonly property real micVol: source && source.audio && !source.isSink ? Math.min(1, source.audio.volume) : 0

    // ---------- what it shows ----------
    // the island in the bar: the time, or for a moment the volume, the microphone or the workspace, or the recording
    // the card beside the bar: a notification or the player
    property string flash: ""                  // volume | mic | bright | ws (for a moment)
    property bool hoverOpen: false
    property bool pinned: false                // the player, opened from the info card
    property var note: null                    // the notification it shows
    property var said: ({ app: "", icon: "", sum: "", body: "" })      // what it says, also while the card goes
    onNoteChanged: {
        if (note) said = { app: String(note.appName || ""), icon: String(note.appIcon || ""), sum: String(note.summary || ""), body: String(note.body || "").replace(/<[^>]*>/g, "") }
        else noteRun.stop()
    }
    readonly property string mode: flash !== "" ? flash : (bar && bar.recOn ? "rec" : "idle")
    property string panelKind: ""
    readonly property string cardWant: panelKind !== "" && islandPage.item
        && ((cardMode === "panel" && card.t > 0) || (islandPage.item.pageReady && !(bar && bar.cardOpen))) ? "panel"
        : note ? "notif"
        : (!ghost && ((panelKind !== "" && cardMode === "media" && card.t > 0)
            || ((pinned || (hoverOpen && Player.playing)) && !(bar && bar.cardOpen))) ? "media" : "")
    readonly property bool big: cardWant !== ""
    function show(what, ms) {
        if (bar && bar.joinedVisible) return
        if (Fest.lights === "" && flash !== what && !["volume", "mic", "bright", "ws"].includes(what)) bump.restart()
        flash = what; flashT.interval = ms; flashT.restart()
    }
    // something new in the island: it gives a small squeeze, like a drop landing
    property real squeeze: 0
    readonly property real snowTop: bh * 0.045 * squeeze * (1 - held)
    SequentialAnimation {
        id: bump
        NumberAnimation { target: isl; property: "squeeze"; to: 1; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: isl; property: "squeeze"; to: 0; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
    }
    Timer { id: flashT; onTriggered: if (!isl.bar || !isl.bar.joinedVisible) isl.flash = "" }
    Connections {
        target: isl.bar
        function onJoinedVisibleChanged() {
            if (!isl.bar.joinedVisible && isl.flash !== "") flashT.restart()
        }
    }
    // no island on the bar: only the card shows (the clock or a key asked for it), in the middle of the bar
    property bool ghost: false
    // the cards you opened (not the ones that come and go by themselves): Esc, the desktop or another window close them
    readonly property bool sticky: panelKind !== "" || (cardWant === "media" && pinned)
    function closeCards() { pinned = false; hoverOpen = false; panelKind = "" }
    function togglePanel(kind) {
        if (panelKind === kind) { closeCards(); return }
        note = null
        panelKind = kind
        if (islandPage.item) islandPage.item.showEmbedded(kind)
    }
    // Another window taking the focus closes the opened card. Opening the card takes the keyboard, so the window
    // that had it (Settings, a browser) lets it go: that is not "another window" and must not close the card again
    // (it did: with any window open the card closed as soon as it opened).
    property real openedAt: 0
    onStickyChanged: if (sticky) openedAt = Date.now()
    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() {
            if (!isl.sticky || ToplevelManager.activeToplevel === null || Date.now() - isl.openedAt < 600) return
            isl.closeCards()
        }
    }
    // a click on it, and rice-dashboard: the cards of the bar
    readonly property string clickKind: ({ system: "system", weather: "weather", music: "music" })[cfg.island_tab] || "calendar"

    property bool ready: false
    Timer { running: true; interval: 2500; onTriggered: { isl.wsSeen = isl.wsId; isl.ready = true } }
    readonly property real vol: bar ? bar.vol : 0
    readonly property bool muted: bar ? bar.muted : false
    onVolChanged: if (ready && !ghost && bar && bar.notificationTarget && Vol.look === "pill" && on("island_volume")) show("volume", 1600)
    onMutedChanged: if (ready && !ghost && bar && bar.notificationTarget && Vol.look === "pill" && on("island_volume")) show("volume", 1600)
    onMicVolChanged: if (ready && !ghost && bar && bar.notificationTarget && Vol.look === "pill" && on("island_volume") && source && !source.isSink) show("mic", 1600)
    onMicMutedChanged: if (ready && !ghost && bar && bar.notificationTarget && Vol.look === "pill" && on("island_volume")) show("mic", 1600)
    // V8.20: the brightness keys (Bright.qml)
    Connections { target: Bright; function onKeyed() { if (isl.ready && !isl.ghost && isl.bar && isl.bar.notificationTarget && Vol.look === "pill" && isl.on("island_volume")) isl.show("bright", 1600) } }
    // the charger: plugged in or out (UPower's "on battery", which also works when a laptop holds its battery
    // below full and so never says "charging")
    readonly property bool plugged: bar ? bar.plugged : false
    onPluggedChanged: if (ready && !ghost && bar && bar.hasBatt && on("island_charge")) show("charge", 3200)
    readonly property int wsId: bar ? bar.focusedId : 1
    onWsIdChanged: {
        if (ready && !ghost && on("island_ws") && flash !== "volume" && flash !== "bright") show("ws", 1350)
        if (faceNow === "ws") wsSeen = wsId; else wsSeenT.restart()
    }
    // V10: the marker moves once the workspaces can be seen: it had arrived before the time made room for them
    property int wsSeen: 1
    Timer { id: wsSeenT; interval: 250; onTriggered: isl.wsSeen = isl.wsId }
    Connections {
        target: isl.nf
        ignoreUnknownSignals: true
        function onShowed(n) {
            if (isl.ghost || !isl.bar || !isl.bar.islandNotifs || !isl.bar.notificationTarget || n.urgency === 2) return
            if (isl.bar.centerCardOpen || isl.sticky) {
                isl.noteDot = true
                dotT.restart()
                return
            }
            isl.note = n
            isl.noteLeft = 1; noteRun.last = Date.now(); noteRun.restart()
        }
    }
    // rice-dashboard open / island: the card of the bar
    Trigger {
        path: isl.bar && isl.bar.extra ? "" : Quickshell.env("HOME") + "/.cache/rice/island-open"
        every: 1500
        onFired: function(line) {
            const p = String(line).trim().split(/\s+/)
            if (p.length < 2) return
            isl.bar.openCard(({ system: "system", weather: "weather", music: "music" })[p[1]] || "calendar")
        }
    }
    property bool noteDot: false
    Timer { id: dotT; interval: 3800; onTriggered: isl.noteDot = false }

    // it stays while the wave runs out; pointing at it holds the wave
    readonly property int noteLife: nf ? Math.max(3, nf.timeout) * 1000 : 5000
    property real noteLeft: 1
    Timer {
        id: noteRun
        interval: 42; repeat: true
        property double last: 0
        onTriggered: {
            const now = Date.now()
            if (!isl.hovering) isl.noteLeft = Math.max(0, isl.noteLeft - (now - last) / isl.noteLife)
            last = now
            if (isl.noteLeft === 0) isl.note = null
        }
    }


    // ---------- the weather beside the time (rice-weather, at most every half hour) ----------
    property string wCond: ""
    property string wTemp: ""
    Process {
        id: wProc
        command: ["bash", "-c", "f=\"$HOME/.cache/rice/weather.txt\"; [ -n \"$(find \"$f\" -mmin -30 2>/dev/null)\" ] || \"$HOME/.local/bin/rice-weather\" >/dev/null 2>&1; cat \"$f\" 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: {
            const p = text.trim().split("|")
            if (p.length >= 2) { isl.wCond = p[0].trim(); isl.wTemp = p[1].trim().replace(/^\+/, ""); } } }
    }
    Timer { interval: 1800000; repeat: true; triggeredOnStart: true; running: isl.visible && !isl.ghost && isl.cfg.island_weather !== false
        onTriggered: if (!wProc.running) wProc.running = true }
    function wGlyph(c) {
        const s = String(c).toLowerCase()
        if (s.indexOf("thunder") >= 0) return ""
        if (s.indexOf("snow") >= 0 || s.indexOf("sleet") >= 0 || s.indexOf("ice") >= 0) return ""
        if (s.indexOf("rain") >= 0 || s.indexOf("drizzle") >= 0 || s.indexOf("shower") >= 0) return ""
        if (s.indexOf("fog") >= 0 || s.indexOf("mist") >= 0) return ""
        if (s.indexOf("cloud") >= 0 || s.indexOf("overcast") >= 0) return ""
        return ""
    }
    // ---------- its size ----------
    readonly property bool showDate: cfg.island_date !== false
    // V9.2.9: whatever it shows fits into the room the time takes, as far as it can. It used to get narrower and wider with
    // every workspace, and everything beside it was pushed to and fro
    readonly property real rest: Math.ceil((idleRow.implicitWidth + 30) / 4) * 4
    readonly property bool alone: !bar || bar.islAlone
    readonly property real levelW: alone ? 300 : Math.max(rest, 240)
    // the word is there unless there are so many workspaces that the island would get very wide
    readonly property bool wsWordFits: wsStrip.width + wsWord.implicitWidth + 37 <= Math.max(rest, 440)
    readonly property real tw: {
        switch (mode) {
        case "volume": case "mic": case "bright": return levelW
        case "ws": return Math.max(rest, wsStrip.width + (wsWordFits ? wsWord.implicitWidth + 7 : 0) + 30)
        case "rec": return Math.max(rest, recRow.implicitWidth + 30)
        case "charge": return 340
        }
        return rest
    }
    readonly property string pillMode: mode
    // the face that is shown in the pill. When the mode changes the old face goes first and the new one comes
    // after it, so two faces (workspace and recording timer, say) are never on top of each other, however fast
    // the modes change (scrolling through workspaces while recording)
    property string faceNow: pillMode
    onPillModeChanged: { faceNow = ""; swapT.restart() }
    Timer { id: swapT; interval: 90; onTriggered: isl.faceNow = isl.pillMode }
    // the surface of the panels (the control center, the clipboard, the desktop menu): the island, its card and every
    // piece joined to the bar use the same see-through glass as the cards of the bar (BarPop.qml: hugFill)
    property color fill: pal ? pal.surface : "#141414"
    property bool flatRest: false
    property real areaW: 1920                    // how wide the bar is (the card stays inside it)
    readonly property alias joint: jt
    readonly property alias shell: bg            // (NiriBlur.qml)
    // V6.01: the middle of the bar part the island sits in (in the bar's coordinates; -1 = the island's own
    // middle). With more modules beside the island the card is centred on that part, so it lines up with it
    property real partMid: -1
    readonly property var zone: part
    // its width in the bar
    property real heldW: 0
    Binding {
        target: isl; property: "heldW"; value: isl.tw
        when: !isl.bar || !isl.bar.joinedVisible
        restoreMode: Binding.RestoreNone
    }
    readonly property real restW: ghost ? 0 : heldW > 0 ? heldW : tw
    width: Math.round(restW); height: bh
    // a calm change of width: the modules beside it and the notch move with it, so no bounce here
    Behavior on width { NumberAnimation { duration: Look.ms(300); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }

    // the card: which one it shows (kept while it closes)
    property string cardMode: "media"
    onCardWantChanged: if (cardWant !== "") cardMode = cardWant
    readonly property real cw: cardMode === "panel" && islandPage.item ? islandPage.item.width : cardMode === "notif" ? 440 : 470
    readonly property real mediaHeight: Player.has ? 184 : 110
    readonly property real ch: cardMode === "panel" && islandPage.item ? islandPage.item.height : cardMode === "notif" ? 96 : mediaHeight
    // (V9.2.9: not card.visible: in a window that is hidden nothing is visible, and that window only came up for a visible
    // card. So one notification showed after the start, and none after it)
    readonly property bool cardShown: big || card.t > 0
    readonly property real cardT: card.t
    readonly property Item cardItem: card
    // the part of the screen it takes (the bar lets the pointer through everywhere else)
    readonly property real ux: cardShown ? Math.min(0, card.x) : 0
    readonly property real uy: cardShown ? Math.min(0, card.y) : 0
    readonly property real uw: (cardShown ? Math.max(width, card.x + card.width) : width) - ux
    readonly property real uh: (cardShown ? Math.max(height, card.y + card.height) : height) - uy
    // the whole card at rest, in the bar's coordinates (the bar puts the blur there: the blur stays still while the card
    // pours out and folds back, instead of stretching after the shape every frame)
    readonly property bool cardLive: big || card.t > 0.01
    // (the card at rest, from the middle of its part of the bar: the same place as card's own x/y with no neck)
    readonly property var cardRect: QtObject {
        readonly property real width: isl.cardLive ? isl.cw : 0
        readonly property real height: isl.ch
        readonly property real x: Math.max(-isl.x, Math.min(isl.areaW - isl.x - isl.cw, (isl.partMid < 0 ? isl.width / 2 : isl.partMid - isl.x) - isl.cw / 2))
        readonly property real y: isl.down ? isl.bh : -isl.ch
    }

    // pointing at it: opens the player; cards close a moment after the pointer leaves (opened ones wait longer)
    readonly property bool hovering: hov.hovered || hovC.hovered
    HoverHandler { id: hov }
    onHoveringChanged: {
        if (hovering) { closeT.stop(); pinT.stop(); if (Player.playing && on("island_hover") && !big && !ghost && !bar.cardOpen) openT.restart() }
        else { openT.stop(); closeT.restart(); if (pinned) pinT.restart() }
    }
    Timer { id: openT; interval: 280; onTriggered: isl.hoverOpen = Player.playing && isl.on("island_hover") && isl.hovering && !isl.bar.cardOpen }     // (V9.4.0: a click while it waited opened both, one over the other)
    Timer { id: closeT; interval: 450; onTriggered: isl.hoverOpen = false }
    // a card of the bar comes out while the pointer still rests on the island: the player goes in first, or it would
    // show again under the card (issue #101)
    Connections {
        target: isl.bar
        function onCardOpenChanged() {
            if (isl.bar.cardOpen) {
                isl.hoverOpen = false; openT.stop()
            } else if (isl.on("island_hover") && !isl.pinned && isl.hovering) {
                openT.restart()
            }
        }
    }
    Timer { id: pinT; interval: Math.max(2, isl.cfg.island_close || 4) * 1000; onTriggered: isl.pinned = false }
    // the player closes by itself when nothing plays any more
    onPlayingChanged: if (!playing && !hovering) { pinT.restart(); closeT.restart() }
    readonly property bool playing: Player.playing

    // ---------- the looks of the time ----------
    readonly property string look: ["bubbles", "stack", "big", "soft"].indexOf(cfg.clock_look) >= 0 ? cfg.clock_look : "line"
    readonly property var parts: { const t = bar ? bar.now : new Date(), two = function(n) { return (n < 10 ? "0" : "") + n }, l = String(bar ? bar.timeText : "").match(/\d+/g) || ["0", "00"]
        return { h: l[0], m: l[1] || "00", s: cfg.seconds === true ? two(t.getSeconds()) : "", day: Tr.loc.dayName(t.getDay(), Locale.LongFormat), date: t.getDate() + " " + Tr.loc.monthName(t.getMonth(), Locale.ShortFormat) } }
    // (Dynamic with the song on the bar: it shows the cover and the button itself)
    readonly property bool quiet: !!bar && bar.split === true && bar.slots.some(function(s) { return s && s.mod === "music" && s.shown })
    // V10: the time strong, the day after it, quiet
    Component { id: ckSoft
        Row { spacing: 7
            Text { anchors.verticalCenter: parent.verticalCenter; text: isl.bar ? isl.bar.timeText.replace(/ [AP]M$/, "") : ""; color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.numbers; font.pixelSize: 15; font.weight: Font.Bold }
            Text { visible: !!isl.bar && isl.bar.h12; anchors.verticalCenter: parent.verticalCenter; text: isl.bar ? isl.bar.timeText.slice(-2) : ""; color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.DemiBold }
            Rectangle { visible: isl.showDate; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 3; radius: 1.5; color: isl.pal ? isl.pal.dim : "#aaa" }
            Text { visible: isl.showDate; anchors.verticalCenter: parent.verticalCenter; text: isl.parts.day.slice(0, 3) + " " + (isl.bar ? isl.bar.now.getDate() : ""); color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold }
        }
    }
    component Two: Column { visible: isl.showDate; anchors.verticalCenter: parent ? parent.verticalCenter : undefined; spacing: -1
        Text { text: isl.parts.day.charAt(0).toUpperCase() + isl.parts.day.slice(1); color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.Medium }
        Text { text: isl.parts.date; color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.main; font.pixelSize: 10 } }
    Component { id: ckBubbles
        Row { spacing: 5
            Repeater { model: isl.parts.s !== "" ? 3 : 2
                Rectangle { required property int index; anchors.verticalCenter: parent.verticalCenter; width: Math.ceil(bm.advanceWidth) + 14; height: Math.min(24, isl.bh - 12); radius: Look.sq ? 0 : Look.rk * height / 2
                    color: index === 0 ? (isl.pal ? isl.pal.primary : "#9ec9bd") : Qt.alpha(isl.pal ? isl.pal.fg : "white", 0.13)
                    TextMetrics { id: bm; text: "00"; font: bt.font }
                    Text { id: bt; anchors.centerIn: parent; text: [isl.parts.h, isl.parts.m, isl.parts.s][parent.index]; color: parent.index === 0 ? (isl.pal ? isl.pal.inkPrimary : "black") : (isl.pal ? isl.pal.fg : "white"); font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.Bold } } }
            Item { width: 2; height: 1; visible: isl.showDate }
            Two { } } }
    Component { id: ckStack
        Column { spacing: -2
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: isl.bar ? isl.bar.timeText : ""; color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.numbers; font.pixelSize: isl.showDate ? 14 : 16; font.weight: Font.Bold }
            Text { visible: isl.showDate; anchors.horizontalCenter: parent.horizontalCenter; text: isl.parts.day.slice(0, 3) + " " + isl.parts.date; color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.main; font.pixelSize: 10; font.weight: Font.Medium } } }
    Component { id: ckBig
        Row { spacing: 9
            Row { anchors.verticalCenter: parent.verticalCenter; spacing: 3
                Text { text: isl.parts.h; color: isl.pal ? isl.pal.primary : "white"; font.family: Fonts.numbers; font.pixelSize: Math.min(25, isl.bh - 12); font.weight: Font.Black }
                Text { text: isl.parts.m; color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.numbers; font.pixelSize: Math.min(25, isl.bh - 12); font.weight: Font.Black } }
            Two { } } }

    // ---------- the shape ----------
    // a card hangs on it: they are one piece, so no squeeze and no shadow between the two (a bright line showed there)
    readonly property real held: bar && !ghost ? bar.heldBy(isl) : 0
    Shadow {
        anchors.fill: bg
        radius: bg.radius
        glass: bg
        offsetY: 0
        on: (isl.bar ? isl.bar.shadowOn : Look.shadows && Look.shadowBar) && !isl.flatRest && !isl.ghost
        size: Look.shadowSize * 0.5
        cutouts: isl.bar ? isl.bar.shadowCutsAt(isl.x, isl.y, width, height, extent) : []
    }
    Rectangle {
        id: bg
        anchors.fill: parent
        // Draw the island and its card edge to edge so their translucent surfaces never overlap.
        visible: !isl.ghost
        transform: Scale { origin.x: bg.width / 2; origin.y: bg.height / 2; xScale: 1 + 0.035 * isl.squeeze * (1 - isl.held); yScale: 1 - 0.09 * isl.squeeze * (1 - isl.held) }
        radius: Look.sq ? 0 : Look.rk * (height / 2)
        readonly property real oL: isl.bar && !isl.flatRest ? isl.bar.outOf(isl, false) : radius
        readonly property real oR: isl.bar && !isl.flatRest ? isl.bar.outOf(isl, true) : radius
        topLeftRadius: isl.down ? radius : oL; topRightRadius: isl.down ? radius : oR
        bottomLeftRadius: isl.down ? oL : radius; bottomRightRadius: isl.down ? oR : radius
        // inside the notch or a pill with modules it has no color of its own (no darker band)
        readonly property bool blurThrough: !isl.flatRest && isl.bar && isl.bar.hostPainted(isl)
        color: isl.flatRest || blurThrough ? "transparent" : isl.fill
        clip: true
        Fog { under: bg; r: bg.radius; on: !isl.flatRest && !bg.blurThrough; flatB: isl.down && bg.oL < 4; flatT: !isl.down && bg.oL < 4 }
        Skin { r: bg.radius; k: isl.flatRest || bg.blurThrough ? 0 : 1; edge: bg.oL === bg.radius && bg.oR === bg.radius }
        // the whole island: left click the month, right click the system, the wheel the volume;
        // it works whatever the island shows (the recording's buttons and the volume line sit on top of it)
        MouseArea {
            anchors.fill: parent; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
            // (V9.1.7: the cards that pour out of the bar in every style; before, the Flow bar alone had them)
            onClicked: function(m) { Sfx.play("click"); isl.bar.popAt(isl, m.button === Qt.RightButton ? "system" : isl.clickKind) }
            onWheel: function(e) { Vol.nudge(isl.bar.sink, Look.notches(e) * 0.04) }
        }

        Rectangle {
            anchors.top: parent.top; anchors.right: parent.right
            anchors.topMargin: 7; anchors.rightMargin: 9
            width: 5; height: 5; radius: width / 2
            color: isl.pal ? isl.pal.primary : "white"
            opacity: isl.noteDot ? 0.9 : 0
            visible: opacity > 0
            z: 8
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }

        // ---------- idle: the time ----------
        Face {
            id: fIdle; name: "idle"; width: isl.rest; height: isl.bh
            Row {
                id: idleRow
                // on whole pixels, so the time is sharp and sits straight in the middle
                x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2)
                spacing: 9
                ShapeImage { visible: Player.playing && !isl.quiet; width: 22; height: 22; anchors.verticalCenter: parent.verticalCenter
                    kind: Look.shape; source: Player.art; empty: isl.pal ? isl.pal.container : "#333"; fallbackColor: isl.pal ? isl.pal.inkContainer : "#ccc"
                }
                // V10: other looks of the time (Settings > Bar > The clock): bubbles, one for each part; two lines; big
                Loader {
                    active: isl.look !== "line"; visible: active; anchors.verticalCenter: parent.verticalCenter
                    sourceComponent: isl.look === "bubbles" ? ckBubbles : isl.look === "stack" ? ckStack : isl.look === "soft" ? ckSoft : ckBig
                }
                Rectangle {
                    visible: isl.showDate && isl.look === "line"
                    anchors.verticalCenter: parent.verticalCenter
                    width: dateRow.implicitWidth + 18
                    height: isl.bh - 14
                    radius: Look.sq ? 0 : Look.rk * height / 2
                    color: Qt.alpha(isl.pal ? isl.pal.fg : "white", 0.12)

                    Row {
                        id: dateRow
                        anchors.centerIn: parent
                        spacing: 6
                        MIcon { anchors.verticalCenter: parent.verticalCenter; name: "calendar_today"; glyph: ""; size: 12; color: isl.pal ? isl.pal.dim : "#ccc" }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: isl.bar ? Tr.loc.dayName(isl.bar.now.getDay(), Locale.ShortFormat) : ""
                            color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 3; height: width; radius: width / 2; color: isl.pal ? isl.pal.dim : "#aaa" }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: isl.bar ? isl.bar.two(isl.bar.now.getDate()) + "/" + isl.bar.two(isl.bar.now.getMonth() + 1) : ""
                            color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 11; color: isl.pal ? isl.pal.dim : "#aaa"; opacity: 0.6 }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: isl.bar ? isl.bar.timeText : ""
                            color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.DemiBold }
                    }
                }
                Text { visible: !isl.showDate && isl.look === "line"; anchors.verticalCenter: parent.verticalCenter; text: isl.bar ? isl.bar.timeText : ""
                    color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
                Row {
                    visible: isl.cfg.island_weather !== false && isl.wTemp !== ""
                    anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    // a solid weather glyph (Nerd Font), fully in your key color
                    Text { anchors.verticalCenter: parent.verticalCenter; text: isl.wGlyph(isl.wCond); font.family: Fonts.icons; font.pixelSize: 15
                        color: isl.pal ? isl.pal.primary : "white" }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: isl.wTemp.replace(/[CF]$/, ""); color: isl.pal ? isl.pal.dim : "#aaa"
                        font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
                }
                PlaybackMark {
                    id: idleMark
                    bars: 5; barWidth: 3; spacing: 1.75
                    interpolateBands: true
                    visible: Player.playing && !isl.quiet
                    anchors.verticalCenter: parent.verticalCenter
                    h: 14
                    opacity: beatWindow.visible ? 0 : 1
                }
                // V9.6.1: the last hour of the year
                Rectangle { visible: Moments.soon; anchors.verticalCenter: parent.verticalCenter; width: nyR.implicitWidth + 18; height: isl.bh - 14; radius: Look.sq ? 0 : Look.rk * height / 2; color: isl.pal ? isl.pal.container : "#333"
                    Row { id: nyR; anchors.centerIn: parent; spacing: 5
                        MIcon { anchors.verticalCenter: parent.verticalCenter; size: 14; filled: true; name: "celebration"; glyph: String.fromCodePoint(0xF0590); color: isl.pal ? isl.pal.inkContainer : "white" }
                        Text { anchors.verticalCenter: parent.verticalCenter; width: Math.ceil(nyM.advanceWidth); text: Moments.clock; color: isl.pal ? isl.pal.inkContainer : "white"; font: nyM.font }
                        TextMetrics { id: nyM; text: "00:00"; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.Bold } } }
            }
        }

        // ---------- rec: the screen is being recorded ----------
        Face {
            name: "rec"; width: Math.max(isl.rest, recRow.implicitWidth + 30); height: isl.bh
            Row {
                id: recRow
                anchors.centerIn: parent
                spacing: 12
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; radius: Look.sq ? 0 : Look.rk * (6); color: "#ff5a5a"
                    SequentialAnimation on opacity { running: isl.pillMode === "rec"; loops: Animation.Infinite
                        NumberAnimation { to: 0.35; duration: 700 } NumberAnimation { to: 1; duration: 700 } } }
                Text { anchors.verticalCenter: parent.verticalCenter; text: isl.bar ? isl.bar.recTime : ""
                    color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.numbers; font.pixelSize: 14; font.weight: Font.Medium }
                Item { width: 24; height: 24; anchors.verticalCenter: parent.verticalCenter
                    MIcon { anchors.centerIn: parent; size: 17; name: isl.micMuted ? "mic_off" : "mic"
                        glyph: String.fromCodePoint(isl.micMuted ? 0xF036D : 0xF036C); color: isl.micMuted ? Look.bad : (isl.pal ? isl.pal.fg : "white") }
                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                        onClicked: isl.bar.run("\"$HOME/.local/bin/rice-volume\" mic") } }
                Item { width: 24; height: 24; anchors.verticalCenter: parent.verticalCenter
                    Rectangle { anchors.centerIn: parent; width: 13; height: 13; radius: Look.sq ? 0 : Look.rk * (4); color: "transparent"; border.width: 2; border.color: Look.bad }
                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                        // V6.80: the stop button stopped nothing since V6.56: recOn became the shared state (BarSvc), read-only
                        // on the bar, so setting it threw before the stop ran. The command goes first now
                        onClicked: { isl.bar.run("\"$HOME/.local/bin/rice-hotcorner\" record stop"); BarSvc.recOn = false } } }
            }
        }

        // ---------- volume / microphone ----------
        Face {
            name: isl.mode === "mic" ? "mic" : "volume"; width: isl.levelW; height: isl.bh
            Row {
                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 16
                spacing: 10
                Item { width: isl.bh - 10; height: width; anchors.verticalCenter: parent.verticalCenter
                    Blob { anchors.fill: parent; kind: Look.shape; color: isl.pal ? isl.pal.primary : "white" }
                    MIcon { anchors.centerIn: parent; size: 16; filled: true; color: isl.pal ? isl.pal.inkPrimary : "black"
                        name: isl.mode === "mic" ? (isl.micMuted ? "mic_off" : "mic") : (isl.muted ? "volume_off" : (isl.vol < 0.5 ? "volume_down" : "volume_up"))
                        glyph: "" } }
                WavyLine {
                    readonly property bool mic: isl.mode === "mic"
                    visible: !mic || !isl.micMuted
                    width: parent.width - isl.bh - 48; height: 18; anchors.verticalCenter: parent.verticalCenter
                    value: mic ? isl.micVol : isl.muted ? 0 : Math.min(1, isl.vol); moving: false; seekable: true
                    externalPhase: 0
                    color: isl.pal ? isl.pal.primary : "white"; track: isl.pal ? isl.pal.track : "#444"
                    onMoved: function(v) { if (mic) { isl.source.audio.volume = v; isl.show("mic", 1600) } else { Vol.set(isl.bar.sink, v); isl.show("volume", 1600) } }
                }
                Text { visible: isl.mode === "mic" && isl.micMuted; width: parent.width - isl.bh - 48; anchors.verticalCenter: parent.verticalCenter
                    text: Tr.t("Microphone off"); color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
                Text { width: 30; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; visible: isl.mode !== "mic" || !isl.micMuted
                    text: isl.mode === "mic" ? Math.round(isl.micVol * 100) : isl.muted ? "0" : Math.round(isl.vol * 100); color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.Medium }
            }
        }

        // ---------- V8.20: the brightness: a sun whose rays grow with it, and the same wavy level ----------
        Face {
            id: brFace
            name: "bright"; width: isl.levelW; height: isl.bh
            readonly property real v: Math.max(0, Bright.pct) / 100
            property real shown: v
            Behavior on shown { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            Row {
                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 16
                spacing: 10
                Item { width: isl.bh - 10; height: width; anchors.verticalCenter: parent.verticalCenter
                    Blob { anchors.fill: parent; kind: Look.shape; color: isl.pal ? isl.pal.primary : "white" }
                    SunMark { anchors.centerIn: parent; width: Math.round(parent.width * 0.68); height: width; v: brFace.shown; color: isl.pal ? isl.pal.inkPrimary : "black" } }
                WavyLine {
                    width: parent.width - isl.bh - 48; height: 18; anchors.verticalCenter: parent.verticalCenter
                    value: brFace.shown; moving: false; seekable: true
                    color: isl.pal ? isl.pal.primary : "white"; track: isl.pal ? isl.pal.track : "#444"
                    onMoved: function(v) { Bright.put(v * 100); isl.show("bright", 1600) }
                }
                Text { width: 30; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight
                    text: Math.max(0, Bright.pct); color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.Medium }
            }
        }

        // ---------- the charger: plugged in or out ----------
        // plugged in: the bolt pops in with two rings spreading from it, a glow sweeps through the island,
        // the bar fills up to the battery level and the number counts up. Unplugged: the bolt drops out, the
        // battery icon falls in with a small bounce, the bar shows what is left.
        Face {
            id: chgFace
            name: "charge"; width: 340; height: isl.bh
            readonly property bool on: isl.plugged
            readonly property color green: isl.pal ? isl.pal.primary : "#9be08f"       // (V9.1.3: your wallpaper's color)
            readonly property color tone: on ? green : (isl.bar && isl.bar.battPct <= 15 ? Look.bad : (isl.pal ? isl.pal.primary : "white"))
            property real fillV: 0          // the bar, 0..1
            property real shown: 0          // the number
            property real pop: 1            // the icon's size
            property real ring: 1           // 0..1: the rings spreading
            property real sweep: 1          // 0..1: the glow going through
            onActChanged: if (act) { chgAnim.stop(); chgAnim.start() }
            readonly property real pct: isl.bar ? isl.bar.battPct : 0
            onPctChanged: if (!chgAnim.running) { fillV = pct / 100; shown = pct }
            ParallelAnimation {
                id: chgAnim
                SequentialAnimation {
                    PropertyAction { target: chgFace; property: "pop"; value: 0.2 }
                    PauseAnimation { duration: 120 }
                    NumberAnimation { target: chgFace; property: "pop"; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 3 }
                }
                SequentialAnimation {
                    PropertyAction { target: chgFace; property: "ring"; value: 0 }
                    PauseAnimation { duration: 160 }
                    NumberAnimation { target: chgFace; property: "ring"; to: 1; duration: 1100; easing.type: Easing.OutCubic }
                }
                SequentialAnimation {
                    PropertyAction { target: chgFace; property: "sweep"; value: 0 }
                    PauseAnimation { duration: 220 }
                    NumberAnimation { target: chgFace; property: "sweep"; to: 1; duration: 1300; easing.type: Easing.InOutQuad }
                }
                SequentialAnimation {
                    PropertyAction { target: chgFace; property: "fillV"; value: chgFace.on ? 0 : chgFace.pct / 100 }
                    PropertyAction { target: chgFace; property: "shown"; value: chgFace.on ? 0 : chgFace.pct }
                    PauseAnimation { duration: 200 }
                    ParallelAnimation {
                        NumberAnimation { target: chgFace; property: "fillV"; to: chgFace.pct / 100; duration: 1200; easing.type: Easing.OutCubic }
                        NumberAnimation { target: chgFace; property: "shown"; to: chgFace.pct; duration: 1200; easing.type: Easing.OutCubic }
                    }
                }
            }
            // the glow that goes through once: drawn as a round, soft-ended pill (a Rectangle with a gradient
            // ignores its radius and showed square ends), then only moved
            Canvas {
                id: glow
                visible: chgFace.on && chgFace.sweep > 0 && chgFace.sweep < 1
                width: 110; height: parent.height - 12; y: 6
                x: 8 + (parent.width - 16 - width) * chgFace.sweep
                opacity: Math.sin(Math.PI * chgFace.sweep) * 0.8
                onPaint: {
                    const c = getContext("2d"); c.reset()
                    const w = width, h = height, r = h / 2
                    c.beginPath(); c.moveTo(r, 0); c.lineTo(w - r, 0); c.arc(w - r, r, r, -Math.PI / 2, Math.PI / 2)
                    c.lineTo(r, h); c.arc(r, r, r, Math.PI / 2, Math.PI * 1.5); c.closePath(); c.clip()
                    const g = c.createLinearGradient(0, 0, w, 0)
                    g.addColorStop(0, "rgba(155,224,143,0)"); g.addColorStop(0.5, "rgba(155,224,143,0.85)"); g.addColorStop(1, "rgba(155,224,143,0)")
                    c.fillStyle = g; c.fillRect(0, 0, w, h)
                }
                Component.onCompleted: requestPaint()
            }
            Row {
                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 16
                spacing: 10
                Item { width: isl.bh - 10; height: width; anchors.verticalCenter: parent.verticalCenter
                    // two rings spreading out of the icon
                    Repeater {
                        model: 2
                        delegate: Rectangle {
                            required property int index
                            readonly property real r: Math.max(0, Math.min(1, chgFace.ring * 1.25 - index * 0.25))
                            visible: chgFace.on && r > 0 && r < 1
                            anchors.centerIn: parent
                            width: parent.width * (1 + 0.32 * r); height: width; radius: Look.sq ? 0 : Look.rk * (width / 2)
                            color: "transparent"; border.width: 2; border.color: chgFace.green
                            opacity: (1 - r) * 0.9
                        }
                    }
                    Blob { anchors.fill: parent; kind: Look.shape; scale: 0.85 + 0.15 * chgFace.pop
                        color: chgFace.on ? chgFace.green : (isl.pal ? isl.pal.container : "#333")
                        Behavior on color { ColorAnimation { duration: 300 } } }
                    MIcon { anchors.centerIn: parent; size: 16; filled: true; glyph: ""
                        name: chgFace.on ? "bolt" : (chgFace.pct <= 15 ? "battery_alert" : "battery_full")
                        scale: chgFace.pop; rotation: (1 - chgFace.pop) * (chgFace.on ? -40 : 25)
                        color: chgFace.on ? "#0f2a0c" : (isl.pal ? isl.pal.inkContainer : "white") }
                }
                Column {
                    width: parent.width - isl.bh - 66; anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Text { text: chgFace.on ? (chgFace.pct >= 99 ? Tr.t("Fully charged") : Tr.t("Charging")) : Tr.t("On battery")
                        color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium }
                    Rectangle {
                        width: parent.width; height: 5; radius: Look.sq ? 0 : Look.rk * (2.5)
                        color: isl.pal ? isl.pal.track : "#444"
                        Rectangle {
                            width: Math.max(height, parent.width * chgFace.fillV); height: parent.height; radius: Look.sq ? 0 : Look.rk * (2.5); clip: true
                            color: chgFace.tone
                            Behavior on color { ColorAnimation { duration: 300 } }
                            // a light that runs along the bar while it charges
                            Rectangle {
                                visible: chgFace.on && chgFace.act
                                width: 16; height: parent.height; radius: Look.sq ? 0 : Look.rk * (height / 2)
                                property real k: 0
                                x: (parent.width - width) * k
                                color: "white"
                                opacity: Math.sin(Math.PI * k) * 0.55
                                NumberAnimation on k { from: 0; to: 1; duration: 1100; loops: Animation.Infinite; running: chgFace.on && chgFace.act }
                            }
                        }
                    }
                }
                Text { width: 40; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight
                    text: Math.round(chgFace.shown) + "%"; color: chgFace.on ? chgFace.green : (isl.pal ? isl.pal.fg : "white")
                    font.family: Fonts.numbers; font.pixelSize: 14; font.weight: Font.DemiBold }
            }
        }

        // ---------- workspace ----------
        Face {
            name: "ws"; width: isl.tw; height: isl.bh
            Row {
                id: wsRow
                anchors.centerIn: parent
                spacing: 7
                Text { id: wsWord; visible: isl.wsWordFits; anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Workspace"); color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium; rightPadding: 4 }
                // V6.80: the bar's own workspaces (WsStrip.qml): every style and the Animation of Settings > Bar
                // (it showed only dots or numbers for the newer styles, and its own fixed movement)
                Loader {
                    id: wsStrip
                    anchors.verticalCenter: parent.verticalCenter
                    active: isl.bar !== null && isl.bar !== undefined
                    sourceComponent: WsStrip { host: isl.bar; h: isl.bh; interactive: false; on: isl.wsSeen }
                }
            }
        }

    }

    // ---------- the card: the player or a notification, just beside the bar ----------
    // The card uses its own surface, aligned to the island’s edge.
    Item {
        parent: isl.bar && isl.bar.cardRoot ? isl.bar.cardRoot : isl.parent
        x: isl.x; y: isl.y; width: isl.width; height: isl.height
        visible: isl.visible
        z: 30
        Item {
            id: card
            // V9.1.7: it pours out of the part of the bar the island stands in, like every card of the bar (pour.js)
            property real t: 0
            readonly property bool out: isl.big
            readonly property real joinSpan: isl.bar ? isl.bar.joinSpan : 0
            readonly property bool rooted: !!isl.bar && isl.bar.roots && isl.bar.on
            onOutChanged: {
                if (joinSpan === 0 && !rooted && t > 0) t = P.turn(t, out, give)
                const enter = isl.cardMode === "notif" ? 280 : 480
                const leave = isl.bar && isl.bar.popNext !== null ? 145 : isl.cardMode === "notif" ? 180 : 280
                tA.stop(); tA.to = out ? 1 : 0
                tA.duration = Math.max(1, out ? Look.ms(enter) * (1 - t) : Look.ms(leave) * t)
                tA.start()
            }
            SampledMotion { id: tA; target: card; property: "t"; frameInterval: 1000 / (isl.cardMode === "notif" ? 60 : 90)
                easing.type: Easing.Linear; onFinished: if (!isl.big) isl.cardMode = "" }
            visible: t > 0.01
            readonly property real give: Math.min(1.3, 0.8 * Look.give)
            property real cwA: isl.cw
            property real chA: isl.ch
            Behavior on cwA { enabled: card.t > 0.5; NumberAnimation { duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
            Behavior on chA { enabled: card.t > 0.5; NumberAnimation { duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
            // The card grows from the island's edge with the same motion as the other bar cards.
            readonly property real kh: rooted ? P.smooth(t) : joinSpan > 0 ? P.islandHeight(t) : P.high(t, out, give)
            readonly property real startW: joinSpan > 0 && jt.host ? jt.host.hw : Math.max(isl.width, cwA * (0.38 + 0.62 * Look.broad))
            readonly property real part: joinSpan > 0 && jt.host ? P.islandPart(cwA, jt.host.hw, startW)
                : Math.min(0.97, startW / Math.max(1, cwA))
            readonly property real kw: rooted ? (jt.grows ? part + (1 - part) * kh : 1)
                : joinSpan > 0 ? P.islandWidth(t, part) : P.wide(t, out, give, part)
            readonly property real fit: P.fit(kw, kh, Look.broad)
            // The chosen island slot sets the final center. Start from the host that actually paints the glass.
            readonly property real mid: isl.partMid < 0 ? isl.width / 2 : isl.partMid - isl.x
            function leftFor(w) { return Math.max(-isl.x, Math.min(isl.areaW - isl.x - w, mid - w / 2)) }
            readonly property real center: isl.x + mid
            readonly property var islandBox: joinSpan <= 0 ? null
                : P.islandBox(t, cwA, chA, isl.areaW, jt.host ? jt.host.hx + jt.host.hw / 2 : center,
                              center, part, P.joinInset(jt.host, t, joinSpan), jt.host ? jt.host.hw : 0)
            height: islandBox ? islandBox.height : Math.max(0, chA * kh)
            width: islandBox ? islandBox.width : Math.min(isl.areaW, Math.max(20, cwA * kw))
            x: islandBox ? islandBox.x - isl.x : leftFor(width)
            y: isl.down ? isl.bh : -height
            // (Joint of the original V9.1.7: the host opens as wide as the card, grows; no from/throat here)
            Joint { id: jt; anchors.fill: parent; fill: isl.fill; down: isl.down; at: isl.x + card.x
                grows: isl.bar ? isl.bar.cardGrows : false
                host: isl.bar ? isl.bar.pourHostFor(isl) : null
                paintRoot: isl.bar ? isl.bar.islandGlass : null; hostHeight: isl.bh
                roundedJoin: card.joinSpan > 0
                stitchShoulders: true
                revealRounding: card.joinSpan > 0 ? 1 - P.smooth(card.t) : 0
                progress: P.clamp(card.t / (card.joinSpan || 0.6))
                wallL: 0; wallR: 0 }
            Fog { under: jt; on: !jt.merged; r: Look.sq ? 0 : Look.rk * Math.min(28, height / 2); flatT: isl.down && jt.tl < 6 && jt.tr < 6; flatB: !isl.down && jt.tl < 6 && jt.tr < 6 }
            HoverHandler { id: hovC }
            CardReveal {
              glass: jt
              settledSize: Qt.size(Math.min(isl.cw, isl.areaW), isl.ch)
              rounding: card.joinSpan > 0 && card.t < 0.999 && !Look.sq
              Item {
                id: hold
                x: card.joinSpan > 0 ? card.leftFor(width) - card.x : (card.width - width) / 2
                y: isl.down ? 0 : card.height - height
                width: card.cwA; height: card.chA
                opacity: card.joinSpan > 0 || card.rooted ? 1 : P.seen(card.kw, card.kh, card.out, Look.broad)
                scale: card.joinSpan > 0 || card.rooted ? 1 : card.fit
                transformOrigin: isl.down ? Item.Top : Item.Bottom

            // ---------- a notification ----------
            Loader {
                id: notice
                active: isl.cardShown && isl.cardMode === "notif"
                asynchronous: card.joinSpan > 0
                x: Math.round((hold.width - width) / 2)
                y: isl.down ? 0 : hold.height - height
                sourceComponent: Face {
                    name: "notif"; inCard: true; width: 440; height: 96
                    Item {
                        id: nIc
                        x: 16; y: 16; width: 46; height: 46
                        Blob { anchors.fill: parent; kind: Look.shape; color: isl.pal ? isl.pal.container : "#333" }
                        Image { id: nImg; anchors.centerIn: parent; width: 24; height: 24; asynchronous: true; sourceSize.width: 48; sourceSize.height: 48
                            source: isl.said.icon !== "" ? (isl.said.icon.indexOf("/") === 0 ? "file://" + isl.said.icon : Icons.get(isl.said.icon, true)) : Icons.get((isl.said.app || "dialog-information").toLowerCase(), true)
                            visible: status === Image.Ready }
                        MIcon { anchors.centerIn: parent; size: 20; filled: true; name: "notifications"; glyph: ""; visible: nImg.status !== Image.Ready
                            color: isl.pal ? isl.pal.inkContainer : "white" }
                    }
                    Column {
                        x: 74; y: 14; width: parent.width - 74 - 46; spacing: 2
                        Text { text: isl.said.app || Tr.t("Notification"); color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.main; font.pixelSize: 11 }
                        Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: isl.said.sum
                            color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
                        Text { width: parent.width; elide: Text.ElideRight; maximumLineCount: 1; textFormat: Text.PlainText
                            text: isl.said.body; color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.main; font.pixelSize: 12 }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: { isl.note = null; isl.bar.run("\"$HOME/.local/bin/rice-cc\" open") } }
                    Rectangle {
                        anchors.right: parent.right; anchors.rightMargin: 10; y: 10; width: 28; height: 28; radius: Look.sq ? 0 : Look.rk * (14)
                        color: xm.containsMouse ? (isl.pal ? isl.pal.cardHi : "#444") : "transparent"
                        MIcon { anchors.centerIn: parent; size: 15; name: "close"; glyph: ""; color: isl.pal ? isl.pal.dim : "#aaa" }
                        MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { if (isl.note && isl.nf) isl.nf.dismiss(isl.note); isl.note = null } }
                    }
                }
            }

            Item {
                id: panelPage
                anchors.fill: parent
                opacity: isl.cardMode === "panel" ? 1 : 0
                Behavior on opacity { enabled: card.t > 0.01; NumberAnimation { duration: Look.ms(180) } }
                visible: opacity > 0
            }
            Loader {
                id: islandPage
                active: isl.panelKind !== "" || isl.cardMode === "panel"
                onLoaded: if (isl.panelKind !== "") item.showEmbedded(isl.panelKind)
                sourceComponent: BarPop {
                    embeddedInto: panelPage
                    t: card.t
                    joinSpan: card.joinSpan
                    areaW: isl.areaW
                    down: isl.down
                    hug: true
                    pal: isl.bar.panelPalette
                    hugFill: isl.fill
                    wx: isl.bar.wx
                    st: isl.bar.st
                    sink: isl.bar.sink
                    keys: isl.bar.cardKeys
                    onEmbeddedClosed: isl.closeCards()
                }
            }

            // ---------- the player ----------
            Loader {
                id: media
                property real presentation: isl.cardMode === "media" ? 1 : 0
                Behavior on presentation { enabled: card.t > 0.01; NumberAnimation { duration: Look.ms(180) } }
                opacity: presentation
                active: isl.cardShown && (isl.cardMode === "media" || presentation > 0)
                asynchronous: card.joinSpan > 0
                x: Math.round((parent.width - width) / 2)
                y: isl.down ? 0 : parent.height - height
                sourceComponent: Face {
                    name: "media"; inCard: true; width: 470; height: isl.mediaHeight
                    readonly property alias meter: mediaMark
                    ShapeImage {
                        x: 16; y: 16; width: 78; height: 78
                        kind: Look.shape; source: Player.art
                        empty: isl.pal ? isl.pal.container : "#333"; fallbackColor: isl.pal ? isl.pal.inkContainer : "#ccc"
                    }
                    Column {
                        x: 110; y: 18; width: parent.width - 110 - 70; spacing: 3
                        Text { text: (Player.p && Player.p.identity ? Player.p.identity : Tr.t("Music")).toUpperCase(); color: isl.pal ? isl.pal.primary : "#aaa"
                            font.family: Fonts.main; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.2 }
                        Text { width: parent.width; elide: Text.ElideRight; text: Player.title; color: isl.pal ? isl.pal.fg : "white"
                            font.family: Fonts.main; font.pixelSize: 17; font.weight: Font.DemiBold }
                        Text { width: parent.width; elide: Text.ElideRight; text: Player.has ? Player.artist : Tr.t("Start some music"); color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.main; font.pixelSize: 13 }
                    }
                    PlaybackMark {
                        id: mediaMark
                        x: parent.width - 58; y: 22; h: 22; bars: 5
                        visible: Player.playing
                        opacity: expandedBeatWindow.visible ? 0 : 1
                    }
                    Text { visible: Player.has; x: 16; y: 110; width: 38; text: Player.clock(Player.pos); color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.numbers; font.pixelSize: 11 }
                    WavyLine {
                        visible: Player.has
                        x: 56; y: 105; width: parent.width - 112; height: 22
                        value: Player.frac; moving: false; seekable: true
                        color: isl.pal ? isl.pal.primary : "white"; track: isl.pal ? isl.pal.track : "#444"
                        onMoved: function(v) { Player.seekTo(v) }
                    }
                    Text { visible: Player.has; x: parent.width - 52; y: 110; width: 38; horizontalAlignment: Text.AlignRight
                        text: Player.length > 0 ? "-" + Player.clock(Player.length - Player.pos) : ""; color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.numbers; font.pixelSize: 11 }
                    Row {
                        visible: Player.has
                        anchors.horizontalCenter: parent.horizontalCenter; y: 134
                        spacing: 22
                        Btn { icon: "skip_previous"; onHit: Player.prev() }
                        // play / pause: your shape while it plays, a circle while it waits; pressing squeezes it
                        Item {
                            width: 40; height: 40; anchors.verticalCenter: parent.verticalCenter
                            Blob { anchors.fill: parent; kind: Player.playing ? Look.shape : "circle"; color: isl.pal ? isl.pal.primary : "white"
                                scale: pm.pressed ? 0.86 : (pm.containsMouse ? 1.06 : 1)
                                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                            }
                            MIcon { anchors.centerIn: parent; size: 20; filled: true; name: Player.playing ? "pause" : "play_arrow"; glyph: ""
                                color: isl.pal ? isl.pal.inkPrimary : "black" }
                            MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Player.toggle() }
                        }
                        Btn { icon: "skip_next"; onHit: Player.next() }
                    }
                    MouseArea { x: parent.width - 40; y: parent.height - 40; width: 30; height: 30; cursorShape: Qt.PointingHandCursor
                        visible: isl.pinned; onClicked: isl.pinned = false
                        MIcon { anchors.centerIn: parent; size: 16; name: "keyboard_arrow_up"; glyph: ""; color: isl.pal ? isl.pal.dim : "#aaa"; rotation: isl.down ? 0 : 180 } }
                }
            }
              }
            }
        }
    }

    // Publish one sample for both meters, so they can be composited together.
    property var sampledBeatLevels: []
    function beatSettled(a, b) {
        return (!beatWindow.visible || beatWindow.sameHeights(a, b))
            && (!expandedBeatWindow.visible || expandedBeatWindow.sameHeights(a, b))
    }
    onMeterVisibleChanged: {
        sampleBeat.stop()
        sampledBeatLevels = meterVisible ? IslandBeat.levels : []
    }
    Connections {
        target: isl.meterVisible ? IslandBeat : null
        function onLevelsChanged() { if (!sampleBeat.running) sampleBeat.start() }
    }
    Timer {
        id: sampleBeat
        interval: 42
        onTriggered: {
            const target = IslandBeat.levels
            const current = isl.sampledBeatLevels
            if (target.length !== current.length) {
                isl.sampledBeatLevels = target
                return
            }
            // Ease sharp changes without adding frames or repaints to the glass.
            const next = target.map((value, i) => {
                const delta = value - current[i]
                return Math.abs(delta) < 0.25 ? value : current[i] + delta * (delta > 0 ? 0.42 : 0.27)
            })
            if (isl.beatSettled(next, target)) isl.sampledBeatLevels = target
            else {
                isl.sampledBeatLevels = next
                sampleBeat.restart()
            }
        }
    }

    // Draw the playback indicators on tiny surfaces and leave the blurred bar idle.
    BeatSurface {
        id: beatWindow
        visible: isl.idleBeat && fIdle.opacity >= 0.99
            && isl.squeeze === 0 && isl.bar.swap === 0 && Math.abs(isl.bar.slideOffset) < 0.5
        meter: idleMark
        barX: isl.x + fIdle.x + idleRow.x + idleMark.x
        barY: isl.y + fIdle.y + idleRow.y + idleMark.y
        WlrLayershell.namespace: "rice-island-beat"
    }
    BeatSurface {
        id: expandedBeatWindow
        meter: media.item ? media.item.meter : null
        visible: isl.playerBeat && meter !== null && media.item.opacity >= 0.99
            && isl.bar.swap === 0 && Math.abs(isl.bar.slideOffset) < 0.5
        barX: meter ? isl.x + card.x + hold.x + media.x + media.item.x + meter.x : 0
        barY: meter ? isl.y + card.y + hold.y + media.y + media.item.y + meter.y : 0
        WlrLayershell.namespace: "rice-island-player-beat"
    }

    component BeatSurface: PanelWindow {
        id: meterWindow
        property Item meter: null
        property real barX: 0
        property real barY: 0
        screen: isl.bar ? isl.bar.screen : null
        color: "transparent"
        anchors { left: true; top: isl.down; bottom: !isl.down }
        readonly property real sideMargin: visible ? Math.round(isl.bar.gap + barX) : 0
        readonly property real edgeMargin: visible
            ? Math.round(isl.bar.gap + (isl.down ? barY : isl.bh - barY - implicitHeight)) : 0
        margins { left: meterWindow.sideMargin; top: isl.down ? meterWindow.edgeMargin : 0; bottom: isl.down ? 0 : meterWindow.edgeMargin }
        implicitWidth: meter ? Math.ceil(meter.width) : 0
        implicitHeight: meter ? meter.height : 0
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}
        function sameHeights(a, b) {
            for (let i = 0; i < mark.bars; i++)
                if (mark.heightAt(i, a) !== mark.heightAt(i, b)) return false
            return true
        }
        PlaybackMark {
            id: mark
            bars: meterWindow.meter ? meterWindow.meter.bars : 0
            barWidth: meterWindow.meter ? meterWindow.meter.barWidth : 0
            spacing: meterWindow.meter ? meterWindow.meter.spacing : 0
            interpolateBands: meterWindow.meter ? meterWindow.meter.interpolateBands : false
            h: meterWindow.implicitHeight
            pixelStep: 2
            levels: meterWindow.visible ? isl.sampledBeatLevels : []
        }
    }

    // Only the countdown surface submits new buffers while the notification stays open.
    PanelWindow {
        id: noteMeter
        screen: isl.bar ? isl.bar.screen : null
        visible: !!isl.bar && isl.visible && isl.bar.shownBar && !Look.locked
            && notice.item !== null && isl.cardMode === "notif" && card.t >= 0.99
        color: "transparent"
        anchors { left: true; top: isl.down; bottom: !isl.down }
        readonly property point mark: {
            if (!visible || !notice.item) return Qt.point(0, 0)
            const x = isl.bar.gap + isl.x + card.x + hold.x + notice.x + notice.item.x + 74
            const y = isl.y + card.y + hold.y + notice.y + notice.item.y + notice.item.height - 22
            return Qt.point(Math.round(x), Math.round(isl.bar.gap + (isl.down ? y : isl.bh - y - implicitHeight)))
        }
        margins { left: noteMeter.mark.x; top: isl.down ? noteMeter.mark.y : 0; bottom: isl.down ? 0 : noteMeter.mark.y }
        implicitWidth: 346
        implicitHeight: 14
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "rice-island-countdown"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}
        WavyLine {
            anchors.fill: parent
            value: isl.noteLeft; handle: false; moving: false; thick: 3
            externalPhase: (noteRun.last % 1600) / 1600 * Math.PI * 2
            color: isl.pal ? isl.pal.primary : "white"; track: isl.pal ? isl.pal.track : "#444"
        }
    }

    // one face of the island: it shows when its mode is on, after the shape has begun to grow
    component Face: Item {
        id: fc
        property string name: ""
        property bool inCard: false
        readonly property bool act: inCard ? ((name === "media" && media.presentation > 0) || (isl.cardMode === name && (card.joinSpan > 0 ? isl.cardShown : isl.big))) : isl.faceNow === name
        x: Math.round((parent.width - width) / 2)
        y: isl.down ? 0 : Math.round(parent.height - height)
        // The small pill faces wait until their text fits. The card viewport reveals its face.
        readonly property bool seen: act && (inCard || (parent.width >= width * 0.82 && parent.height >= height * 0.82))
        opacity: 0
        scale: act || (inCard && card.joinSpan > 0) ? 1 : 0.94
        visible: opacity > 0.01
        enabled: act
        // the old face leaves first, then the new one comes in. (Two animations: with one that read its length from `act`, the
        // old face could take the long one, and both were on top of each other)
        onSeenChanged: {
            inA.stop(); outA.stop()
            if (inCard && card.joinSpan > 0) opacity = seen ? 1 : 0
            else if (seen) inA.start()
            else outA.start()
        }
        Component.onCompleted: opacity = seen ? 1 : 0
        SequentialAnimation { id: inA; PauseAnimation { duration: 20 } NumberAnimation { target: fc; property: "opacity"; to: 1; duration: 190; easing.type: Easing.OutCubic } }
        NumberAnimation { id: outA; target: fc; property: "opacity"; to: 0; duration: 80 }
        Behavior on scale { enabled: fc.inCard && card.joinSpan === 0; NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.decel } }
    }
    // Pixel-quantized heights keep quiet or repeated samples from repainting.
    component PlaybackMark: Row {
        id: eq
        property int bars: 4
        property real barWidth: 3.5
        property real h: 14
        property int pixelStep: 1
        property bool interpolateBands: false
        property var levels: []
        function heightAt(i, values) {
            if (values.length !== 4)
                return Math.round(Math.max(4, h * [0.52, 0.84, 0.66, 0.39, 0.56][i]))
            const at = interpolateBands ? i * (values.length - 1) / (bars - 1) : i % values.length
            const low = Math.floor(at), high = Math.ceil(at)
            const level = values[low] + (values[high] - values[low]) * (at - low)
            return pixelStep * Math.round((4 + (h - 4) * level / 10) / pixelStep)
        }
        height: h
        spacing: 2.5
        Repeater {
            model: eq.bars
            delegate: Rectangle {
                id: bb
                width: eq.barWidth; radius: Look.sq ? 0 : Look.rk * width / 2; anchors.verticalCenter: parent.verticalCenter
                color: isl.pal ? isl.pal.primary : "white"
                required property int index
                height: eq.heightAt(index, eq.levels)
            }
        }
    }
    component Btn: Item {
        id: bt
        property string icon: ""
        signal hit()
        width: 34; height: 34
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * (width / 2); color: isl.pal ? isl.pal.fg : "white"; opacity: bm.containsMouse ? 0.1 : 0
            Behavior on opacity { NumberAnimation { duration: 140 } } }
        MIcon { anchors.centerIn: parent; size: 20; filled: true; name: bt.icon; glyph: ""; color: isl.pal ? isl.pal.fg : "white" }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bt.hit() }
    }
}
