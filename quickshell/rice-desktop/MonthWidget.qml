import QtQuick

// Desktop widget "Month" (V9.2.4): this month on a card, today filled, the holidays with a ring round them. The arrows turn it, a click on
// its name brings today back; it goes back by itself after a minute.
Item {
    id: mw
    property var pal: null
    property real bg: 1
    property bool running: true
    property date now: new Date()
    property int off: 0
    Timer { interval: 60000; running: mw.running; repeat: true; onTriggered: { mw.now = new Date(); mw.off = 0 } }
    onRunningChanged: if (running) now = new Date()
    readonly property date shown: new Date(now.getFullYear(), now.getMonth() + off, 1)
    readonly property int rows: Math.ceil((lead + new Date(shown.getFullYear(), shown.getMonth() + 1, 0).getDate()) / 7)
    readonly property int wantH: 82 + 35 * rows + 18
    readonly property int lead: (shown.getDay() + 6) % 7
    readonly property color fg: pal ? pal.fg : "white"
    readonly property color acc: pal ? pal.primary : "#9ec9bd"
    readonly property color warm: pal && pal.light ? "#BA1A1A" : "#FFB4AB"
    Card { anchors.fill: parent; k: mw.bg; pal: mw.pal }
    T { x: 24; y: 18; text: Tr.month(mw.shown.getMonth()); font.pixelSize: 21; font.weight: Font.Bold; color: mw.fg
        MouseArea { anchors.fill: parent; anchors.margins: -6; enabled: mw.off !== 0; cursorShape: Qt.PointingHandCursor; onClicked: mw.off = 0 } }
    Row {
        anchors.right: parent.right; anchors.rightMargin: 16; y: 16; spacing: 2
        T { anchors.verticalCenter: parent.verticalCenter; kind: "number"; rightPadding: 6; text: mw.shown.getFullYear(); font.pixelSize: 15; font.weight: Font.Bold; color: mw.pal ? mw.pal.fg3 : "gray" }
        Repeater { model: ["chevron_left", "chevron_right"]
            delegate: Rectangle { id: ar; required property string modelData; required property int index; width: 30; height: 30; radius: Look.sq ? 0 : Look.rk * 15; color: arm.containsMouse ? (mw.pal ? mw.pal.chipHover : "#444") : "transparent"
                MIcon { anchors.centerIn: parent; size: 18; name: ar.modelData; glyph: String.fromCodePoint(ar.index ? 0xF0142 : 0xF0141); color: mw.fg }
                MouseArea { id: arm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: mw.off += ar.index ? 1 : -1 } } }
    }
    Row { x: 16; y: 58; Repeater { model: Tr.week(false); T { required property string modelData; required property int index; width: (mw.width - 32) / 7; horizontalAlignment: Text.AlignHCenter; text: modelData; font.pixelSize: 11; font.weight: Font.Bold; color: index === 6 ? mw.acc : (mw.pal ? mw.pal.fg3 : "gray") } } }
    Grid {
        x: 16; y: 82; columns: 7
        Repeater {
            model: mw.rows * 7
            delegate: Item {
                id: dc
                required property int index
                readonly property date d: new Date(mw.shown.getFullYear(), mw.shown.getMonth(), index - mw.lead + 1)
                readonly property bool mine: d.getMonth() === mw.shown.getMonth()
                readonly property bool today: mine && mw.off === 0 && d.getDate() === mw.now.getDate()
                readonly property var hol: mine ? Holi.on(d) : null
                width: (mw.width - 32) / 7; height: 35
                Blob { visible: dc.today; anchors.centerIn: parent; width: 34; height: 34; kind: Look.shape; color: mw.acc }
                Rectangle { visible: !!dc.hol && !dc.today; anchors.centerIn: parent; width: 32; height: 32; radius: Look.sq ? 0 : Look.rk * 16; color: "transparent"; border.width: 1.5; border.color: dc.hol && dc.hol[2] ? mw.warm : mw.acc }
                T { visible: dc.mine; kind: "number"; anchors.centerIn: parent; text: dc.d.getDate(); font.pixelSize: 14; font.weight: dc.today ? Font.Bold : Font.Medium
                    color: dc.today ? (mw.pal ? mw.pal.inkOn : "black") : dc.hol && dc.hol[2] ? mw.warm : dc.index % 7 === 6 ? mw.acc : mw.fg }
            }
        }
    }
}
