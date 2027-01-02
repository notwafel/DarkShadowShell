import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick

// Settings > Motion: how windows, workspaces and the shell's own cards move, and how Settings itself moves.
// V9.1.4: six new styles. Each one is shown as a small desktop that plays it with its real numbers (MotionScene.qml).
Item {
    id: page
    property var ctl: Prefs.win
    // V9.2.7: this file is several pages (Settings > Motion and what is under it): the window says which part it wants, and only
    // that one is made
    property string part: "style"
    component Part: Loader { property string of: ""; active: page.part === of; visible: active; width: parent ? parent.width : 0 }
    readonly property var ha: ctl ? ctl.ha : ({})
    readonly property bool niri: Wmk.told
    readonly property bool moves: ha.enabled !== false
    readonly property string style: styles.some(function(x) { return x.k === ha.style }) ? ha.style : "material"
    // pose: the moment of a window's way in that the still picture shows
    readonly property var styles: [
        { k: "material", n: "Material", d: "Material 3 Expressive: everything grows on a soft spring", sym: "interests", pose: 70 },
        { k: "stream", n: "Stream", d: "Windows rise and settle like water", sym: "water", pose: 34 },
        { k: "drop", n: "Drop", d: "Windows fall in from above and give a little", sym: "water_drop", pose: 96 },
        { k: "bloom", n: "Bloom", d: "Windows open out of a thin line", sym: "local_florist", pose: 52 },
        { k: "comet", n: "Comet", d: "In from the nearest edge in a blink: the quickest", sym: "rocket_launch", pose: 26 },
        { k: "jelly", n: "Jelly", d: "Soft: windows swell up and swing once", sym: "bubble_chart", pose: 58 },
        { k: "feather", n: "Feather", d: "Hardly anything moves: the lightest, good for the battery", sym: "air", pose: 60 }
    ]
    property bool byeOn: true
    Process { running: true; command: [Quickshell.env("HOME") + "/.local/bin/rice-moments", "state"]
        stdout: StdioCollector { onStreamFinished: { try { page.byeOn = JSON.parse(text).bye !== false } catch (e) { } } } }
    property string wall: ""
    Process { running: true; command: ["bash", "-c", "\"$HOME/.local/bin/rice-walls\" state 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text), w = j.still || j.current || ""; page.wall = /\.(png|jpe?g|webp)$/i.test(w) ? "file://" + w : "" } catch (e) { } } } }
    // Material 3 motion tokens (expressive springs, the standard ones when Settings > Feel is Standard)
    readonly property var springs: M3.bouncy ? [
        { n: "Spatial fast", z: 0.6, k: 800 }, { n: "Spatial default", z: 0.8, k: 380 }, { n: "Spatial slow", z: 0.8, k: 200 },
        { n: "Effects fast", z: 1, k: 3800 }, { n: "Effects default", z: 1, k: 1600 }, { n: "Effects slow", z: 1, k: 800 }
    ] : [
        { n: "Spatial fast", z: 0.9, k: 1400 }, { n: "Spatial default", z: 0.9, k: 700 }, { n: "Spatial slow", z: 0.9, k: 300 },
        { n: "Effects fast", z: 1, k: 3800 }, { n: "Effects default", z: 1, k: 1600 }, { n: "Effects slow", z: 1, k: 800 }
    ]
    readonly property var easings: [
        { n: "Emphasized", b: [0.2, 0, 0, 1], d: 500 },
        { n: "Emphasized decelerate", b: [0.05, 0.7, 0.1, 1], d: 400 },
        { n: "Emphasized accelerate", b: [0.3, 0, 0.8, 0.15], d: 200 },
        { n: "Standard", b: [0.2, 0, 0, 1], d: 300 },
        { n: "Standard decelerate", b: [0, 0, 0, 1], d: 250 },
        { n: "Standard accelerate", b: [0.3, 0, 1, 1], d: 200 }
    ]
    readonly property var durations: [
        ["short1", 50], ["short2", 100], ["short3", 150], ["short4", 200],
        ["medium1", 250], ["medium2", 300], ["medium3", 350], ["medium4", 400],
        ["long1", 450], ["long2", 500], ["long3", 550], ["long4", 600],
        ["xlong1", 700], ["xlong2", 800], ["xlong3", 900], ["xlong4", 1000]
    ]
    property int durSel: -1
    function cur() { for (let i = 0; i < styles.length; i++) if (styles[i].k === style) return styles[i]; return styles[0] }

    PageScroll {
        id: scroll
        anchors.fill: parent

        Part { of: "style"; sourceComponent: Component { FoldColumn { foldId: "motion-" + page.part
                // ---------- the stage: the style you have, playing ----------
                Rectangle {
                    id: stage
                    width: parent.width
                    readonly property bool wide: width > 620
                    readonly property var st: page.cur()
                    height: wide ? 292 : scene.height + words.implicitHeight + 66
                    radius: M3.sq ? 0 : M3.rk * M3.rXL
                    color: M3.card
                    Column {
                        id: words
                        x: 26; y: stage.wide ? (parent.height - height) / 2 : scene.height + 44
                        width: stage.wide ? parent.width - scene.width - 72 : parent.width - 52
                        spacing: 8
                        Row { spacing: 10
                            Icon { anchors.verticalCenter: parent.verticalCenter; name: stage.st.sym; glyph: ""; size: 26; color: M3.primary; filled: true }
                            T { kind: "title"; text: I18n.t(stage.st.n); font.pixelSize: 30; font.weight: Font.Medium; color: M3.ink } }
                        T { kind: "reading"; text: I18n.t(stage.st.d); width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.alpha(M3.ink, 0.9) }
                        T { kind: "reading"; visible: page.niri; text: Wmk.sway ? I18n.t("sway draws windows without any animation. The styles are for the shell's own panels here.") : Wmk.drift ? I18n.t("On DriftWM a style is how quick windows come and go; the canvas glides by itself.") : Wmk.mango ? I18n.t("On MangoWM a style is how quick and how springy things move, and whether windows slide, grow or fade in.") : I18n.t("On niri a style is how quick and how springy things move; the ways in are Hyprland's."); width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 12; color: M3.alpha(M3.ink, 0.75) }
                        Item { width: 1; height: 4 }
                        // what it is playing right now; a click goes there
                        Flow {
                            width: parent.width; spacing: 6
                            Repeater {
                                model: ["Open", "Close", "Workspace"]
                                delegate: Rectangle {
                                    required property var modelData
                                    required property int index
                                    readonly property bool on: scene.act === index
                                    width: at.implicitWidth + 26; height: 32; radius: M3.sq ? 0 : M3.rk * (on ? 16 : 10)
                                    color: on ? M3.primary : M3.alpha(M3.ink, am.containsMouse ? 0.18 : 0.1)
                                    Behavior on radius { NumberAnimation { duration: M3.d(220) } }
                                    Behavior on color { ColorAnimation { duration: 160 } }
                                    T { id: at; anchors.centerIn: parent; text: I18n.t(modelData); font.pixelSize: 12; font.weight: Font.DemiBold; color: parent.on ? M3.inkPrimary : M3.ink }
                                    MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (page.moves) scene.jump(index) }
                                }
                            }
                        }
                    }
                    Rectangle {
                        id: scene0
                        x: stage.wide ? parent.width - width - 20 : 20; y: 20
                        width: scene.width + 12; height: scene.height + 12
                        color: M3.surfaceLowest
                        radius: M3.sq ? 0 : M3.rk * 20
                        MotionScene {
                            id: scene
                            x: 6; y: 6
                            height: Math.round(width * 0.575); width: Math.min(420, stage.wide ? stage.width * 0.52 : stage.width - 52)
                            style: page.style; wall: page.wall; pct: page.ha.speed !== undefined ? page.ha.speed : 100
                            pose: 5000
                            playing: page.moves && page.visible && Prefs.plays && scroll.body.contentY < stage.height
                        }
                        // the edge of the screen lies over its corners
                        Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 6; border.color: M3.surfaceLowest }
                    }
                }

                // ---------- the styles ----------
                SectionTitle { text: I18n.t("Style"); sub: I18n.t("Point at one to see it play. Windows, workspaces and the shell's own cards (the launcher, the bar's cards, the control center) move like it.") }
                Grid {
                    id: grid
                    width: parent.width
                    columns: width > 640 ? 3 : 2
                    spacing: 10
                    opacity: page.moves ? 1 : 0.5
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    Repeater {
                        model: page.styles
                        delegate: Rectangle {
                            id: tile
                            required property var modelData
                            readonly property bool on: page.style === modelData.k
                            width: (grid.width - (grid.columns - 1) * 10) / grid.columns
                            height: tsc.height + 96
                            radius: M3.sq ? 0 : M3.rk * (tm.pressed ? M3.rM : M3.rL)
                            color: on ? M3.secondaryContainer : (tm.containsMouse ? M3.surfaceHigh : M3.surfaceC)
                            border.width: on ? 2 : 0; border.color: M3.primary
                            Behavior on color { ColorAnimation { duration: 160 } }
                            Behavior on radius { NumberAnimation { duration: 160 } }
                            MotionScene {
                                id: tsc
                                x: 12; y: 12; width: parent.width - 24; height: Math.round(width * 0.56)
                                style: tile.modelData.k; wall: page.wall; pose: tile.modelData.pose; pct: scene.pct
                                playing: tm.containsMouse && page.moves
                            }
                            Rectangle { x: 6; y: 6; width: tsc.width + 12; height: tsc.height + 12; radius: M3.sq ? 0 : M3.rk * 18; color: "transparent"; border.width: 6; border.color: tile.color }
                            Icon { x: 16; y: tsc.height + 22; name: tile.on ? "check_circle" : tile.modelData.sym; glyph: ""; size: 20; color: tile.on ? M3.primary : M3.inkDim; filled: tile.on }
                            T { x: 44; y: tsc.height + 24; text: I18n.t(tile.modelData.n); font.pixelSize: 15; font.weight: Font.DemiBold }
                            T { x: 16; y: tsc.height + 48; width: parent.width - 32; text: I18n.t(tile.modelData.d); wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; font.pixelSize: 12; color: M3.inkDim }
                            MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); page.ctl.setAnimStyle(tile.modelData.k) } }
                        }
                    }
                }
                ToggleRow {
                    label: I18n.t("Animations")
                    desc: I18n.t("Off: everything appears at once")
                    checked: page.moves
                    onToggled: function(v) { page.ctl.setAnim("enabled", v) }
                }
                SliderRow {
                    label: I18n.t("Speed")
                    desc: I18n.t("100% is the normal speed of the style; higher is faster")
                    from: 50; to: 200; step: 10; unit: " %"
                    value: page.ha.speed !== undefined ? page.ha.speed : 100
                    onCommitted: function(v) { page.ctl.setAnim("speed", Math.round(v)) }
                }
                // ---------- V9.6.1: the way out ----------
                SectionTitle { text: I18n.t("Goodbye"); sym: "logout" }
                ToggleRow {
                    label: I18n.t("A black hole when you shut down")
                    desc: I18n.t("It pulls the desktop in when you shut down, restart or log out. Two seconds, then it goes on")
                    checked: page.byeOn; dflt: true
                    onToggled: function(v) { page.byeOn = v; Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-moments", "set", "bye", v ? "on" : "off"]) }
                }
                Btn { text: I18n.t("See it now"); sym: "play_arrow"; icon: "\uf04b"; onClicked: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-moments", "try", "bye"]) }
        } } }
        Part { of: "feel"; sourceComponent: Component { FoldColumn { foldId: "motion-" + page.part
                // ---------- spring physics ----------
                T { kind: "reading"; width: parent.width; leftPadding: 6; rightPadding: 6; bottomPadding: 4; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim; text: I18n.t("Motion in Settings is made of springs: stiffness and damping instead of a duration and a curve. Spatial springs may bounce, effects never do.") }
                SegRow {
                    label: I18n.t("Feel")
                    desc: I18n.t("Expressive springs a little, Standard glides")
                    options: [{ label: I18n.t("Expressive"), value: "expressive" }, { label: I18n.t("Standard"), value: "standard" }]
                    current: Prefs.motion
                    onChosen: function(x) { Prefs.setMotion(x); page.ctl.status = I18n.t("Motion: ") + x }
                }
                SliderRow {
                    label: I18n.t("Speed")
                    desc: I18n.t("Scales every spring and duration in Settings")
                    from: 0.5; to: 2; step: 0.05; decimals: 2; unit: "x"
                    value: Prefs.motionSpeed
                    onCommitted: function(v) { Prefs.setMotionSpeed(v) }
                }
                SliderRow {
                    label: I18n.t("Bounce")
                    desc: I18n.t("0 takes the overshoot out of every spring; 2 makes it twice as playful")
                    from: 0; to: 2; step: 0.1; decimals: 1; unit: "×"
                    value: Prefs.bounce
                    onCommitted: function(v) { Prefs.setBounce(v) }
                }
                Row {
                    spacing: 8
                    Btn { text: I18n.t("Reset motion"); sym: "restart_alt"; icon: ""; variant: "text"
                        onClicked: { Prefs.setMotion("expressive"); Prefs.setMotionSpeed(1); Prefs.setBounce(1) } }
                }

                // ---------- try it ----------
                SectionTitle { text: I18n.t("Try it"); sub: I18n.t("Click a card to play it with the feel above.") }
                Grid {
                    id: tryGrid
                    width: parent.width
                    columns: width > 600 ? 3 : 1
                    columnSpacing: 10
                    rowSpacing: 10
                    Repeater {
                        model: [
                            { n: "Move", d: "Something travels to its place" },
                            { n: "Grow", d: "A card opens out" },
                            { n: "Shape", d: "Corners change on press" }
                        ]
                        delegate: Rectangle {
                            id: tc
                            property bool go: false
                            width: (tryGrid.width - (tryGrid.columns - 1) * 10) / tryGrid.columns
                            height: 120
                            radius: M3.sq ? 0 : M3.rk * (M3.rL)
                            color: tcm.containsMouse ? M3.cardHi : M3.card
                            T { x: 16; y: 14; text: I18n.t(modelData.n); font.pixelSize: 14; font.weight: Font.Medium }
                            T { x: 16; y: 34; text: I18n.t(modelData.d); font.pixelSize: 11; color: M3.inkDim }
                            Rectangle {
                                readonly property bool b: M3.bouncy
                                width: index === 1 ? (tc.go ? 70 : 30) : 30
                                height: index === 1 ? (tc.go ? 40 : 30) : 30
                                radius: M3.sq ? 0 : M3.rk * (index === 2 ? (tc.go ? 6 : 15) : 15)
                                x: index === 0 ? (tc.go ? tc.width - width - 18 : 18) : (tc.width - width) / 2
                                y: 66 + (index === 1 ? (40 - height) / 2 : 5)
                                color: M3.primary
                                Behavior on x { NumberAnimation { duration: M3.d(M3.bouncy ? 600 : 420); easing.type: M3.bouncy ? Easing.OutBack : Easing.InOutCubic; easing.overshoot: 1.6 * Prefs.bounce } }
                                Behavior on width { NumberAnimation { duration: M3.d(M3.bouncy ? 600 : 420); easing.type: M3.bouncy ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 1.6 * Prefs.bounce } }
                                Behavior on height { NumberAnimation { duration: M3.d(M3.bouncy ? 600 : 420); easing.type: M3.bouncy ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 1.6 * Prefs.bounce } }
                                Behavior on radius { NumberAnimation { duration: M3.d(360); easing.type: Easing.OutCubic } }
                            }
                            MouseArea { id: tcm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tc.go = !tc.go }
                        }
                    }
                }
        } } }
        Part { of: "springs"; sourceComponent: Component { FoldColumn { foldId: "motion-" + page.part
                // ---------- tokens: springs ----------
                T { kind: "reading"; width: parent.width; leftPadding: 6; rightPadding: 6; bottomPadding: 4; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim; text: I18n.t("The motion tokens behind the feel above: spatial ones move things, effect ones fade and recolor. Click one to play it.") }
                Grid {
                    id: sGrid
                    width: parent.width
                    columns: width > 680 ? 3 : 2
                    spacing: 10
                    Repeater {
                        model: page.springs
                        delegate: SpringGraph {
                            width: (sGrid.width - (sGrid.columns - 1) * 10) / sGrid.columns
                            name: modelData.n
                            // Bounce changes the damping of the springs that may overshoot
                            zeta: Math.max(0.25, Math.min(1, 1 - (1 - modelData.z) * Prefs.bounce))
                            stiff: modelData.k * Prefs.motionSpeed * Prefs.motionSpeed
                            info: "ζ " + zeta.toFixed(2) + " · k " + Math.round(stiff)
                        }
                    }
                }
        } } }
        Part { of: "easing"; sourceComponent: Component { FoldColumn { foldId: "motion-" + page.part
                // ---------- tokens: easing ----------
                T { kind: "reading"; width: parent.width; leftPadding: 6; rightPadding: 6; bottomPadding: 4; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim; text: I18n.t("For changes with a fixed duration. Emphasized is for big moves, standard for small ones.") }
                Grid {
                    id: eGrid
                    width: parent.width
                    columns: width > 680 ? 3 : 2
                    spacing: 10
                    Repeater {
                        model: page.easings
                        delegate: SpringGraph {
                            width: (eGrid.width - (eGrid.columns - 1) * 10) / eGrid.columns
                            height: 130
                            name: modelData.n
                            bez: modelData.b
                            dur: modelData.d
                            info: modelData.d + " ms"
                        }
                    }
                }
        } } }
        Part { of: "durations"; sourceComponent: Component { FoldColumn { foldId: "motion-" + page.part
                // ---------- tokens: durations ----------
                T { kind: "reading"; width: parent.width; leftPadding: 6; rightPadding: 6; bottomPadding: 4; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim; text: I18n.t("From a quick tap answer to a whole screen moving. Click a chip to see how long it is.") }
                Rectangle {
                    width: parent.width
                    height: dFlow.implicitHeight + 74
                    radius: M3.sq ? 0 : M3.rk * (M3.rL)
                    color: M3.card
                    Flow {
                        id: dFlow
                        x: 16; y: 16; width: parent.width - 32
                        spacing: 6
                        Repeater {
                            model: page.durations
                            delegate: Rectangle {
                                readonly property bool on: page.durSel === index
                                width: 76; height: 46; radius: M3.sq ? 0 : M3.rk * (on ? 23 : 12)
                                color: on ? M3.primary : (dm.containsMouse ? M3.surfaceHighest : M3.surfaceHigh)
                                Behavior on radius { NumberAnimation { duration: M3.d(200) } }
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Column {
                                    anchors.centerIn: parent
                                    T { anchors.horizontalCenter: parent.horizontalCenter; text: modelData[0]; font.pixelSize: 11; font.weight: Font.Medium; color: parent.parent.on ? M3.inkPrimary : M3.ink }
                                    T { kind: "code"; anchors.horizontalCenter: parent.horizontalCenter; text: modelData[1] + I18n.t(" ms"); font.pixelSize: 10; color: parent.parent.on ? M3.inkPrimary : M3.inkDim }
                                }
                                MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { page.durSel = index; durRun.duration = modelData[1]; durBar.p = 0; durRun.restart() } }
                            }
                        }
                    }
                    Rectangle {
                        id: durBar
                        property real p: 0
                        x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 20
                        width: parent.width - 32; height: 10; radius: M3.sq ? 0 : M3.rk * (5)
                        color: M3.surfaceHighest
                        Rectangle { width: Math.max(10, parent.width * durBar.p); height: parent.height; radius: M3.sq ? 0 : M3.rk * (5); color: M3.primary }
                        NumberAnimation { id: durRun; target: durBar; property: "p"; from: 0; to: 1; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] }
                    }
                }
        } } }
        Part { of: "gesture"; sourceComponent: Component { FoldColumn { foldId: "motion-" + page.part
                // ---------- gesture ----------
                T { kind: "reading"; width: parent.width; leftPadding: 6; rightPadding: 6; bottomPadding: 4; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim; text: I18n.t("Throw the shape and let go: the spring takes the speed of your hand and brings it home.") }
                Rectangle {
                    id: pad
                    width: parent.width
                    height: 230
                    radius: M3.sq ? 0 : M3.rk * (M3.rXL)
                    color: M3.stageTop
                    clip: true
                    // home
                    Rectangle { anchors.centerIn: parent; width: 84; height: 84; radius: M3.sq ? 0 : M3.rk * (42); color: "transparent"; border.width: 2; border.color: M3.alpha(M3.primary, 0.35) }
                    T { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 14; text: I18n.t("Drag and let go"); font.pixelSize: 12; color: M3.inkDim }
                    Item {
                        id: blob
                        // offset from home, its speed, and the spring that pulls it back
                        property real ox: 0
                        property real oy: 0
                        property real vx: 0
                        property real vy: 0
                        property bool held: false
                        // V6.80: the way it leans follows its speed smoothly (it jumped about when it slowed down: the angle
                        // of a tiny speed is noise)
                        property real lean: 0
                        readonly property real k: M3.bouncy ? 260 : 320
                        readonly property real c: (M3.bouncy ? 11 : 30) / Math.max(0.35, Prefs.bounce)
                        // it stays inside the pad: a throw stops at the edge instead of flying out of sight
                        readonly property real maxX: pad.width / 2 - 40
                        readonly property real maxY: pad.height / 2 - 40
                        width: 72; height: 72
                        x: pad.width / 2 - 36 + ox
                        y: pad.height / 2 - 36 + oy
                        // squash a little in the direction it moves
                        readonly property real sp: Math.min(1, Math.sqrt(vx * vx + vy * vy) / 2600)
                        Rectangle {
                            anchors.centerIn: parent
                            rotation: blob.lean
                            width: 72 * (1 + blob.sp * 0.35); height: 72 * (1 - blob.sp * 0.22)
                            radius: M3.sq ? 0 : M3.rk * (blob.held ? 22 : height / 2)
                            color: M3.primary
                            Behavior on radius { NumberAnimation { duration: M3.d(260); easing.type: Easing.OutBack; easing.overshoot: 2 * Prefs.bounce } }
                            Icon { anchors.centerIn: parent; rotation: -blob.lean; name: "pan_tool"; glyph: ""; size: 24; color: M3.inkPrimary; filled: blob.held }
                        }
                        function steer() {
                            const s = Math.sqrt(vx * vx + vy * vy)
                            if (s < 60) return
                            let a = Math.atan2(vy, vx) * 180 / Math.PI, d = a - lean
                            while (d > 180) d -= 360
                            while (d < -180) d += 360
                            lean += d * 0.35
                        }
                        Timer {
                            id: physics
                            interval: 16; repeat: true
                            property double last: 0
                            onRunningChanged: last = Date.now()
                            onTriggered: {
                                const now = Date.now(), dt = Math.min(0.04, Math.max(0.004, (now - last) / 1000)); last = now
                                blob.vx += (-blob.k * blob.ox - blob.c * blob.vx) * dt
                                blob.vy += (-blob.k * blob.oy - blob.c * blob.vy) * dt
                                blob.ox += blob.vx * dt
                                blob.oy += blob.vy * dt
                                // the pad's edges: it bounces off them softly
                                if (Math.abs(blob.ox) > blob.maxX) { blob.ox = Math.sign(blob.ox) * blob.maxX; blob.vx = -blob.vx * 0.4 }
                                if (Math.abs(blob.oy) > blob.maxY) { blob.oy = Math.sign(blob.oy) * blob.maxY; blob.vy = -blob.vy * 0.4 }
                                blob.steer()
                                if (Math.abs(blob.ox) + Math.abs(blob.oy) < 0.3 && Math.abs(blob.vx) + Math.abs(blob.vy) < 4) { blob.ox = 0; blob.oy = 0; blob.vx = 0; blob.vy = 0; stop() }
                            }
                        }
                        // the hand: not turned with the shape (it was a child of the turning shape, so where you held it
                        // moved under the pointer), and the page does not scroll while you drag (the page took the drag
                        // over half way and the shape stuck where it was)
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -10
                            preventStealing: true
                            cursorShape: blob.held ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            property real px: 0
                            property real py: 0
                            property double pt: 0
                            onPressed: function(e) { physics.stop(); blob.held = true; blob.vx = 0; blob.vy = 0; const p = mapToItem(pad, e.x, e.y); px = p.x; py = p.y; pt = Date.now() }
                            onPositionChanged: function(e) {
                                if (!blob.held) return
                                const p = mapToItem(pad, e.x, e.y), now = Date.now(), dt = Math.max(8, now - pt) / 1000
                                const dx = p.x - px, dy = p.y - py
                                blob.ox = Math.max(-blob.maxX, Math.min(blob.maxX, blob.ox + dx))
                                blob.oy = Math.max(-blob.maxY, Math.min(blob.maxY, blob.oy + dy))
                                blob.vx = blob.vx * 0.4 + (dx / dt) * 0.6; blob.vy = blob.vy * 0.4 + (dy / dt) * 0.6
                                blob.steer()
                                px = p.x; py = p.y; pt = now
                            }
                            onReleased: { blob.held = false; if (Date.now() - pt > 80) { blob.vx = 0; blob.vy = 0 } physics.start() }
                            onCanceled: { blob.held = false; physics.start() }
                        }
                    }
                }
        } } }
    }
}
