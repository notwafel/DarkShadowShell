import Quickshell
import Quickshell.Wayland
import QtQuick

// V9.6.1: the last ten seconds of the year, big, and what comes after them (Moments.qml). Every click goes through it, and it stays
// away from a game or a film on the whole screen (shell.qml makes it only when there is none).
PanelWindow {
    id: ny
    screen: Mon.screen
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-newyear"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { }
    NPal { id: pal; theme: "shell"; alpha: 1; cardAlpha: 1 }
    readonly property bool done: Moments.show
    readonly property real u: Math.min(width / 1920, height / 1080)
    property real there: 0
    NumberAnimation on there { from: 0; to: 1; duration: 700; easing.type: Easing.OutCubic }
    // the show ends softly, a little before the window goes
    property real leave: 0
    Timer { interval: 15400; running: ny.done; onTriggered: leaveA.start() }
    NumberAnimation { id: leaveA; target: ny; property: "leave"; to: 1; duration: 1300; easing.type: Easing.InOutSine }

    Rectangle { anchors.fill: parent; color: "#05060a"; opacity: (ny.done ? 0.46 : 0.30) * ny.there * (1 - ny.leave); Behavior on opacity { enabled: ny.done && ny.leave === 0; NumberAnimation { duration: 500 } } }
    Loader {
        anchors.fill: parent; active: ny.done
        sourceComponent: Sky { kind: "fireworks"; amount: 1; glow: Look.accentHi; light: Look.eco; dpr: ny.screen ? Math.max(1, ny.screen.devicePixelRatio || 1) : 1; opacity: 1 - ny.leave }
    }

    // ---------- 10 .. 1 ----------
    Item {
        id: num
        anchors.centerIn: parent
        width: 430 * ny.u; height: width
        visible: !ny.done
        opacity: ny.there
        property int n: Math.max(1, Math.min(10, Moments.togo))
        property real beat: 0
        property real turn: 0
        onNChanged: hit()
        Component.onCompleted: hit()
        function hit() { beatA.restart(); turnA.to = turn + 36; turnA.restart(); ringA.restart(); Sfx.play("click") }
        NumberAnimation { id: beatA; target: num; property: "beat"; from: 1; to: 0; duration: 820; easing.type: Easing.OutCubic }
        NumberAnimation { id: turnA; target: num; property: "turn"; duration: 760; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
        // a wave that leaves it every second
        Rectangle { id: ring; property real k: 1; anchors.centerIn: parent; width: parent.width * (0.8 + 1.5 * k); height: width; radius: Look.sq ? 0 : Look.rk * width / 2; color: "transparent"
            border.width: Math.max(1, 26 * ny.u * (1 - k)); border.color: Look.accentHi; opacity: 0.55 * (1 - k)
            NumberAnimation { id: ringA; target: ring; property: "k"; from: 0; to: 1; duration: 980; easing.type: Easing.OutCubic } }
        WavyArc { anchors.fill: parent; anchors.margins: -34 * ny.u; thick: 9 * ny.u; waves: 24; value: num.n / 10; moving: true; color: pal.primary; track: Qt.rgba(1, 1, 1, 0.16)
            Behavior on value { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } } }
        Blob { anchors.centerIn: parent; width: parent.width * (0.86 + 0.13 * num.beat); height: width; kind: Look.shape; color: num.n <= 3 ? pal.primary : pal.container; rotation: num.turn
            Behavior on color { ColorAnimation { duration: 260 } } }
        Text {
            anchors.centerIn: parent; text: num.n; color: num.n <= 3 ? pal.inkPrimary : pal.inkContainer
            font.family: Fonts.numbers; font.pixelSize: 250 * ny.u; font.weight: Font.Black; scale: 1 + 0.34 * num.beat }
    }

    // ---------- the new year ----------
    Column {
        anchors.centerIn: parent; spacing: 6 * ny.u
        visible: ny.done; opacity: 1 - ny.leave; scale: 1 + 0.12 * ny.leave
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            Repeater {
                // (the year that is there now; tried in summer: the one the countdown was for)
                model: ny.done ? String(Moments.year).split("") : []
                Text {
                    id: ch
                    required property string modelData
                    required property int index
                    property real p: 0
                    text: modelData; color: "white"; font.family: Fonts.numbers; font.pixelSize: 330 * ny.u; font.weight: Font.Black
                    style: Text.Outline; styleColor: Qt.alpha(Look.accentHi, 0.35)
                    opacity: Math.min(1, p * 1.6)
                    transform: [Scale { origin.x: ch.width / 2; origin.y: ch.height * 0.8; xScale: 0.5 + 0.5 * ch.p; yScale: 0.3 + 0.7 * ch.p }, Translate { y: (1 - ch.p) * 190 * ny.u - 9 * ny.u * Math.sin(ny.bob + ch.index * 0.8) }]
                    SequentialAnimation { running: true; PauseAnimation { duration: 90 + ch.index * 110 } NumberAnimation { target: ch; property: "p"; from: 0; to: 1; duration: 900; easing.type: Easing.OutBack; easing.overshoot: 1.9 } }
                }
            }
        }
        Text {
            id: wish
            property real p: 0
            anchors.horizontalCenter: parent.horizontalCenter
            text: Tr.t("Happy New Year!"); color: Look.accentHi; font.family: Fonts.title; font.pixelSize: 62 * ny.u; font.weight: Font.Bold
            opacity: p; font.letterSpacing: (1 - p) * 26 * ny.u
            SequentialAnimation { running: ny.done; PauseAnimation { duration: 900 } NumberAnimation { target: wish; property: "p"; from: 0; to: 1; duration: 1100; easing.type: Easing.OutCubic } }
        }
    }
    property real bob: 0
    FrameAnimation { running: ny.done; onTriggered: ny.bob += Math.min(0.05, frameTime) * 1.9 }
}
