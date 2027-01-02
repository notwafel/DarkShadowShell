import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// The desktop menu: right-click the desktop (where no window is). V8.10: a short list and nothing more: change the desktop,
// the wallpaper, a few places, lock. It drops out of the pointer, and one soft highlight glides from row to row.
// rice-deskmenu (the "deskmenu-open" file) opens it in the middle of the screen, e.g. from a key.
Scope {
    id: dm
    signal editRequested(var screen)
    property bool editing: false              // the widget editor is on: the desktop is busy, no menu
    property var holes: []                  // the windows of the widgets
    property string wallpaper: ""           // V9.2.1: how bright it is, is measured in the catcher's window (below)
    property bool open: false
    property var output: Mon.screen
    property real px: 0                       // where it was opened (in the screen)
    property real py: 0
    // Material 3 motion, like the control center: t runs evenly in time and every part eases on its own.
    // In: the card unfolds out of the pointer on emphasized-decelerate (a long, soft landing) with a slight
    // spring in size, its corners settle, then the rows come in one after another from below.
    // Out: a short emphasized-accelerate fade that sinks back a little.
    // t is moved by hand, with the length chosen right there (a Behavior with "open ? 900 : 170" sometimes started
    // before its length had switched, so after a few tries the opening ran in 0.17 s)
    property real t: 0
    NumberAnimation { id: tAnim; target: dm; property: "t"; easing.type: Easing.Linear }
    function animTo(v, ms) {
        tAnim.stop()
        tAnim.from = t; tAnim.to = v
        tAnim.duration = Math.max(1, Math.round(ms * Math.abs(v - t)))
        tAnim.start()
    }
    // the window is put on the screen first; the animation starts a moment later, once the compositor shows it.
    // When it has faded out, the window goes away again (nothing over your games)
    property bool shown: false
    Timer { id: goT; interval: 60; onTriggered: if (dm.shown) { dm.open = true; Look.hush(660); dm.animTo(1, Look.ms(620)) } }
    onTChanged: if (!open && !goT.running && t < 0.005) shown = false
    function quart(p) { p = Math.max(0, Math.min(1, p)); return 1 - Math.pow(1 - p, 4) }
    function back(p) { p = Math.max(0, Math.min(1, p)); const c = Math.min(2, 1.25 * Look.give); return 1 + (c + 1) * Math.pow(p - 1, 3) + c * Math.pow(p - 1, 2) }
    function accel(p) { p = Math.max(0, Math.min(1, p)); return p * p * p }
    readonly property real unfold: open ? quart(t / 0.62) : 1                       // 0 a small pill .. 1 all of it
    readonly property real spring: open ? back(t / 0.6) : 0.96 + 0.04 * t     // the size, a little bounce
    readonly property real fade: open ? Math.min(1, t * 6) : t * t
    function stg(i) { return open ? quart((t - 0.16 - i * 0.045) / 0.58) : 1 }

    NPal { id: pal; theme: "shell"; alpha: Look.panel; cardAlpha: Look.tiles }

    function show(which, x, y) {
        if (editing || !which) return
        if (shown && open && output === which) return
        if (output !== which) { close(); tAnim.stop(); t = 0 }
        output = which; px = x; py = y
        hot = -1; caught = true
        Qt.callLater(function() { if (dm.caught) { dm.shown = true; goT.restart() } })
        Sfx.play("click")
    }
    function close() { caught = false; goT.stop(); if (open) { open = false; Look.hush(220); animTo(0, Look.ms(170)) } else shown = false }
    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (dm.shown && !Quickshell.screens.includes(dm.output)) dm.close()
        }
    }
    // Hyprland: the menu's blur and "no layer animation" rules (desktop-set writes them; once, if they are missing)
    Component.onCompleted: if (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE"))
        Quickshell.execDetached(["bash", "-c", "grep -q rice-deskmenu \"$HOME/.config/hypr/rice-dock.lua\" 2>/dev/null || \"$HOME/.local/bin/desktop-set\" dock-blur"])
    function vanish() { caught = false; goT.stop(); tAnim.stop(); open = false; t = 0; shown = false }
    function activate(index) {
        const row = rows[index]
        if (row[0] === "edit") { vanish(); editRequested(output); return }      // (gone at once: the editor begins with a picture of the screen)
        else if (row[2]) Quickshell.execDetached(["bash", "-c", row[2]])
        close()
    }

    // ---------- what it shows: [icon, name, what it does], "" = a gap ----------
    property int hot: -1                      // the row under the pointer
    // V10: the rows you took out (Settings > Apps and startup > Right-click menu; desk-menu.json)
    property var off: []
    FileView { path: Quickshell.env("HOME") + "/.config/rice/desk-menu.json"; watchChanges: true; printErrors: false; onFileChanged: reload()
        onLoaded: { try { const l = JSON.parse(text()); if (Array.isArray(l)) dm.off = l } catch (e) { } } }
    readonly property var rows: {
        const l = every.filter(function(r) { return r[0] === "" || off.indexOf(r[0]) < 0 }), o = []
        for (const r of l) if (r[0] !== "" || (o.length && o[o.length - 1][0] !== "")) o.push(r)
        while (o.length && o[o.length - 1][0] === "") o.pop()
        return o.length ? o : [["settings", "Settings", "\"$HOME/.local/bin/rice-settings\" 0"]]
    }
    readonly property var every: [
        ["edit", "Edit the desktop"],
        ["wallpaper", "Change the wallpaper", "\"$HOME/.local/bin/rice-dashboard\" wallpaper"],
        ["shuffle", "Next wallpaper", "\"$HOME/.local/bin/rice-walls\" next"],
        [""],
        ["ink_pen", "Draw on the screen", "sleep 0.3; \"$HOME/.local/bin/rice-tools\" board"],
        [""],
        ["folder", "Files", "\"$HOME/.local/bin/rice-app\" files"],
        ["terminal", "Terminal", "\"$HOME/.local/bin/rice-term\""],
        ["settings", "Settings", "\"$HOME/.local/bin/rice-settings\" 0"],
        [""],
        ["lock", "Lock", "\"$HOME/.local/bin/rice-services\" session lock"]
    ]
    readonly property int rowH: 42
    readonly property int gapH: 13
    function rowY(i) { let y = 0; for (let k = 0; k < i; k++) y += rows[k][0] === "" ? gapH : rowH; return y }
    Trigger {
        name: "deskmenu-open"
        onFired: function(l) {
            if (dm.shown) { dm.close(); return }
            const s = Mon.screen
            if (s) dm.show(s, s.width / 2 - 120, s.height / 2 - 180)
        }
    }

    // ---------- the right-click catcher: the whole desktop, under every window, over the wallpaper ----------
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: desktop
            required property var modelData
            screen: modelData
            readonly property bool clearOutput: modelData === Mon.widgetScreen ? Desk.shown : !Wm.taken(modelData.name)
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            // Bottom: under the windows and under the desktop widgets (made after it), over the wallpaper
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "rice-desktop-click"
            // V8.20: with a hole for every widget. Which window of one layer is on top is up to the compositor: where this one
            // came out over the widgets, their buttons did nothing
            Item { id: deskAll; anchors.fill: parent }
            readonly property var outputRects: Desk.outputRects[modelData.name] || Desk.noRects
            // Christmas: it snows on the empty desktop, under the widgets, and stops while windows cover it (Fest.qml)
            Loader {
                anchors.fill: parent
                active: Fest.snow !== "" && !Fest.calm
                    && !Look.flat && !Look.locked && Walls.sky !== "snow"
                sourceComponent: Snowfall {
                    exposed: {
                        if (Wm.told && Wm.taken(desktop.modelData.name)) return []
                        return Desk.visibleParts(0, 0, width, height, 1, desktop.outputRects)
                    }
                }
            }
            // V9.5.0: rain, snow, shooting stars ... over the wallpaper (Settings > Wallpaper). Off: nothing of it is loaded
            Loader {
                anchors.fill: parent
                active: Walls.sky !== ""
                sourceComponent: Sky { kind: Walls.sky || "stars"; amount: Walls.much; glow: Look.accent; light: Look.eco; dpr: Math.max(1, desktop.modelData.devicePixelRatio || 1)
                    opacity: desktop.clearOutput ? 1 : 0; visible: opacity > 0.01; running: desktop.clearOutput; Behavior on opacity { NumberAnimation { duration: 500 } } }
            }
            // niri's overview: this layer is part of every workspace, so each one is a pane of light glass on the blurred wallpaper
            Rectangle {
                anchors.fill: parent; anchors.margins: 1
                visible: opacity > 0.01; opacity: Wm.niri && Wm.overview ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                radius: Look.sq ? 0 : Look.rk * 30; color: Qt.rgba(1, 1, 1, 0.13); border.width: 3; border.color: Qt.rgba(1, 1, 1, 0.24)
            }
            // how bright the wallpaper is in each part of the screen, so every widget can pick dark or light text. V9.2.1: it had a
            // window of 2 x 2 pixels for itself, and every window costs a drawing thread and a graphics context of its own
            Loader { active: desktop.modelData === Mon.widgetScreen && Look.adapt
                sourceComponent: LumGrid { path: dm.wallpaper; sw: desktop.modelData.width; sh: desktop.modelData.height } }
            mask: Region { item: deskAll; regions: holes.list }
            Instantiator {
                id: holes
                property var list: []
                model: dm.holes.filter(w => w.screen === desktop.modelData)
                delegate: Region {
                    required property var modelData
                    readonly property bool widgetVisible: modelData.visible && modelData.fk > 0.05 && !modelData.editing
                    intersection: Intersection.Subtract
                    x: Math.round(modelData.px); y: Math.round(modelData.py)
                    width: widgetVisible ? Math.ceil(modelData.dispW) : 0
                    height: widgetVisible ? Math.ceil(modelData.dispH) : 0
                }
                onObjectAdded: function(i, o) { list = list.concat([o]) }
                onObjectRemoved: function(i, o) { list = list.filter(function(x) { return x !== o }) }
            }
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            MouseArea {
                id: deskM
                anchors.fill: parent
                acceptedButtons: Qt.RightButton | Qt.LeftButton
                property real x0: 0
                property real y0: 0
                onPressed: function(m) {
                    if (m.button === Qt.RightButton) { band.on = false; dm.show(desktop.modelData, m.x, m.y); return }
                    if (dm.shown) dm.close()
                    x0 = m.x; y0 = m.y
                }
                // (a few pixels first: a click that trembles draws nothing)
                onPositionChanged: function(m) {
                    if (!(pressedButtons & Qt.LeftButton)) return
                    const X = Math.max(0, Math.min(width, m.x)), Y = Math.max(0, Math.min(height, m.y))
                    if (!band.on && Math.abs(X - x0) + Math.abs(Y - y0) < 6) return
                    band.x = Math.min(x0, X); band.y = Math.min(y0, Y); band.width = Math.abs(X - x0); band.height = Math.abs(Y - y0); band.on = true
                }
                onReleased: band.on = false
                onCanceled: band.on = false
            }
            // V10: hold the left button on the desktop and pull: a clear blue frame follows the mouse, and fades when you let go
            Rectangle {
                id: band
                property bool on: false
                visible: opacity > 0.01; opacity: on ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: band.on ? 60 : 200; easing.type: Easing.OutCubic } }
                radius: Look.sq ? 0 : Look.rk * Math.min(7, width / 2, height / 2)
                color: Qt.rgba(0.2, 0.56, 0.95, 0.27); border.width: 1; border.color: Qt.rgba(0.42, 0.74, 1, 0.95)
            }
        }
    }

    // ---------- the menu ----------
    property bool caught: false
    Catch { output: dm.output; on: dm.caught; onHit: dm.close() }
    PanelWindow {
        id: win
        screen: dm.output
        visible: dm.shown
        color: "transparent"
        // V9.1.2: as big as the menu and its shadow, at its place on the screen
        readonly property int pad: 34
        readonly property real sw: screen ? screen.width : 1920
        readonly property real sh: screen ? screen.height : 1080
        // the menu opens where you clicked, and always stays on the screen; near the bottom it opens upwards
        readonly property real atX: Math.round(Math.max(10, Math.min(sw - card.w - 10, dm.px + 4)))
        readonly property real atY: Math.round(Math.max(10, Math.min(sh - card.fullH - 10, dm.py + 4)))
        anchors { top: true; left: true }
        margins { left: atX - pad; top: atY - pad }
        implicitWidth: card.w + pad * 2; implicitHeight: card.fullH + pad * 2
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "rice-deskmenu"
        WlrLayershell.keyboardFocus: dm.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        // niri: frosted glass behind the card (gaming mode and Light mode: none, Look.flat)
        NiriBlur { win: win; items: [card] }

        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: dm.close() }
        // the arrows and Enter work too
        Item { focus: dm.shown; Keys.onEscapePressed: dm.close()
            function step(d) { let i = dm.hot; do { i = (i + d + dm.rows.length) % dm.rows.length } while (dm.rows[i][0] === ""); dm.hot = i }
            Keys.onDownPressed: step(1)
            Keys.onUpPressed: { if (dm.hot < 0) dm.hot = 0; step(-1) }
            Keys.onReturnPressed: if (dm.hot >= 0) dm.activate(dm.hot) }

        Shadow { x: card.x; y: card.y; width: card.width; height: card.height; radius: Look.sq ? 0 : (card.radius); opacity: card.opacity
            on: Look.shadows && Look.shadowPanels; size: Look.shadowSize; strength: Look.shadowStrength }
        Rectangle {
            id: card
            Frame { }      // V4.98 Minimal mode
            readonly property real w: 244
            readonly property real fullH: dm.rowY(dm.rows.length) + 16
            readonly property bool up: win.atY < dm.py - 20
            width: w
            // it unfolds from the edge next to the pointer
            height: 46 + (fullH - 46) * dm.unfold
            x: win.pad
            y: up ? win.pad + fullH - height : win.pad
            clip: true
            radius: Look.sq ? 0 : Look.rk * (26)
            color: pal.surface
            border.width: 1
            border.color: pal.line
            Fog { under: parent }
            Skin { r: parent.radius }
            opacity: dm.fade
            transform: Scale {
                origin.x: Math.max(0, Math.min(card.width, dm.px - win.atX)); origin.y: card.up ? card.height : 0
                xScale: 0.88 + 0.12 * dm.spring; yScale: 0.92 + 0.08 * dm.spring
            }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }     // clicks inside do not close it

            Item {
                x: 8; y: card.up ? card.height - card.fullH + 8 : 8; width: parent.width - 16; height: card.fullH - 16
                // the highlight: it is there once, and goes where you point
                Rectangle {
                    id: hl
                    property int at: 0
                    width: parent.width; height: dm.rowH; radius: Look.sq ? 0 : Look.rk * (hm.pressed ? 12 : 20); color: pal.primary
                    y: dm.rowY(at)
                    opacity: dm.hot >= 0 && dm.open ? 1 : 0
                    Behavior on y { enabled: hl.opacity > 0.2; NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                    Behavior on radius { NumberAnimation { duration: 160 } }
                    Connections { target: dm; function onHotChanged() { if (dm.hot >= 0) hl.at = dm.hot } }
                }
                Repeater {
                    model: dm.rows
                    delegate: Item {
                        id: rw
                        required property var modelData
                        required property int index
                        readonly property bool gap: modelData[0] === ""
                        readonly property bool on: dm.hot === index
                        y: dm.rowY(index); width: parent.width; height: gap ? dm.gapH : dm.rowH
                        opacity: dm.stg(index * 0.7); transform: Translate { y: (1 - dm.stg(rw.index * 0.7)) * (card.up ? 14 : -14) }
                        Rectangle { visible: rw.gap; anchors.verticalCenter: parent.verticalCenter; x: 14; width: parent.width - 28; height: 1; color: pal.line }
                        MIcon { visible: !rw.gap; x: 15 + (rw.on ? 3 : 0); anchors.verticalCenter: parent.verticalCenter; size: 19; name: rw.modelData[0]; glyph: ""; color: rw.on ? pal.inkPrimary : pal.primary
                            Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 140 } } }
                        Text { visible: !rw.gap; x: 48 + (rw.on ? 3 : 0); width: parent.width - x - 10; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: rw.gap ? "" : Tr.t(rw.modelData[1]); color: rw.on ? pal.inkPrimary : pal.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.Medium
                            Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 140 } } }
                    }
                }
                MouseArea {
                    id: hm
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    function at(y) { for (let i = 0; i < dm.rows.length; i++) { const a = dm.rowY(i), h = dm.rows[i][0] === "" ? dm.gapH : dm.rowH; if (y >= a && y < a + h) return dm.rows[i][0] === "" ? dm.hot : i } return -1 }
                    onPositionChanged: function(m) { dm.hot = at(m.y) }
                    onExited: dm.hot = -1
                    onClicked: function(m) { const i = at(m.y); if (i >= 0 && dm.rows[i][0] !== "") { Sfx.play("click"); dm.activate(i) } }
                }
            }
        }
    }
}
