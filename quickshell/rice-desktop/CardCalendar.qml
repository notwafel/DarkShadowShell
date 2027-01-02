import Quickshell
import QtQuick

// V8.10: the Date card of the bar: today (V10: CardToday.qml), the month (the wheel or the arrows turn it, today in your shape), the holidays that
// come, and the whole year. Nothing is asked online: the holidays are worked out here.
Item {
    id: ca
    property var bp: null
    property var now: new Date()
    property int off: 0                        // months away from now
    readonly property date shown: new Date(now.getFullYear(), now.getMonth() + off, 1)
    readonly property int yearShown: now.getFullYear() + yoff
    property int yoff: 0
    readonly property var ph: [tdy.implicitHeight, month.implicitHeight, hol.implicitHeight, year.implicitHeight, usg.implicitHeight]
    implicitHeight: ph[bp ? bp.tab : 0] || 260
    Timer { interval: 30000; running: true; repeat: true; onTriggered: ca.now = new Date() }
    function same(a, b) { return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate() }
    function weekNo(d) { const t = new Date(d.getFullYear(), d.getMonth(), d.getDate()); t.setDate(t.getDate() + 3 - (t.getDay() + 6) % 7); const w = new Date(t.getFullYear(), 0, 4); return 1 + Math.round(((t - w) / 86400000 - 3 + (w.getDay() + 6) % 7) / 7) }
    function holidays(y) { return Holi.of(y) }
    readonly property var here: holidays(shown.getFullYear())
    function holOn(d, list) { for (const h of list) if (same(h[0], d)) return h; return null }

    CardToday { id: tdy; bp: ca.bp; nth: 0; ca: ca }
    CardPage {
        id: month
        bp: ca.bp; nth: 1
        implicitHeight: 66 + 22 + 6 * 34; height: implicitHeight
        WheelHandler { onWheel: function(e) { ca.off += e.angleDelta.y < 0 ? 1 : -1 } }
        Item { width: parent.width; height: 58
            Item { id: dayBlob; width: 56; height: 56
                Blob { anchors.fill: parent; kind: Look.shape; color: ca.bp.cont }
                Text { anchors.centerIn: parent; text: ca.now.getDate(); color: ca.bp.inkCont; font.family: Fonts.numbers; font.pixelSize: 23; font.weight: Font.Bold } }
            Column { x: 68; anchors.verticalCenter: dayBlob.verticalCenter; spacing: 1
                Text { text: Tr.month(ca.shown.getMonth()) + (ca.shown.getFullYear() !== ca.now.getFullYear() ? " " + ca.shown.getFullYear() : ""); color: ca.bp.fg; font.family: Fonts.main; font.pixelSize: 19; font.weight: Font.Bold }
                Text { text: ca.off === 0 ? Tr.day(ca.now.getDay()) + "  ·  " + Tr.t("week") + " " + ca.weekNo(ca.now) : Tr.t("Back to today"); color: ca.off === 0 ? ca.bp.dim : ca.bp.acc; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium
                    MouseArea { anchors.fill: parent; anchors.margins: -5; enabled: ca.off !== 0; cursorShape: Qt.PointingHandCursor; onClicked: ca.off = 0 } } }
            Row { anchors.right: parent.right; anchors.verticalCenter: dayBlob.verticalCenter; spacing: 6
                Arrow { name: "chevron_left"; onHit: ca.off-- }
                Arrow { name: "chevron_right"; onHit: ca.off++ } }
        }
        Row { y: 66
            Repeater { model: Tr.week(false); Text { required property string modelData; required property int index; width: month.width / 7; horizontalAlignment: Text.AlignHCenter; text: modelData; color: index >= 5 ? ca.bp.acc : ca.bp.dim; font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.DemiBold } } }
        Grid {
            y: 88; columns: 7
            readonly property int lead: (ca.shown.getDay() + 6) % 7
            Repeater {
                model: 42
                delegate: Item {
                    id: dc
                    required property int index
                    readonly property date d: new Date(ca.shown.getFullYear(), ca.shown.getMonth(), index - parent.lead + 1)
                    readonly property bool mine: d.getMonth() === ca.shown.getMonth()
                    readonly property bool today: ca.same(d, ca.now)
                    readonly property var h: mine ? ca.holOn(d, ca.here) : null
                    width: month.width / 7; height: 34
                    Blob { visible: dc.today; anchors.centerIn: parent; width: 34; height: 34; kind: Look.shape; color: ca.bp.acc }
                    Rectangle { visible: !dc.today && dcm.containsMouse && dc.mine; anchors.centerIn: parent; width: 30; height: 30; radius: Look.sq ? 0 : Look.rk * 15; color: ca.bp.chip }
                    Text { anchors.centerIn: parent; text: dc.d.getDate(); color: dc.today ? ca.bp.ink : (dc.h && dc.h[2] ? Look.bad : (dc.index % 7 === 6 ? ca.bp.acc : ca.bp.fg)); opacity: dc.mine || dc.today ? 1 : 0.28
                        font.family: Fonts.numbers; font.pixelSize: 13; font.weight: dc.today ? Font.Bold : Font.Medium }
                    Rectangle { visible: !!dc.h && !dc.today; anchors.horizontalCenter: parent.horizontalCenter; y: 28; width: 4; height: 4; radius: 2; color: dc.h && dc.h[2] ? Look.bad : ca.bp.acc }
                    MouseArea { id: dcm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
                    ToolTipLite { text: dc.h ? dc.h[1] : ""; show: dcm.containsMouse && !!dc.h; pal: ca.bp.pal }
                }
            }
        }
    }
    CardPage {
        id: hol
        bp: ca.bp; nth: 2
        readonly property var list: {
            const t = new Date(ca.now.getFullYear(), ca.now.getMonth(), ca.now.getDate())
            return ca.holidays(t.getFullYear()).concat(ca.holidays(t.getFullYear() + 1)).filter(function(h) { return h[0] >= t }).sort(function(a, b) { return a[0] - b[0] }).slice(0, 6)
        }
        implicitHeight: 6 * 50 - 6; height: implicitHeight
        Column { width: parent.width; spacing: 6
            Repeater {
                model: hol.list
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property int away: Math.round((modelData[0] - new Date(ca.now.getFullYear(), ca.now.getMonth(), ca.now.getDate())) / 86400000)
                    width: parent.width; height: 44; radius: Look.sq ? 0 : Look.rk * 22; color: index === 0 ? ca.bp.cont : ca.bp.chip
                    Rectangle { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: Look.sq ? 0 : Look.rk * 16; color: modelData[2] ? ca.bp.acc : "transparent"; border.width: modelData[2] ? 0 : 1.5; border.color: ca.bp.acc
                        Text { anchors.centerIn: parent; text: modelData[0].getDate(); color: modelData[2] ? ca.bp.ink : ca.bp.acc; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.Bold } }
                    Column { x: 48; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 140
                        Text { width: parent.width; elide: Text.ElideRight; text: modelData[1]; color: ca.bp.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold }
                        Text { text: Tr.day(modelData[0].getDay()) + ", " + modelData[0].getDate() + " " + Tr.month(modelData[0].getMonth(), true); color: ca.bp.dim; font.family: Fonts.main; font.pixelSize: 11 } }
                    Text { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: parent.away === 0 ? Tr.t("Today") : (parent.away === 1 ? Tr.t("Tomorrow") : Tr.t("in") + " " + parent.away + " " + Tr.t("days")); color: index === 0 ? ca.bp.inkCont : ca.bp.dim; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium }
                }
            }
        }
    }
    CardPage {
        id: year
        bp: ca.bp; nth: 3
        implicitHeight: 44 + 4 * 76; height: implicitHeight
        WheelHandler { onWheel: function(e) { ca.yoff += e.angleDelta.y < 0 ? 1 : -1 } }
        Text { y: 4; text: ca.yearShown; color: ca.bp.fg; font.family: Fonts.numbers; font.pixelSize: 21; font.weight: Font.Bold }
        Row { anchors.right: parent.right; spacing: 6
            Arrow { name: "chevron_left"; onHit: ca.yoff-- }
            Arrow { name: "chevron_right"; onHit: ca.yoff++ } }
        Grid { y: 44; columns: 3; columnSpacing: 8; rowSpacing: 6
            Repeater {
                model: 12
                delegate: Rectangle {
                    id: mo
                    required property int index
                    readonly property bool now: ca.yoff === 0 && index === ca.now.getMonth()
                    width: (year.width - 16) / 3; height: 70; radius: Look.sq ? 0 : Look.rk * 18; color: mm.containsMouse ? ca.bp.cont : (now ? ca.bp.cont : ca.bp.chip)
                    Behavior on color { ColorAnimation { duration: 160 } }
                    Text { x: 10; y: 5; text: Tr.month(mo.index); color: mo.now ? ca.bp.acc : ca.bp.fg; font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.DemiBold }
                    // the days as dots; one canvas a month
                    Canvas {
                        x: 10; y: 23; width: parent.width - 20; height: 42
                        readonly property string key: ca.yearShown + " " + ca.now.getDate() + " " + ca.bp.acc + ca.bp.dim + mo.now
                        onKeyChanged: requestPaint()
                        onPaint: {
                            const c = getContext("2d"); c.reset()
                            const y = ca.yearShown, lead = (new Date(y, mo.index, 1).getDay() + 6) % 7, n = new Date(y, mo.index + 1, 0).getDate()
                            const cw = width / 7, rh = height / 6
                            for (let d = 1; d <= n; d++) {
                                const i = lead + d - 1, x = (i % 7 + 0.5) * cw, yy = (Math.floor(i / 7) + 0.5) * rh, t = mo.now && d === ca.now.getDate()
                                c.fillStyle = t ? ca.bp.acc : Qt.rgba(ca.bp.fg.r, ca.bp.fg.g, ca.bp.fg.b, mo.now && d < ca.now.getDate() ? 0.2 : (i % 7 >= 5 ? 0.38 : 0.6))
                                c.beginPath(); c.arc(x, yy, t ? 3.4 : 1.9, 0, Math.PI * 2); c.fill()
                            }
                        }
                    }
                    MouseArea { id: mm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { ca.off = (ca.yearShown - ca.now.getFullYear()) * 12 + mo.index - ca.now.getMonth(); ca.bp.setTab(1) } }
                }
            }
        }
    }
    // V9.1.6: which apps took your time today
    CardUsage { id: usg; bp: ca.bp; nth: 4; live: on && !!ca.bp && ca.bp.open }
    component Arrow: Rectangle {
        id: ar
        property string name: ""
        signal hit()
        width: 34; height: 34; radius: Look.sq ? 0 : Look.rk * (am.pressed ? 10 : 17); color: am.containsMouse ? ca.bp.cont : ca.bp.chip
        Behavior on radius { NumberAnimation { duration: 180 } }
        MIcon { anchors.centerIn: parent; size: 18; name: ar.name; glyph: ""; color: ca.bp.fg }
        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ar.hit() }
    }
}
