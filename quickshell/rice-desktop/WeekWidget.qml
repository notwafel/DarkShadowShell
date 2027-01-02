import QtQuick

// Desktop widget "Week" (V8.20): the seven days, today stretched into a pill of your color, a dot under a holiday, and the next
// holiday below
Item {
    id: wk
    property var pal: null
    property real bg: 1
    property bool running: true
    property var now: new Date()
    Timer { interval: 60000; running: wk.running; repeat: true; onTriggered: wk.now = new Date() }
    onRunningChanged: if (running) now = new Date()
    readonly property int today: (now.getDay() + 6) % 7
    readonly property var next: Holi.next(now, false)
    readonly property var here: Holi.on(now)
    function dayAt(i) { return new Date(now.getFullYear(), now.getMonth(), now.getDate() - today + i) }
    Card { anchors.fill: parent; k: wk.bg; pal: wk.pal }
    Row { id: rw; x: 14; y: 14; width: parent.width - 28; spacing: 6
        readonly property real small: 42
        readonly property real big: width - 6 * (small + 6)
        Repeater { model: 7
            delegate: Rectangle { id: dy; required property int index; readonly property bool cur: index === wk.today; readonly property date d: wk.dayAt(index); readonly property var hol: Holi.on(d)
                width: cur ? rw.big : rw.small; height: 66; radius: Look.sq ? 0 : Look.rk * (cur ? 26 : 21); color: cur ? (wk.pal ? wk.pal.primary : "white") : (wk.pal ? wk.pal.chip : "#333"); opacity: index < wk.today ? 0.6 : 1
                Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 300 } }
                readonly property color ink: cur ? (wk.pal ? wk.pal.inkOn : "black") : (index > 4 || hol ? (wk.pal ? wk.pal.primary : "white") : (wk.pal ? wk.pal.fg : "white"))
                Column { visible: !dy.cur; anchors.centerIn: parent; spacing: 0
                    T { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.week(false)[dy.index]; font.pixelSize: 10; color: wk.pal ? wk.pal.fg3 : "gray" }
                    T { anchors.horizontalCenter: parent.horizontalCenter; kind: "number"; text: dy.d.getDate(); font.pixelSize: 18; font.weight: Font.DemiBold; color: dy.ink } }
                Row { visible: dy.cur; anchors.centerIn: parent; spacing: 9
                    T { kind: "number"; anchors.verticalCenter: parent.verticalCenter; text: dy.d.getDate(); font.pixelSize: 36; font.weight: Font.Bold; color: dy.ink }
                    Column { anchors.verticalCenter: parent.verticalCenter; spacing: -1
                        T { text: Tr.day(dy.d.getDay()); font.pixelSize: 13; font.weight: Font.Bold; color: dy.ink }
                        T { text: Tr.month(dy.d.getMonth()); font.pixelSize: 11; color: dy.ink; opacity: 0.75 } } }
                Rectangle { visible: !!dy.hol && !dy.cur; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 9; width: 5; height: 5; radius: Look.sq ? 0 : Look.rk * 2.5; color: wk.pal ? wk.pal.tertiary : "white" } } } }
    Row { x: 20; y: 91; spacing: 7
        MIcon { anchors.verticalCenter: parent.verticalCenter; size: 15; name: "celebration"; glyph: String.fromCodePoint(0xF1056); color: wk.pal ? wk.pal.tertiary : "white" }
        T { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, wk.width - 60); elide: Text.ElideRight; font.pixelSize: 12; font.weight: Font.Medium; color: wk.pal ? wk.pal.fg2 : "white"
            text: wk.here ? wk.here[1] + "  ·  " + Tr.t("today") : (wk.next ? wk.next[1] + "  ·  " + Holi.inDays(Holi.days(wk.now, wk.next[0])) : "") } }
}
