import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// V10: the keyboard on the screen (SUPER + ALT + K), for a mouse or a finger. What you press goes to the app you are in (wtype).
// It takes no focus itself. Drag it by its upper edge; hold a letter for its Polish or accented sisters.
PanelWindow {
    id: ok
    screen: Mon.screen
    property bool open: false
    property bool shift: false
    property bool caps: false
    property bool ctrl: false
    property bool alt: false
    property bool sup: false
    property bool signs: false
    readonly property bool big: shift !== caps
    Trigger { name: "osk-open"; fresh: true; onFired: function(o) { ok.open = !ok.open; Sfx.play("click") } }
    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Look.ms(ok.open ? 360 : 180); easing.type: Easing.BezierSpline; easing.bezierCurve: ok.open ? Look.decel : Look.accel } }
    visible: t > 0.01
    color: "transparent"
    anchors { bottom: true; left: true; right: true }
    implicitHeight: 420
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-osk"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: kb }
    NPal { id: pal; theme: "shell"; alpha: Math.max(0.9, Look.panel) }
    readonly property var rows: signs
        ? [["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "BackSpace"], ["@", "#", "$", "%", "&", "*", "-", "+", "(", ")"], ["Tab", "!", "\"", "'", ":", ";", "/", "?", "=", "_", "Return"], ["{", "}", "[", "]", "<", ">", "\\", "|", "~", "`", "^"], ["abc", "Ctrl", "Alt", "space", "Left", "Up", "Down", "Right", "Escape"]]
        : [["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "BackSpace"], ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"], ["Caps", "a", "s", "d", "f", "g", "h", "j", "k", "l", "Return"], ["Shift", "z", "x", "c", "v", "b", "n", "m", ",", ".", "Shift"], ["123", "Super", "Ctrl", "Alt", "space", "Left", "Up", "Down", "Right"]]
    readonly property var sisters: ({ a: ["ą", "ä", "à", "á"], c: ["ć", "ç"], e: ["ę", "é", "è", "ë"], l: ["ł"], n: ["ń", "ñ"], o: ["ó", "ö", "ô"], s: ["ś", "ß"], z: ["ż", "ź"], u: ["ü", "ú", "ù"], i: ["í", "ï"] })
    readonly property var wide: ({ BackSpace: 1.7, Return: 1.7, Caps: 1.5, Shift: 1.5, Tab: 1.3, space: 2.9, "123": 1.3, abc: 1.3, Super: 1.2, Ctrl: 1.2, Alt: 1.2 })
    readonly property var signOf: ({ BackSpace: "backspace", Return: "keyboard_return", Caps: "keyboard_capslock", Shift: "shift", Tab: "keyboard_tab", Left: "arrow_back", Right: "arrow_forward", Up: "arrow_upward", Down: "arrow_downward", Escape: "close", space: "space_bar" })
    function held(k) { return k === "Shift" ? shift : k === "Caps" ? caps : k === "Ctrl" ? ctrl : k === "Alt" ? alt : k === "Super" ? sup : false }
    property var line: []
    Process { id: send; onExited: ok.next() }
    function next() { if (send.running || !line.length) return; const a = line[0]; line = line.slice(1); send.command = ["wtype"].concat(a); send.running = true }
    function press(k) {
        Sfx.play("type")
        if (k === "123" || k === "abc") { signs = !signs; return }
        if (k === "Shift") { shift = !shift; return } if (k === "Caps") { caps = !caps; return } if (k === "Ctrl") { ctrl = !ctrl; return } if (k === "Alt") { alt = !alt; return } if (k === "Super") { sup = !sup; return }
        const mods = [], ups = []
        const add = function(m) { mods.push("-M", m); ups.push("-m", m) }
        if (ctrl) add("ctrl"); if (alt) add("alt"); if (sup) add("logo")
        const named = k.length > 1
        if (shift && (named || mods.length)) add("shift")
        const c = !named && big && !mods.length ? k.toUpperCase() : k
        // (a plain letter is typed; with Ctrl and the like the key itself is pressed)
        line = line.concat([mods.concat(named || mods.length ? ["-k", ({ ",": "comma", ".": "period", "/": "slash", "-": "minus" })[k] || k] : ["--", c]).concat(ups)]); next()
        shift = false; ctrl = false; alt = false; sup = false
    }
    Rectangle {
        id: kb
        readonly property real unit: Math.min(74, (ok.width - 60) / 13)
        width: unit * 12.4 + 24; height: 5 * (unit * 0.82 + 6) + 40
        property real ox: 0
        property real oy: 0
        x: Math.max(0, Math.min(parent.width - width, (parent.width - width) / 2 + ox)); y: Math.max(0, parent.height - height - 20 + oy) + (1 - ok.t) * 320
        radius: Look.sq ? 0 : Look.rk * 30; color: pal.surface; border.width: 1; border.color: pal.line
        Fog { under: parent }
        Skin { r: parent.radius }
        Frame { }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 8; width: 60; height: 5; radius: 3; color: pal.dim }
        MouseArea { width: parent.width; height: 24; cursorShape: Qt.SizeAllCursor; property real x0; property real y0; onPressed: function(m) { x0 = m.x; y0 = m.y } onPositionChanged: function(m) { if (pressed) { kb.ox += m.x - x0; kb.oy = Math.min(0, kb.oy + m.y - y0) } } }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 12; y: 4; width: 22; height: 22; radius: 11; color: "transparent"; MIcon { anchors.centerIn: parent; size: 16; name: "keyboard_hide"; glyph: ""; color: pal.dim } MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: ok.open = false } }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter; y: 28; spacing: 6
            Repeater { model: ok.rows
                delegate: Row { id: rw; required property var modelData; anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
                    Repeater { model: rw.modelData
                        delegate: Rectangle { id: k; required property var modelData
                            readonly property bool on: ok.held(modelData)
                            readonly property bool soft: modelData.length > 1 && modelData !== "space"
                            width: (kb.unit - 6) * (ok.wide[modelData] || 1); height: kb.unit * 0.82; radius: Look.sq ? 0 : Look.rk * (km.pressed || on ? 12 : 18)
                            color: on || modelData === "Return" ? pal.primary : km.pressed ? pal.container : soft ? pal.cardHi : pal.card
                            Behavior on radius { NumberAnimation { duration: 140 } }
                            scale: km.pressed ? 0.94 : 1
                            readonly property color ink: on || modelData === "Return" ? pal.inkPrimary : pal.fg
                            MIcon { visible: !!ok.signOf[k.modelData]; anchors.centerIn: parent; size: 20; name: ok.signOf[k.modelData] || ""; glyph: ""; color: k.ink }
                            Text { visible: !ok.signOf[k.modelData]; anchors.centerIn: parent; text: k.modelData.length === 1 && ok.big ? k.modelData.toUpperCase() : k.modelData; color: k.ink; font.family: Fonts.main; font.pixelSize: k.modelData.length > 1 ? 13 : 19; font.weight: Font.Medium }
                            MouseArea { id: km; anchors.fill: parent; pressAndHoldInterval: 380; property bool long: false
                                onPressed: long = false
                                onPressAndHold: { if (ok.sisters[k.modelData]) { long = true; const p = k.mapToItem(kb, k.width / 2, 0); sis.of = k.modelData; sis.cx = p.x; sis.cy = p.y } else rep.start() }
                                onReleased: { rep.stop(); if (!long && containsMouse) ok.press(k.modelData) }
                                onCanceled: rep.stop()
                                Timer { id: rep; interval: 60; repeat: true; onTriggered: if (k.modelData === "BackSpace" || ok.signOf[k.modelData] === "arrow_back" || ok.signOf[k.modelData] === "arrow_forward") ok.press(k.modelData) } } } } } }
        }
        Rectangle { id: sis; property string of: ""; property real cx: 0; property real cy: 0; visible: of !== ""; x: Math.max(8, Math.min(kb.width - width - 8, cx - width / 2)); y: cy - 58; width: sr.implicitWidth + 12; height: 52; radius: Look.sq ? 0 : Look.rk * 20; color: pal.container
            Row { id: sr; x: 6; y: 4; Repeater { model: ok.sisters[sis.of] || []; Rectangle { required property var modelData; width: 44; height: 44; radius: Look.sq ? 0 : Look.rk * 16; color: sm.containsMouse ? pal.primary : "transparent"; Text { anchors.centerIn: parent; text: ok.big ? parent.modelData.toUpperCase() : parent.modelData; color: sm.containsMouse ? pal.inkPrimary : pal.inkContainer; font.family: Fonts.main; font.pixelSize: 20 } MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; onClicked: { ok.press(parent.modelData); sis.of = "" } } } } }
            Timer { interval: 4000; running: sis.of !== ""; onTriggered: sis.of = "" } }
    }
}
