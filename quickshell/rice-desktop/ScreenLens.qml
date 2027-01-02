import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// V9.1.8: SUPER + SHIFT + T: everything on the screen in your language (rice-lens). The screen stands still, a light runs over it while it
// is read, and every piece of text turns over into its translation, where it stood. Hold Space for the original, a click
// copies one, Esc or a click beside them closes it.
PanelWindow {
    id: sl
    property string output: ""
    screen: { const l = Quickshell.screens; for (let i = 0; i < l.length; i++) if (l[i].name === output) return l[i]; return Mon.screen }
    property bool open: false
    property string pic: ""
    property var boxes: []
    property var texts: ({})
    property string phase: "read"             // read | translate | done
    property string why: ""
    property bool orig: false
    property int copied: -1
    readonly property int got: { let n = 0; for (const k in texts) if (texts[k] !== "") n++; return n }
    NPal { id: pal; theme: "shell"; alpha: 1; cardAlpha: 1 }
    Trigger { name: "lens-open"; fresh: true; onFired: function(l) {
        const p = l.trim().split(/\s+/)
        // again while it is open: it closes
        if (sl.open) { Quickshell.execDetached(["rm", "-f", "--", p[1]]); sl.close(); return }
        if (!/\/rice-lens-\d+\.png$/.test(p[1] || "")) return
        sl.output = p[2] === "-" ? "" : p[2]; sl.boxes = []; sl.texts = ({}); sl.why = ""; sl.phase = "read"; sl.orig = false; sl.copied = -1
        sl.pic = p[1]; sl.open = true; readP.running = false; readP.command = [Quickshell.env("HOME") + "/.local/bin/rice-lens", "read", p[1]]; readP.running = true; keys.forceActiveFocus()
    } }
    Process {
        id: readP
        stdout: SplitParser { onRead: function(line) {
            let j; try { j = JSON.parse(line) } catch (e) { return }
            if (j.boxes) { sl.boxes = j.boxes; sl.phase = j.boxes.length > 0 ? "translate" : "done"; if (j.boxes.length === 0) sl.why = "none" }
            if (j.text) sl.texts = Object.assign({}, sl.texts, j.text)
            if (j.why) sl.why = j.why
            if (j.done !== undefined) sl.phase = "done"
        } }
        onExited: { if (sl.phase !== "done") { sl.phase = "done"; if (sl.why === "" && sl.got === 0) sl.why = "none" } }
    }
    function close() { if (!open) return; open = false; readP.running = false; Quickshell.execDetached(["rm", "-f", "--", pic]) }
    property real t: 0
    Behavior on t { NumberAnimation { duration: Look.ms(sl.open ? 360 : 200); easing.type: Easing.OutCubic } }
    onOpenChanged: t = open ? 1 : 0
    visible: open || t > 0.01
    onVisibleChanged: if (!visible) pic = ""
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-lens"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Item {
        id: all
        anchors.fill: parent; opacity: sl.open ? 1 : sl.t
        Image { id: shot; anchors.fill: parent; source: sl.pic !== "" ? "file://" + sl.pic : ""; cache: false; asynchronous: false; fillMode: Image.Stretch; smooth: false }
        readonly property real k: shot.implicitWidth > 0 ? width / shot.implicitWidth : 1
        Rectangle { anchors.fill: parent; color: "black"; opacity: (sl.phase === "read" ? 0.14 : 0.3) * sl.t * (sl.orig ? 0.4 : 1); Behavior on opacity { NumberAnimation { duration: 260 } } }
        MouseArea { anchors.fill: parent; onClicked: sl.close() }
        // it is being read: a soft light goes over the screen
        Rectangle { visible: sl.phase === "read" && sl.open; width: parent.width; height: 220; rotation: 0
            gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 0.85; color: Qt.rgba(pal.primary.r, pal.primary.g, pal.primary.b, 0.34) } GradientStop { position: 1; color: "transparent" } }
            NumberAnimation on y { running: sl.phase === "read" && sl.open; from: -220; to: sl.height; duration: 1500; loops: Animation.Infinite; easing.type: Easing.InOutSine } }
        Repeater {
            model: sl.boxes.length
            delegate: Item {
                id: bx
                required property int index
                readonly property var b: sl.boxes[index]
                readonly property string tr: sl.texts[index] !== undefined ? sl.texts[index] : ""
                readonly property bool has: tr !== ""
                // until its translation is there: a thin line under the text
                readonly property real pad: Math.max(3, Math.min(9, b.h / b.n * all.k * 0.22))
                x: b.x * all.k - pad; y: b.y * all.k - pad
                width: b.w * all.k + 2 * pad; height: b.h * all.k + 2 * pad
                Rectangle { visible: !bx.has && sl.phase !== "done" && !sl.orig; x: bx.pad; width: parent.width - 2 * bx.pad; anchors.bottom: parent.bottom; height: 2; radius: 1; color: pal.primary; opacity: 0.55
                    SequentialAnimation on opacity { running: visible && sl.open; loops: Animation.Infinite; NumberAnimation { to: 0.15; duration: 600 } NumberAnimation { to: 0.6; duration: 600 } } }
                Rectangle {
                    id: face
                    readonly property real most: sl.width - bx.x - 6
                    anchors.verticalCenter: parent.verticalCenter
                    // one line may go on to the right a little when the translation is longer
                    width: bx.b.n === 1 ? Math.max(parent.width, Math.min(most, parent.width * 1.5, tx.implicitWidth + 2 * bx.pad + 6)) : parent.width
                    height: parent.height
                    radius: Look.sq ? 0 : Look.rk * Math.min(height / 2, 12); color: sl.copied === bx.index ? pal.primary : (hm.containsMouse ? pal.cardHi : pal.surface)
                    border.width: hm.containsMouse ? 1.5 : 0; border.color: pal.primary; z: hm.containsMouse ? 5 : 0
                    visible: bx.has && opacity > 0.01; opacity: sl.orig ? 0 : turn.p; Behavior on color { ColorAnimation { duration: 160 } }
                    transform: Rotation { origin.x: face.width / 2; origin.y: face.height / 2; axis { x: 1; y: 0; z: 0 } angle: (1 - turn.p) * -85 }
                    QtObject { id: turn; property real p: 0 }
                    readonly property bool here: bx.has
                    onHereChanged: if (here) turnA.start()
                    Component.onCompleted: if (here) turnA.start()
                    SequentialAnimation { id: turnA; PauseAnimation { duration: Math.min(500, (bx.b.y * all.k / Math.max(1, sl.height)) * 420) } NumberAnimation { target: turn; property: "p"; to: 1; duration: Look.ms(420); easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
                    Text { id: tx; anchors.fill: parent; anchors.leftMargin: bx.pad + 2; anchors.rightMargin: bx.pad; anchors.topMargin: 1; anchors.bottomMargin: 1; verticalAlignment: Text.AlignVCenter; text: bx.tr; textFormat: Text.PlainText
                        wrapMode: bx.b.n > 1 ? Text.WordWrap : Text.NoWrap; elide: Text.ElideRight; color: sl.copied === bx.index ? pal.inkPrimary : pal.fg; font.family: Fonts.main; font.weight: Font.Medium
                        fontSizeMode: Text.Fit; minimumPixelSize: 8; font.pixelSize: Math.max(9, Math.min(64, Math.round(bx.b.s * all.k * 1.12))) }
                    MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { Quickshell.execDetached(["bash", "-c", "printf %s \"$1\" | wl-copy", "_", bx.tr]); Sfx.play("click"); sl.copied = bx.index; cpT.restart() } }
                }
            }
        }
        Timer { id: cpT; interval: 900; onTriggered: sl.copied = -1 }
        // what is going on, and what the keys do
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - (height + 34) * sl.t; width: hint.implicitWidth + 44; height: 52; radius: Look.sq ? 0 : Look.rk * 26; color: pal.surface; border.width: 1; border.color: pal.line
            MouseArea { anchors.fill: parent }
            Row { id: hint; anchors.centerIn: parent; spacing: 12
                Item { width: 26; height: 26; anchors.verticalCenter: parent.verticalCenter
                    Blob { anchors.fill: parent; kind: Look.shape; color: pal.primary; RotationAnimator on rotation { from: 0; to: 360; duration: 2200; loops: Animation.Infinite; running: sl.open && sl.phase !== "done" } }
                    MIcon { anchors.centerIn: parent; size: 14; name: sl.phase === "done" && sl.why === "" ? "check" : "translate"; glyph: ""; color: pal.inkPrimary } }
                Text { anchors.verticalCenter: parent.verticalCenter; color: pal.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold
                    text: sl.why === "tesseract" ? Tr.t("Install tesseract with a language (Arch: tesseract tesseract-data-eng tesseract-data-pol)") : sl.why === "offline" ? Tr.t("No answer from the translator (offline?)") : sl.why === "slow" ? Tr.t("Reading took too long")
                        : sl.why === "none" ? Tr.t("No text was found") : sl.phase === "read" ? Tr.t("Reading the screen ...") : sl.phase === "translate" ? Tr.t("Translating ...") : (sl.got === 0 ? Tr.t("It is in your language already") : Tr.t("Space: original  ·  click: copy  ·  Esc: close")) } }
        }
    }
    Item { id: keys; focus: true
        Keys.onPressed: function(e) { if (e.key === Qt.Key_Space) { if (!e.isAutoRepeat) sl.orig = true; e.accepted = true } else if (e.key === Qt.Key_Escape || e.key === Qt.Key_Q) { sl.close(); e.accepted = true } }
        Keys.onReleased: function(e) { if (e.key === Qt.Key_Space && !e.isAutoRepeat) { sl.orig = false; e.accepted = true } } }
}
