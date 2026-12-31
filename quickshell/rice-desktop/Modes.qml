import Quickshell
import Quickshell.Wayland
import QtQuick

// V10: the wheel of modes (SUPER + SHIFT + M, the tile in the control center, the launcher; rice-modes open).
// Your modes stand in a ring, the one you point at tells in the middle what it does. A click, Enter or its number starts it;
// the one that is on turns slowly, and picking it again ends it.
PanelWindow {
    id: w
    screen: Mon.screen
    property bool open: false
    property int sel: -1                       // the one you point at
    property real t: 0
    NumberAnimation { id: tA; target: w; property: "t"; easing.type: Easing.BezierSpline }
    function go(up) {
        open = up
        tA.stop(); tA.to = up ? 1 : 0; tA.duration = Look.ms(up ? 600 : 280); tA.easing.bezierCurve = up ? Look.decel : Look.away; tA.start()
        if (up) { ModeSvc.read(); sel = Math.max(0, ModeSvc.list.findIndex(function(m) { return m.key === ModeSvc.on })); keys.forceActiveFocus() }
    }
    Trigger { name: "modes-open"; fresh: true; onFired: function(o) { const up = o.indexOf("close") < 0 && !w.open; if (up) Sfx.play("click"); w.go(up) } }
    function pick(i) {
        const m = ModeSvc.list[i]
        if (!m) return
        sel = i
        Sfx.play(ModeSvc.on === m.key ? "switch-off" : "switch-on")
        ModeSvc.flip(m.key)
        leave.restart()
    }
    Timer { id: leave; interval: 420; onTriggered: w.go(false) }        // long enough to see it take the color

    NPal { id: pal; theme: "shell"; alpha: Look.panel; cardAlpha: Look.tiles }
    readonly property var list: ModeSvc.list
    readonly property int n: list.length
    readonly property var at: list[sel] || null
    // the ring: as big as the screen allows, the shapes as big as their number allows
    readonly property real ring: Math.min(height * 0.31, width * 0.36, n > 8 ? 330 : 270)
    readonly property real dot: Math.min(138, n > 1 ? 2 * ring * Math.sin(Math.PI / n) * 0.8 : 138)

    visible: t > 0.004
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-taskview"    // the same blur over the whole screen as the Task view (config/hypr/rice-rofi.lua)
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.46 * w.t) }
    MouseArea { anchors.fill: parent; onClicked: w.go(false) }
    Item {
        id: keys
        focus: true
        Keys.onPressed: function(e) {
            const k = e.key
            e.accepted = true
            if (k === Qt.Key_Escape) w.go(false)
            else if (k === Qt.Key_Right || k === Qt.Key_Down || k === Qt.Key_Tab) w.sel = (w.sel + 1) % Math.max(1, w.n)
            else if (k === Qt.Key_Left || k === Qt.Key_Up || k === Qt.Key_Backtab) w.sel = (w.sel + w.n - 1) % Math.max(1, w.n)
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) w.pick(w.sel)
            else if (k === Qt.Key_0 || k === Qt.Key_Backspace) { if (ModeSvc.on !== "") { Sfx.play("switch-off"); ModeSvc.off() } w.go(false) }
            else if (k >= Qt.Key_1 && k <= Qt.Key_9 && !(e.modifiers & Qt.MetaModifier)) w.pick(k - Qt.Key_1)
            else e.accepted = false
        }
    }

    Item {
        id: hub
        anchors.centerIn: parent
        width: 1; height: 1

        // ---------- the middle: what the one you point at does ----------
        Rectangle {
            id: mid
            anchors.centerIn: parent
            width: 2 * (w.ring - w.dot / 2 - 16); height: width; radius: Look.sq ? 0 : width / 2
            color: pal.surface
            border.width: 1; border.color: pal.line
            scale: 0.7 + 0.3 * w.t; opacity: w.t
            MouseArea { anchors.fill: parent }
            Column {
                anchors.centerIn: parent
                width: parent.width * 0.74; spacing: 7
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: ModeSvc.nameOf(w.at); color: pal.fg
                    font.family: Fonts.title; font.pixelSize: Math.max(20, mid.width * 0.105); font.weight: Font.Bold }
                Text {
                    readonly property var says: ModeSvc.saysOf(w.at)
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 5; elide: Text.ElideRight; lineHeight: 1.15
                    text: says.length ? says.join("  ·  ") : Tr.t("Nothing yet: Settings > Modes")
                    color: pal.dim; font.family: Fonts.main; font.pixelSize: 13 }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: how.implicitWidth + 26; height: 30; radius: Look.sq ? 0 : 15
                    readonly property bool lit: w.at !== null && w.at.key === ModeSvc.on
                    color: lit ? pal.primary : pal.container
                    Behavior on color { ColorAnimation { duration: 200 } }
                    Text { id: how; anchors.centerIn: parent; color: parent.lit ? pal.inkPrimary : pal.inkContainer; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold
                        text: !parent.lit ? Tr.t("Start") : ModeSvc.by === "time" ? Tr.t("On, by the clock") : ModeSvc.by === "app" ? Tr.t("On, an app is open") : Tr.t("On, click to end") }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: w.pick(w.sel) }
                }
            }
        }

        // ---------- the ring ----------
        Repeater {
            model: w.visible ? w.list : []
            delegate: Item {
                id: d
                required property var modelData
                required property int index
                readonly property bool lit: modelData.key === ModeSvc.on
                readonly property bool hot: w.sel === index
                // one after another out of the middle, turning into their places
                readonly property real own: Math.max(0, Math.min(1, w.t * (1 + w.n * 0.09) - index * 0.09))
                // (on a spring: a little past its place and back)
                readonly property real sp: !w.open ? own : 1 + Look.give * 0.9 * Math.pow(own - 1, 2) * own * 1.6 - Math.pow(1 - own, 3)
                readonly property real a: -Math.PI / 2 + 2 * Math.PI * index / Math.max(1, w.n) - (1 - own) * 0.9
                width: w.dot; height: w.dot
                x: Math.cos(a) * w.ring * (0.3 + 0.7 * sp) - width / 2
                y: Math.sin(a) * w.ring * (0.3 + 0.7 * sp) - height / 2
                opacity: own
                scale: (0.4 + 0.6 * sp) * (ma.pressed ? 0.93 : hot ? 1.08 : 1)
                Behavior on scale { enabled: w.t === 1; NumberAnimation { duration: Look.ms(350); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.quick } }
                Blob {
                    id: shape
                    anchors.fill: parent
                    kind: d.modelData.shape
                    color: d.lit ? pal.primary : d.hot ? pal.container : pal.surface
                    rotation: d.hot && !d.lit ? 30 : 0
                    Behavior on rotation { enabled: !d.lit; NumberAnimation { duration: Look.ms(500); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
                    RotationAnimation on rotation { running: d.lit && w.t === 1; from: 0; to: 360; duration: 24000; loops: Animation.Infinite }
                }
                Column {
                    anchors.centerIn: parent; spacing: 2; width: parent.width * 0.72
                    MIcon { anchors.horizontalCenter: parent.horizontalCenter; size: w.dot * 0.27; name: d.modelData.icon; glyph: ""; color: d.lit ? pal.inkPrimary : pal.fg }
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: ModeSvc.nameOf(d.modelData); color: d.lit ? pal.inkPrimary : pal.fg
                        font.family: Fonts.main; font.pixelSize: Math.max(11, w.dot * 0.105); font.weight: Font.DemiBold }
                }
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onEntered: if (w.open) w.sel = d.index; onClicked: w.pick(d.index) }
            }
        }
    }

    // under it: the keys, and the way to make them yours
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.min(parent.height - 64, parent.height / 2 + w.ring + w.dot / 2 + 34) + (1 - w.t) * 20
        opacity: w.t; spacing: 10
        Rectangle {
            width: tip.implicitWidth + 30; height: 38; radius: Look.sq ? 0 : 19; color: pal.surface
            Text { id: tip; anchors.centerIn: parent; text: w.n ? Tr.t("1 to %1 starts one, 0 ends it").replace("%1", Math.min(9, w.n)) : ""; color: pal.dim; font.family: Fonts.main; font.pixelSize: 12 }
        }
        Rectangle {
            width: er.implicitWidth + 30; height: 38; radius: Look.sq ? 0 : em.containsMouse ? 12 : 19; color: em.containsMouse ? pal.container : pal.surface
            Behavior on radius { NumberAnimation { duration: 180 } }
            Row { id: er; anchors.centerIn: parent; spacing: 7
                MIcon { size: 16; name: "edit"; glyph: ""; color: pal.fg; anchors.verticalCenter: parent.verticalCenter }
                Text { text: Tr.t("Edit modes"); color: pal.fg; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter } }
            MouseArea { id: em; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { w.go(false); Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-settings", "68"]) } }
        }
    }
}
