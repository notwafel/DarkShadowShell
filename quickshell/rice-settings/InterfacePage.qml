import Quickshell
import QtQuick

Item {
    id: page
    property var ctl

    function dv(k, d) {
        const c = page.ctl.dst.dock
        return c && c[k] !== undefined ? c[k] : d
    }
    // ---------- pinned apps (the dock shows them first, in this order) ----------
    readonly property var pins: {
        const l = page.ctl && page.ctl.dst.dock && page.ctl.dst.dock.apps ? page.ctl.dst.dock.apps : []
        return l.filter(function(id) { return DesktopEntries.heuristicLookup(id) !== null })
    }
    // pins whose app is gone: they take no row from the dock, they only wait here
    readonly property var gone: {
        const l = page.ctl && page.ctl.dst.dock && page.ctl.dst.dock.apps ? page.ctl.dst.dock.apps : []
        return l.filter(function(id) { return DesktopEntries.heuristicLookup(id) === null })
    }
    property string q: ""
    function idOf(e) { return (e.id || "").replace(/\.desktop$/, "") }
    function entry(id) { return DesktopEntries.heuristicLookup(id) }
    // dropGone: "Remove them" writes the list as it is; everything else keeps the pins of apps that are not
    // installed in the file (an app you reinstall keeps its place, the dock skips it)
    function setPins(l, dropGone) {
        const all = dropGone ? l : l.concat(gone)
        const d = JSON.parse(JSON.stringify(page.ctl.dst)); d.dock = d.dock || {}; d.dock.apps = all; page.ctl.dst = d
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" dock-apps \"$1\"", "_", JSON.stringify(all)])
        page.ctl.status = I18n.t("Dock: ") + l.length + I18n.t(" pinned apps")
    }
    function pin(id) { if (pins.indexOf(id) < 0 && gone.indexOf(id) < 0) setPins(pins.concat([id])) }
    function unpin(id) { setPins(pins.filter(function(x) { return x !== id })) }
    function move(i, d) { const l = pins.slice(); const j = i + d; if (j < 0 || j >= l.length) return; const t = l[i]; l[i] = l[j]; l[j] = t; setPins(l) }
    readonly property var found: {
        const s = q.trim().toLowerCase()
        const l = DesktopEntries.applications.values.filter(function(e) { return !e.noDisplay && (s === "" || (e.name || "").toLowerCase().indexOf(s) >= 0) })
        // plain rows, not the DesktopEntry objects (Quickshell deletes those when the desktop files reload: issue #21)
        return l.slice().sort(function(a, b) { return (a.name || "").localeCompare(b.name || "") }).slice(0, 48)
                .map(function(e) { return { id: e.id || "", name: e.name || "", icon: e.icon || "" } })
    }

    function lv(k) {
        const c = page.ctl.dst.lock
        return !!(c && c[k] === true)
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.margins: 24
        anchors.topMargin: 6
        contentWidth: width
        contentHeight: col.implicitHeight + 24
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Behavior on contentY {
            enabled: !flick.dragging && !flick.flicking && !flickWheel.active
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }
        WheelScroll { id: flickWheel; flick: flick }

        Column {
            id: col
            width: flick.width
            spacing: 10

            SectionTitle { text: I18n.t("Dock") }

            // live preview of the dock: its edge, style, background and icon size, not a fixed picture
            Rectangle {
                width: parent.width
                height: 190
                radius: M3.sq ? 0 : (M3.rL)
                clip: true
                gradient: Gradient {
                    GradientStop { position: 0; color: M3.stageTop }
                    GradientStop { position: 1; color: M3.stageBottom }
                }
                Rectangle { x: 34; y: 26; width: parent.width * 0.4; height: 82; radius: M3.sq ? 0 : 10; color: Qt.rgba(1, 1, 1, 0.07) }
                Rectangle { x: parent.width - 34 - parent.width * 0.34; y: 18; width: parent.width * 0.34; height: 96; radius: M3.sq ? 0 : 10; color: Qt.rgba(1, 1, 1, 0.05) }

                Item {
                    id: mockDock
                    // 1:1 with the real dock (Dock.qml): tile = icon, cell = tile + 12, thick = tile + 26, the gap from
                    // the dock, radius capped at 26, 10 px from the edge, and pills / full / background as set. Scaled
                    // by 0.82 so the stage holds a real-looking dock.
                    readonly property real scale: 0.82
                    readonly property bool enabled: page.dv("enabled", false) === true
                    readonly property string pos: { const p = page.dv("position", "bottom"); return p === "left" || p === "right" ? p : "bottom" }
                    readonly property bool vert: pos === "left" || pos === "right"
                    readonly property string style: page.dv("style", "floating")
                    readonly property bool pills: style === "pills"
                    readonly property bool full: style === "full"
                    readonly property real tile: Math.max(24, Math.min(64, Number(page.dv("iconSize", 34)))) * scale
                    readonly property real gap: Math.max(0, Math.min(24, Number(page.dv("gap", 6)))) * scale
                    readonly property real cell: tile + 12 * scale
                    readonly property real thick: tile + 26 * scale
                    readonly property real margin: full ? 0 : 10 * scale
                    readonly property int n: Math.max(3, Math.min(6, page.pins.length > 0 ? page.pins.length : 6))
                    readonly property real len: n * cell + (n - 1) * gap + 20 * scale
                    readonly property bool bare: page.dv("background", true) === false || pills
                    visible: enabled
                    width: vert ? thick : (full ? parent.width : len)
                    height: vert ? (full ? parent.height : len) : thick
                    x: pos === "right" ? parent.width - width - margin : (pos === "left" ? margin : (parent.width - width) / 2)
                    y: pos === "bottom" ? parent.height - height - margin : (pos === "top" ? margin : (parent.height - height) / 2)
                    Rectangle {
                        anchors.fill: parent
                        radius: M3.sq ? 0 : (full ? 0 : Math.min(thick / 2, 26 * scale))
                        color: mockDock.bare ? "transparent" : Qt.rgba(0.1, 0.1, 0.11, Number(page.dv("opacity", 0.78)))
                        border.width: mockDock.bare || mockDock.full ? 0 : 1
                        border.color: Qt.rgba(1, 1, 1, 0.07)
                    }
                    Grid {
                        anchors.centerIn: parent
                        columns: mockDock.vert ? 1 : mockDock.n
                        spacing: mockDock.gap
                        Repeater {
                            model: mockDock.n
                            // an app slot: cell along the dock, the tile centred in it (like the real item)
                            delegate: Item {
                                width: mockDock.vert ? mockDock.thick - 12 * mockDock.scale : mockDock.cell
                                height: mockDock.vert ? mockDock.cell : mockDock.thick - 12 * mockDock.scale
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: mockDock.tile; height: width
                                    radius: M3.sq ? 0 : (mockDock.pills ? 9 : 7)
                                    color: mockDock.pills ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: mockDock.tile - (mockDock.pills ? 8 : 0); height: width
                                        radius: M3.sq ? 0 : (mockDock.pills ? 6 : 7)
                                        color: ["#e06c75", "#61afef", "#e5c07b", "#98c379", "#c678dd", "#56b6c2"][index % 6]
                                        opacity: 0.92
                                    }
                                }
                            }
                        }
                    }
                }
                T {
                    anchors.centerIn: parent
                    visible: page.dv("enabled", false) !== true
                    text: I18n.t("Dock is off")
                    color: M3.inkDim
                    font.pixelSize: 13
                }
                T {
                    anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 10
                    visible: page.dv("enabled", false) === true
                    text: (function() {
                        const pn = page.dv("position", "bottom"), st = page.dv("style", "floating")
                        return pn.charAt(0).toUpperCase() + pn.slice(1) + "  ·  " + st.charAt(0).toUpperCase() + st.slice(1)
                    })()
                    color: M3.inkDim
                    font.pixelSize: 10
                }
            }

            ToggleRow {
                label: I18n.t("Enable")
                desc: I18n.t("A minimal dock with your apps on a screen edge (bottom, left or right)")
                dflt: false; checked: page.dv("enabled", false) === true
                onToggled: function(v) { page.ctl.dset("dock", "enabled", v ? "on" : "off") }
            }
            SegRow {
                label: I18n.t("Position")
                desc: I18n.t("Which screen edge the dock sits on")
                options: [{ label: I18n.t("Bottom"), value: "bottom" }, { label: I18n.t("Left"), value: "left" }, { label: I18n.t("Right"), value: "right" }]
                current: page.dv("position", "bottom") === "top" ? "bottom" : page.dv("position", "bottom")
                onChosen: function(x) { page.ctl.dset("dock", "position", x) }
            }
            SegRow {
                label: I18n.t("Style")
                desc: I18n.t("Sizes, spacing and icons: Edit mode, Dock and Icons tabs (right click on the dock)")
                options: [{ label: I18n.t("Floating"), value: "floating" }, { label: I18n.t("Pills"), value: "pills" }, { label: I18n.t("Full"), value: "full" }]
                dflt: "floating"; current: page.dv("style", "floating")
                onChosen: function(x) { page.ctl.dset("dock", "style", x) }
            }
            ToggleRow {
                label: I18n.t("Background")
                desc: I18n.t("Draw a panel behind the icons")
                dflt: true; checked: page.dv("background", true) === true
                onToggled: function(v) { page.ctl.dset("dock", "background", v ? "on" : "off") }
            }
            SliderRow {
                label: I18n.t("Opacity")
                desc: I18n.t("Lower is more see-through")
                from: 0.2; to: 1.0; step: 0.02; decimals: 2
                value: Number(page.dv("opacity", 0.78))
                onCommitted: function(x) { page.ctl.dset("dock", "opacity", x.toFixed(2)) }
            }
            ToggleRow {
                label: I18n.t("Blur")
                desc: I18n.t("Blur the desktop behind the dock")
                dflt: true; checked: page.dv("blur", true) === true
                onToggled: function(v) { page.ctl.dset("dock", "blur", v ? "on" : "off") }
            }
            ToggleRow {
                label: I18n.t("Hover to reveal")
                desc: I18n.t("Hide the dock and slide it in when the pointer touches its screen edge")
                dflt: true; checked: page.dv("hover", true) === true
                onToggled: function(v) { page.ctl.dset("dock", "hover", v ? "on" : "off") }
            }
            SliderRow {
                label: I18n.t("Show and hide speed")
                desc: I18n.t("How fast the dock slides in and out; it goes as soon as the pointer leaves it")
                from: 0; to: 100; step: 5
                value: Number(page.dv("speed", 65))
                dflt: 65
                onCommitted: function(x) { page.ctl.dset("dock", "speed", Math.round(x)) }
            }
            SliderRow {
                label: I18n.t("Wait before it hides")
                desc: I18n.t("A moment before the slide starts, so it does not flash when the pointer skims the edge; 0 is at once")
                from: 0; to: 1000; step: 20
                value: Number(page.dv("hideWait", 60))
                dflt: 60
                unit: " ms"
                onCommitted: function(x) { page.ctl.dset("dock", "hideWait", Math.round(x)) }
            }
            ToggleRow {
                label: I18n.t("Hide when an app covers it")
                desc: I18n.t("The dock stays out on the empty desktop and steps away once a window reaches its edge")
                dflt: true; checked: page.dv("hideOver", true) === true
                onToggled: function(v) { page.ctl.dset("dock", "hideOver", v ? "on" : "off") }
            }
            ToggleRow {
                // only a dock that stays out can keep room: one that hides on hover is over the windows when it shows,
                // and one that hides when an app covers it would never let a window reach its edge (V7.53)
                visible: (page.dv("hover", true) !== true && page.dv("hideOver", true) !== true) || page.dv("pinnedStartup", false) === true
                label: I18n.t("Keep room for it")
                desc: I18n.t("While the dock stays out, windows end next to it instead of under it (like the bar)")
                dflt: true; checked: page.dv("reserve", true) === true
                onToggled: function(v) { page.ctl.dset("dock", "reserve", v ? "on" : "off") }
            }
            ToggleRow {
                label: I18n.t("Pinned on startup")
                desc: I18n.t("Start with the dock held open")
                dflt: false; checked: page.dv("pinnedStartup", false) === true
                onToggled: function(v) { page.ctl.dset("dock", "pinnedStartup", v ? "on" : "off") }
            }

            SectionTitle { text: I18n.t("Buttons") }

            ToggleRow {
                label: I18n.t("Media player")
                desc: I18n.t("The song cover and a play / pause button in the dock")
                dflt: false; checked: page.dv("media", false) === true
                onToggled: function(v) { page.ctl.dset("dock", "media", v ? "on" : "off") }
            }
            ToggleRow {
                label: I18n.t("Now playing text")
                desc: I18n.t("Write the song title and artist in the dock while something plays")
                dflt: false; checked: page.dv("nowText", false) === true
                onToggled: function(v) { page.ctl.dset("dock", "nowText", v ? "on" : "off") }
            }
            ToggleRow {
                label: I18n.t("Show pin button")
                desc: I18n.t("Button that holds the dock open")
                dflt: false; checked: page.dv("pinButton", false) === true
                onToggled: function(v) { page.ctl.dset("dock", "pinButton", v ? "on" : "off") }
            }
            ToggleRow {
                label: I18n.t("Show apps button")
                desc: I18n.t("Button that opens the app launcher")
                dflt: true; checked: page.dv("appsButton", true) === true
                onToggled: function(v) { page.ctl.dset("dock", "appsButton", v ? "on" : "off") }
            }
            ToggleRow {
                label: I18n.t("App menu")
                desc: I18n.t("The apps button opens the dock's own app menu (with pins); off: it opens the launcher")
                dflt: true; checked: page.dv("appMenu", true) === true
                onToggled: function(v) { page.ctl.dset("dock", "appMenu", v ? "on" : "off") }
            }

            // ---------- pinned apps ----------
            SectionTitle { text: I18n.t("Pinned apps"); sub: page.pins.length + I18n.t(" on the dock, in this order. Pin more below, or right-click an app in the dock's app menu.") }
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: page.pins
                    delegate: Rectangle {
                        id: chip
                        readonly property var e: { const x = page.entry(modelData); return x ? { icon: x.icon || "", name: x.name || "" } : null }
                        readonly property int pi: index
                        readonly property string pid: modelData
                        height: 52; width: pr.implicitWidth + 24; radius: M3.sq ? 0 : (26)
                        color: M3.secondaryContainer
                        Row {
                            id: pr
                            anchors.centerIn: parent
                            spacing: 6
                            Item { width: 34; height: 34; anchors.verticalCenter: parent.verticalCenter
                                Blob { anchors.fill: parent; kind: Prefs.accentShape; color: M3.alpha(M3.primary, 0.25) }
                                Image { anchors.centerIn: parent; width: 24; height: 24; sourceSize.width: 48; sourceSize.height: 48; source: Icons.get(chip.e ? (chip.e.icon || "application-x-executable") : chip.pid, "application-x-executable") } }
                            T { text: chip.e ? chip.e.name : chip.pid; font.pixelSize: 13; color: M3.inkSecondaryC; anchors.verticalCenter: parent.verticalCenter }
                            Repeater {
                                model: [{ s: "chevron_left", g: "‹", d: -1 }, { s: "chevron_right", g: "›", d: 1 }, { s: "close", g: "×", d: 0 }]
                                delegate: Rectangle {
                                    width: 26; height: 26; radius: M3.sq ? 0 : (13); anchors.verticalCenter: parent.verticalCenter
                                    color: bm.containsMouse ? M3.alpha(M3.ink, 0.12) : "transparent"
                                    Icon { anchors.centerIn: parent; name: modelData.s; glyph: modelData.g; size: 15; color: M3.inkSecondaryC }
                                    MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: modelData.d === 0 ? page.unpin(chip.pid) : page.move(chip.pi, modelData.d) }
                                }
                            }
                        }
                    }
                }
            }
            Field {
                width: parent.width
                placeholder: I18n.t("Search apps to pin ...")
                onTextChanged: page.q = text
            }
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: page.found
                    delegate: Rectangle {
                        readonly property string aid: page.idOf(modelData)
                        readonly property bool on: page.pins.indexOf(aid) >= 0
                        width: ar.implicitWidth + 24; height: 44; radius: M3.sq ? 0 : (on ? 22 : 12)
                        color: on ? M3.primary : (am.containsMouse ? M3.surfaceHigh : M3.surfaceC)
                        Behavior on radius { NumberAnimation { duration: M3.d(240); easing.type: M3.springy; easing.overshoot: 1.6 * Prefs.bounce } }
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Row {
                            id: ar; anchors.centerIn: parent; spacing: 8
                            Image { width: 22; height: 22; sourceSize.width: 44; sourceSize.height: 44; anchors.verticalCenter: parent.verticalCenter; source: Icons.get(modelData.icon || "application-x-executable", "application-x-executable") }
                            T { text: modelData.name; font.pixelSize: 13; color: parent.parent.on ? M3.inkPrimary : M3.ink; anchors.verticalCenter: parent.verticalCenter }
                            Icon { name: "keep"; glyph: ""; size: 15; filled: parent.parent.on; visible: parent.parent.on || am.containsMouse; color: parent.parent.on ? M3.inkPrimary : M3.inkDim; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: parent.on ? page.unpin(parent.aid) : page.pin(parent.aid) }
                    }
                }
            }

            // V4.89: the dock's own tab and its icons live in Edit mode now (these two switches still work: they
            // hand the icons back to them)
            SettingRow {
                label: I18n.t("Dock and icons in Edit mode")
                desc: I18n.t("Its look, sizes and pinned apps, and icon styles, shapes and packs, with the dock in sight")
                reserved: 230
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Btn { text: I18n.t("Dock"); variant: "tonal"; onClicked: Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" edit on dock"]) }
                    Btn { text: I18n.t("Icons"); variant: "tonal"; onClicked: Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" edit on icons"]) }
                }
            }
            // pins whose app is gone: they stay in the file, but the dock cannot show or start them
            SettingRow {
                visible: page.gone.length > 0
                label: page.gone.length + I18n.t(" pinned apps are not installed")
                desc: I18n.t("They take no row on the dock. Install the app and it shows up, or take the pin away")
                reserved: 190
                Btn { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    text: I18n.t("Remove them"); sym: "delete"; icon: ""; variant: "tonal"
                    onClicked: page.setPins(page.pins, true) }
            }
            ToggleRow {
                label: I18n.t("Tint app icons")
                desc: I18n.t("Paint icons in a single neutral tone")
                dflt: false; checked: page.dv("tint", false) === true
                onToggled: function(v) { page.ctl.dset("dock", "tint", v ? "on" : "off"); page.ctl.dset("icons", "look", "auto") }
            }
            ToggleRow {
                visible: page.dv("tint", false) !== true
                label: I18n.t("Match the wallpaper")
                desc: I18n.t("App icons take a shade of your wallpaper's color")
                dflt: true; checked: page.dv("shade", true) !== false
                onToggled: function(v) { page.ctl.dset("dock", "shade", v ? "on" : "off"); page.ctl.dset("icons", "look", "auto") }
            }

            T {
                width: parent.width
                topPadding: 14
                text: I18n.t("Lock screen options moved to Idle & Lockscreen.")
                color: M3.inkDim
                font.pixelSize: 12
            }
        }
    }
}
