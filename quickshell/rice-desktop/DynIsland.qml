import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import QtQuick
import "dynisland" as Island

// The island of the Dynamic bar style: it sits where the clock is and grows into whatever happens right now.
//   idle    the time (and, while music plays, the cover in your shape and a playback mark)
//   media   point at it (or click it): the player, with the cover in your shape, a wavy progress line you can
//           drag, and a play button that changes shape while it plays
//   volume  the volume or the microphone changed: a level you can drag; V8.20: the brightness of the screen too
//   ws      you switched workspace: which one
//   notif   a notification came in (the shell shows notifications): its icon in your shape, the text, and a
//           wave that runs out while it stays
//   rec     the screen is being recorded: the time, the microphone and stop
// The controller owns the active mode. The pill paints it, and the panel only exists while shown.
// The small things (time, volume, workspace, recording) change the island in the bar itself; the player and notifications pour
// out of the part of the bar it stands in, one piece with it (V9.1.7: Joint.qml, like the other cards), so the bar is never
// covered. A click opens the cards of the bar: the month, or what you chose in Settings (BarPop.qml).
Item {
    id: island
    property var bar: null
    property var pal: null                     // NPal of the bar
    property var nf: null                      // Notifs.qml
    readonly property int bh: bar ? bar.barH : 38
    readonly property bool down: !bar || !bar.atBottom     // grows downwards (bar at the top)
    readonly property var cfg: bar ? bar.bc : ({})
    // Settings > Dynamic island > Dynamic island off: only the clock (it grows into nothing; a click still opens Today)
    readonly property bool dynamic: cfg.island_dynamic !== false
    function on(k) { return dynamic && cfg[k] !== false }

    Instantiator { model: island.visible && island.cardShown && island.cardMode === "media" && !Look.locked ? 1 : 0; delegate: QtObject { Component.onCompleted: Player.hold(); Component.onDestruction: Player.release() } }
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [island.source] }
    readonly property bool micMuted: source && source.audio ? source.audio.muted : false
    readonly property real micVol: source && source.audio && !source.isSink ? Math.min(1, source.audio.volume) : 0
    function setMic(v) {
        if (!source || !source.audio) return
        source.audio.volume = v
        show("mic", 1600)
    }
    // One monitor shows hardware feedback. Window and playback state still belongs to each bar.
    readonly property bool feedback: ready && visible && !ghost && bar && bar.shownBar && !bar.extra
    readonly property int volumePercent: Math.round(vol * 100)
    readonly property int micPercent: Math.round(micVol * 100)

    // ---------- what it shows ----------
    // the island in the bar: the time, or for a moment the volume, the microphone or the workspace, or the recording
    // the card beside the bar: a notification or the player
    property string flash: ""                  // volume | mic | bright | ws (for a moment)
    property bool hoverOpen: false
    property bool pinned: false                // the player, opened from the info card
    property var note: null                    // the notification it shows
    property var said: ({ app: "", icon: "", sum: "", body: "" })      // what it says, also while the card goes
    onNoteChanged: if (note) said = { app: String(note.appName || ""), icon: String(note.appIcon || ""), sum: String(note.summary || ""), body: String(note.body || "").replace(/<[^>]*>/g, "") }
    readonly property string mode: flash !== "" ? flash : (bar && bar.recOn ? "rec" : "idle")
    readonly property string cardWant: note ? "notif"
        : ((pinned || hoverOpen) && Player.has && !ghost && !(bar && bar.cardOpen) ? "media" : "")
    readonly property bool big: cardWant !== ""
    function show(what, ms) {
        const level = what === "volume" || what === "mic" || what === "bright"
        if (!level && bar && bar.joinedVisible) return
        flash = what
        flashT.interval = ms
        flashT.restart()
    }
    Timer { id: flashT; onTriggered: island.flash = "" }
    // no island on the bar: only the card shows (the clock or a key asked for it), in the middle of the bar
    property bool ghost: false
    // the cards you opened (not the ones that come and go by themselves): Esc, the desktop or another window close them
    readonly property bool sticky: big && pinned
    function closeCards() { pinned = false; hoverOpen = false }
    // Another window taking the focus closes the opened card. Opening the card takes the keyboard, so the window
    // that had it (Settings, a browser) lets it go: that is not "another window" and must not close the card again
    // (it did: with any window open the card closed as soon as it opened).
    property real openedAt: 0
    onStickyChanged: if (sticky) openedAt = Date.now()
    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() {
            if (!island.sticky || ToplevelManager.activeToplevel === null || Date.now() - island.openedAt < 600) return
            island.closeCards()
        }
    }
    // a click on it, and rice-dashboard: the cards of the bar
    readonly property string clickKind: ({ system: "system", weather: "weather", music: "music" })[cfg.island_tab] || "calendar"

    property bool ready: false
    Timer { running: true; interval: 2500; onTriggered: island.ready = true }
    readonly property real vol: bar ? bar.vol : 0
    readonly property bool muted: bar ? bar.muted : false
    onVolumePercentChanged: if (feedback && Vol.look === "pill" && on("island_volume")) show("volume", 1600)
    onMutedChanged: if (feedback && Vol.look === "pill" && on("island_volume")) show("volume", 1600)
    onMicPercentChanged: if (feedback && Vol.look === "pill" && on("island_volume") && source && !source.isSink) show("mic", 1600)
    onMicMutedChanged: if (feedback && Vol.look === "pill" && on("island_volume")) show("mic", 1600)
    // V8.20: the brightness keys (Bright.qml)
    Connections { target: Bright; function onKeyed() { if (island.feedback && Vol.look === "pill" && island.on("island_volume")) island.show("bright", 1600) } }
    // the charger: plugged in or out (UPower's "on battery", which also works when a laptop holds its battery
    // below full and so never says "charging")
    readonly property bool plugged: bar ? bar.plugged : false
    onPluggedChanged: if (ready && !ghost && bar && bar.hasBatt && on("island_charge")) show("charge", 3200)
    readonly property int wsId: bar ? bar.focusedId : 1
    onWsIdChanged: if (ready && !ghost && on("island_ws") && flash !== "volume" && flash !== "bright") show("ws", 1100)
    Connections {
        target: island.nf
        ignoreUnknownSignals: true
        function onShowed(n) {
            if (island.ghost || !island.bar || !island.bar.islandNotifs || n.urgency === 2) return
            if (island.bar.centerCardOpen) {
                island.noteDot = true
                dotT.restart()
                return
            }
            island.note = n
            island.noteLeft = 1; noteClock.restart()
        }
    }
    // rice-dashboard open / island: the card of the bar
    Trigger {
        path: island.bar && island.bar.extra ? "" : Quickshell.env("HOME") + "/.cache/rice/island-open"
        every: 1500
        onFired: function(line) {
            const p = String(line).trim().split(/\s+/)
            if (p.length < 2) return
            island.bar.openCard(({ system: "system", weather: "weather", music: "music" })[p[1]] || "calendar")
        }
    }
    property bool noteDot: false
    Timer { id: dotT; interval: 3800; onTriggered: island.noteDot = false }

    // it stays while the wave runs out; pointing at it holds the wave
    readonly property int noteLife: nf ? Math.max(3, nf.timeout) * 1000 : 5000
    property real noteLeft: 1
    Timer {
        id: noteClock
        interval: 100; repeat: true
        onTriggered: if (!island.hovering) island.noteLeft = Math.max(0, island.noteLeft - interval / island.noteLife)
    }
    Connections { target: island; function onNoteChanged() { if (!island.note) noteClock.stop() } }
    onNoteLeftChanged: if (noteLeft <= 0.001 && note) note = null


    // ---------- the weather beside the time (rice-weather, at most every half hour) ----------
    property string wCond: ""
    property string wTemp: ""
    Process {
        id: wProc
        command: ["bash", "-c", "f=\"$HOME/.cache/rice/weather.txt\"; [ -n \"$(find \"$f\" -mmin -30 2>/dev/null)\" ] || \"$HOME/.local/bin/rice-weather\" >/dev/null 2>&1; cat \"$f\" 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: {
            const p = text.trim().split("|")
            if (p.length >= 2) { island.wCond = p[0].trim(); island.wTemp = p[1].trim().replace(/^\+/, ""); } } }
    }
    Timer { interval: 1800000; repeat: true; triggeredOnStart: true; running: island.visible && !island.ghost && island.cfg.island_weather !== false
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
    readonly property real rest: Math.ceil((pill.idleWidth + 30) / 4) * 4
    readonly property bool alone: !bar || bar.islAlone
    readonly property real levelW: alone ? 300 : Math.max(rest, 240)
    readonly property real tw: {
        switch (mode) {
        case "volume": case "mic": case "bright": return levelW
        case "ws": return Math.max(rest, pill.workspaceWidth + 28)
        case "rec": return Math.max(rest, pill.recordWidth + 30)
        case "charge": return 340
        }
        return rest
    }
    readonly property string pillMode: mode
    // the surface of the panels (the control center, the clipboard, the desktop menu): the island, its card and every
    // piece joined to the bar use the same see-through glass as the cards of the bar (BarPop.qml: hugFill)
    property color fill: pal ? pal.surface : "#141414"
    property bool flatRest: false
    property real areaW: 1920                    // how wide the bar is (the card stays inside it)
    readonly property Item joint: cardItem ? cardItem.joint : null
    readonly property alias shell: pill            // (NiriBlur.qml)
    // V6.01: the middle of the bar part the island sits in (in the bar's coordinates; -1 = the island's own
    // middle). With more modules beside the island the card is centred on that part, so it lines up with it
    property real partMid: -1
    property Item part: null
    readonly property Item zone: part
    // its width in the bar
    property real heldW: 0
    Binding {
        target: island; property: "heldW"; value: island.tw
        when: !island.bar || !island.bar.joinedVisible
        restoreMode: Binding.RestoreNone
    }
    readonly property real restW: ghost ? 0 : heldW > 0 ? heldW : tw
    width: Math.round(restW); height: bh
    // a calm change of width: the modules beside it and the notch move with it, so no bounce here
    Behavior on width { NumberAnimation { duration: Look.ms(180); easing.type: Easing.OutCubic } }

    // the card: which one it shows (kept while it closes)
    property string cardMode: "media"
    onCardWantChanged: if (cardWant !== "") {
        cardMode = cardWant
        keepPanel = true
    }
    property bool keepPanel: false
    function retirePanel() {
        if (big) return
        keepPanel = false
        cardMode = ""
    }
    readonly property real cw: cardMode === "notif" ? 440 : 470
    readonly property real ch: cardMode === "notif" ? 96 : 184
    readonly property bool cardShown: big || keepPanel
    readonly property Item cardItem: panel.item
    // the whole card at rest, in the bar's coordinates (the bar puts the blur there: the blur stays still while the card
    // pours out and folds back, instead of stretching after the shape every frame)
    readonly property bool cardLive: cardShown
    // (the card at rest, from the middle of its part of the bar: the same place as card's own x/y with no neck)
    readonly property var cardRect: QtObject {
        readonly property real width: island.cardLive ? island.cw : 0
        readonly property real height: island.ch
        readonly property real x: Math.max(-island.x, Math.min(island.areaW - island.x - island.cw, (island.partMid < 0 ? island.width / 2 : island.partMid - island.x) - island.cw / 2))
        readonly property real y: island.down ? island.bh : -island.ch
    }

    // pointing at it: opens the player; cards close a moment after the pointer leaves (opened ones wait longer)
    readonly property bool hovering: pill.hovering || (cardItem ? cardItem.hovering : false)
    onHoveringChanged: {
        if (hovering) { closeT.stop(); pinT.stop(); if (bar && on("island_hover") && !big && !ghost && !bar.cardOpen) openT.restart() }
        else { openT.stop(); closeT.restart(); if (pinned) pinT.restart() }
    }
    Timer { id: openT; interval: 280; onTriggered: island.hoverOpen = Player.has && !island.bar.cardOpen }     // (V9.4.0: a click while it waited opened both, one over the other)
    Timer { id: closeT; interval: 450; onTriggered: island.hoverOpen = false }
    // a card of the bar comes out while the pointer still rests on the island: the player goes in first, or it would
    // show again under the card (issue #101)
    Connections {
        target: island.bar
        function onCardOpenChanged() {
            if (island.bar.cardOpen) {
                island.hoverOpen = false; openT.stop()
            } else if (island.on("island_hover") && Player.has && !island.pinned && island.hovering) {
                openT.restart()
            }
        }
    }
    Timer { id: pinT; interval: Math.max(2, island.cfg.island_close || 4) * 1000; onTriggered: island.pinned = false }
    // the player closes by itself when nothing plays any more
    onPlayingChanged: if (!playing && !hovering) { pinT.restart(); closeT.restart() }
    readonly property bool playing: Player.playing

    Shadow {
        anchors.fill: pill
        radius: pill.radius
        glass: pill
        offsetY: 0
        on: (island.bar ? island.bar.shadowOn : Look.shadows && Look.shadowBar) && !island.flatRest && !island.ghost
        size: Look.shadowSize * 0.5
        cutouts: island.bar ? island.bar.shadowCutsAt(island.x, island.y, width, height, extent) : []
    }
    Island.IslandPill { id: pill; isl: island }
    Loader {
        id: panel
        parent: island.bar && island.bar.cardRoot ? island.bar.cardRoot : island.parent
        x: island.x; y: island.y
        visible: island.visible
        z: 30
        active: island.cardShown
        sourceComponent: Island.IslandPanel {
            isl: island
            onRetired: Qt.callLater(island.retirePanel)
        }
    }
}
