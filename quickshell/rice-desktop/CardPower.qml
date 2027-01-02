import Quickshell
import Quickshell.Io
import QtQuick

// V8.20: the power card of the bar: lock, sleep, log out, restart, shut down. The last three ask once more: the button fills up
// and waits for a second click, so nothing happens by accident.
Item {
    id: po
    property var bp: null
    implicitHeight: 54 + 96 + 8 + 72
    property string armed: ""
    readonly property string b: "\"$HOME/.local/bin/"
    readonly property var items: [
        { key: "lock", label: Tr.t("Lock"), icon: "lock", cmd: b + "rice-power\" lock", ask: false },
        { key: "suspend", label: Tr.t("Sleep"), icon: "bedtime", cmd: b + "rice-power\" lock; sleep 0.6; " + b + "rice-sys\" suspend", ask: false },
        { key: "logout", label: Tr.t("Log out"), icon: "logout", cmd: b + "logout\"", ask: true },
        { key: "reboot", label: Tr.t("Restart"), icon: "restart_alt", cmd: b + "rice-sys\" reboot", ask: true },
        { key: "poweroff", label: Tr.t("Shut down"), icon: "power_settings_new", cmd: b + "rice-sys\" poweroff", ask: true }
    ]
    function run(it) {
        if (it.ask && armed !== it.key) { armed = it.key; Sfx.play("click"); disarm.restart(); return }
        Sfx.play("select"); armed = ""; bp.close()
        Quickshell.execDetached(["bash", "-c", "sleep 0.3; " + it.cmd])
    }
    Timer { id: disarm; interval: 3000; onTriggered: po.armed = "" }
    property string up: ""
    Process { running: true; command: ["bash", "-c", "cut -d. -f1 /proc/uptime"]
        stdout: StdioCollector { onStreamFinished: { const m = Math.floor(parseInt(text) / 60), h = Math.floor(m / 60), d = Math.floor(h / 24); po.up = d > 0 ? d + " " + Tr.t("d") + " " + (h % 24) + " " + Tr.t("h") : (h > 0 ? h + " " + Tr.t("h") + " " : "") + (m % 60) + " " + Tr.t("min") } } }
    Column { x: 6; y: 0
        Text { text: Tr.t("See you soon") ; color: po.bp.fg; font.family: Fonts.main; font.pixelSize: 19; font.weight: Font.Bold }
        Text { text: Tr.t("On for %1").replace("%1", po.up); color: po.bp.dim; font.family: Fonts.main; font.pixelSize: 12; opacity: po.up === "" ? 0 : 1 } }
    Repeater {
        model: po.items
        delegate: Rectangle {
            id: bt
            required property var modelData
            required property int index
            readonly property bool hot: po.armed === modelData.key
            readonly property bool red: modelData.key === "poweroff"
            readonly property bool low: index > 2
            readonly property real wide: Math.round((po.width - 8) * 0.57)
            x: low ? (index - 3) * (wide + 8) : index * ((po.width - 16) / 3 + 8)
            y: low ? 54 + 104 : 54
            width: low ? (index === 3 ? wide : po.width - 8 - wide) : (po.width - 16) / 3; height: low ? 72 : 96
            readonly property color tone: red ? Look.bad : po.bp.acc
            radius: Look.sq ? 0 : Look.rk * ((hot ? 20 : (pm.pressed ? 16 : (pm.containsMouse ? 40 : 28)))); clip: true
            color: hot ? Qt.rgba(tone.r * 0.62, tone.g * 0.62, tone.b * 0.62, 1) : (pm.containsMouse ? (red ? (Look.light ? "#ffd9d4" : "#5c2b28") : po.bp.cont) : po.bp.chip)
            Behavior on radius { NumberAnimation { duration: 300; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
            // they come in one after another
            property real p: 0
            Component.onCompleted: inA.start()
            SequentialAnimation { id: inA; PauseAnimation { duration: 120 + bt.index * 45 } NumberAnimation { target: bt; property: "p"; to: 1; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }
            opacity: Math.min(1, p * 1.5); scale: 0.7 + 0.3 * p
            // the time you have for the second click
            Rectangle { height: parent.height; radius: parent.radius; color: bt.tone; width: bt.hot ? Math.max(parent.radius * 2, parent.width * rest) : 0; visible: bt.hot; property real rest: 1
                NumberAnimation on rest { from: 1; to: 0; duration: 3000; running: bt.hot } }
            Column { visible: !bt.low; anchors.centerIn: parent; spacing: 7
                MIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 26; name: bt.modelData.icon; glyph: ""; color: bt.hot ? "#1b1b1b" : po.bp.fg }
                Text { width: bt.width - 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: bt.hot ? Tr.t("Sure?") : bt.modelData.label; color: bt.hot ? "#1b1b1b" : po.bp.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold } }
            Row { visible: bt.low; anchors.centerIn: parent; spacing: 8
                MIcon { anchors.verticalCenter: parent.verticalCenter; size: 24; name: bt.modelData.icon; glyph: ""; color: bt.hot ? "#1b1b1b" : (bt.red ? Look.bad : po.bp.fg) }
                Text { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, bt.width - 48); elide: Text.ElideRight; text: bt.hot ? Tr.t("Sure?") : bt.modelData.label; color: bt.hot ? "#1b1b1b" : (bt.red ? Look.bad : po.bp.fg); font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold } }
            MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: po.run(bt.modelData) }
        }
    }
}
