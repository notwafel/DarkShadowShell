import Quickshell
import Quickshell.Io
import QtQuick

// V9.1.6: the Screen time page of the Date card: today in one number, the hours of the day as a row of drops, and the apps that
// took the most. (All of it, the week and the limits: Settings > System > Screen time.)
CardPage {
    id: pg
    property bool live: false
    implicitHeight: 338; height: implicitHeight
    property int before: -1                       // yesterday until this hour, seconds
    readonly property var best: Object.keys(Usage.apps).map(function(k) { return [k, Usage.apps[k]] }).sort(function(a, b) { return b[1] - a[1] }).slice(0, 4)
    readonly property int hour: { Usage.total; return new Date().getHours() }
    onLiveChanged: if (live) { Usage.step(); if (!weekP.running) weekP.running = true }
    Component.onCompleted: if (live) { Usage.step(); weekP.running = true }
    Timer { interval: 10000; repeat: true; running: pg.live && Usage.on; onTriggered: Usage.step() }
    Process {
        id: weekP
        command: [Quickshell.env("HOME") + "/.local/bin/rice-usage", "state", "2"]
        stdout: StdioCollector { onStreamFinished: { try {
            const y = JSON.parse(text).days[0], h = new Date().getHours()
            pg.before = y.total > 0 ? y.hours.slice(0, h).reduce(function(a, b) { return a + b }, 0) + y.hours[h] * new Date().getMinutes() / 60 : -1
        } catch (e) { } } }
    }

    // ---------- not on yet ----------
    Column {
        visible: !Usage.on; anchors.centerIn: parent; width: parent.width - 30; spacing: 13
        Item { anchors.horizontalCenter: parent.horizontalCenter; width: 86; height: 86
            Blob { anchors.fill: parent; kind: Look.shape; color: pg.bp.cont; SlowSpin { turn: 360; period: 40000; running: pg.live && !Usage.on } }
            MIcon { anchors.centerIn: parent; size: 36; name: "timelapse"; glyph: ""; color: pg.bp.inkCont } }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Tr.t("Which apps take your time?"); color: pg.bp.fg; font.family: Fonts.main; font.pixelSize: 18; font.weight: Font.Bold; wrapMode: Text.WordWrap }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Tr.t("Only the names of the apps are counted, and it never leaves this computer."); color: pg.bp.dim; font.family: Fonts.main; font.pixelSize: 12; wrapMode: Text.WordWrap }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: onTx.implicitWidth + 48; height: 42; radius: Look.sq ? 0 : Look.rk * (onM.pressed ? 12 : 21); color: pg.bp.acc; Behavior on radius { NumberAnimation { duration: 160 } }
            Text { id: onTx; anchors.centerIn: parent; text: Tr.t("Turn on"); color: pg.bp.ink; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
            MouseArea { id: onM; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("switch-on"); Usage.turn(true) } } }
    }

    // ---------- today ----------
    Item {
        visible: Usage.on; anchors.fill: parent
        Text { id: big; y: -4; text: Usage.dur(Usage.total); color: pg.bp.fg; font.family: Fonts.numbers; font.pixelSize: 34; font.weight: Font.Bold }
        Text {
            y: 40; width: parent.width - 50; elide: Text.ElideRight; color: pg.bp.dim; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium
            readonly property int d: Math.round((Usage.total - pg.before) / 60)
            text: pg.before < 0 || Math.abs(d) < 5 ? Tr.t("Today") : (d < 0 ? Tr.t("%1 less than yesterday at this time") : Tr.t("%1 more than yesterday at this time")).replace("%1", Usage.dur(Math.abs(d) * 60))
        }
        Rectangle { anchors.right: parent.right; y: 4; width: 40; height: 40; radius: Look.sq ? 0 : Look.rk * (gm.pressed ? 12 : 20); color: gm.containsMouse ? pg.bp.cont : pg.bp.chip; Behavior on radius { NumberAnimation { duration: 160 } }
            MIcon { anchors.centerIn: parent; size: 19; name: "monitoring"; glyph: ""; color: pg.bp.fg }
            MouseArea { id: gm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-settings", "45"]); pg.bp.close() } } }

        // the day: a drop an hour, as high as the time you were here; the hour you are in glows
        Item {
            id: strip
            y: 66; width: parent.width; height: 74
            Repeater { model: 24
                Item { id: hr; required property int index
                    readonly property real v: Math.min(1, (Usage.hours[index] || 0) / 3600)
                    readonly property bool cur: index === pg.hour
                    x: index * strip.width / 24; width: strip.width / 24; height: 58
                    Rectangle { x: 2; width: parent.width - 4; radius: Look.sq ? 0 : Look.rk * width / 2; anchors.bottom: parent.bottom; height: 58; color: pg.bp.chip; opacity: hr.index <= pg.hour ? 1 : 0.45 }
                    Rectangle { x: 2; width: parent.width - 4; radius: Look.sq ? 0 : Look.rk * width / 2; anchors.bottom: parent.bottom; visible: hr.v > 0; color: hr.cur ? pg.bp.acc : Qt.tint(pg.bp.cont, Qt.rgba(pg.bp.acc.r, pg.bp.acc.g, pg.bp.acc.b, 0.45))
                        height: pg.live ? Math.max(width, 58 * hr.v) : width; Behavior on height { NumberAnimation { duration: Look.ms(520 + hr.index * 14); easing.type: Easing.OutBack; easing.overshoot: 0.9 * Look.give } } }
                    MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }
                    ToolTipLite { show: hm.containsMouse && hr.v > 0; pal: pg.bp.pal; text: hr.index + ":00  ·  " + Usage.dur(Usage.hours[hr.index] || 0); y: -26 } } }
            Repeater { model: [0, 6, 12, 18]; Text { required property int modelData; x: modelData * strip.width / 24 + 2; y: 61; text: modelData; color: pg.bp.dim; font.family: Fonts.numbers; font.pixelSize: 10; font.weight: Font.DemiBold } }
        }
        Column {
            y: 152; width: parent.width; spacing: 5
            Repeater {
                model: pg.best
                delegate: Rectangle {
                    id: ar
                    required property var modelData
                    readonly property int lim: Number(Usage.limits[modelData[0]] || 0) * 60
                    readonly property bool over: lim > 0 && modelData[1] >= lim
                    width: parent.width; height: 42; radius: Look.sq ? 0 : Look.rk * 21; color: pg.bp.chip; clip: true
                    // against the app you used the most, or against its limit
                    Rectangle { height: parent.height; radius: parent.radius; color: ar.over ? Look.bad : pg.bp.acc; opacity: 0.2
                        width: Math.max(parent.height, parent.width * Math.min(1, ar.modelData[1] / (ar.lim > 0 ? ar.lim : Math.max(1, pg.best[0][1])))); Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } } }
                    AppIcon { x: 9; anchors.verticalCenter: parent.verticalCenter; size: 25; name: Usage.iconOf(ar.modelData[0]) }
                    Text { x: 44; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - tt.width - 26; elide: Text.ElideRight; text: Usage.nameOf(ar.modelData[0]); color: pg.bp.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold }
                    Text { id: tt; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; color: ar.over ? Look.bad : pg.bp.dim; font.family: Fonts.numbers; font.pixelSize: 12; font.weight: Font.DemiBold
                        text: Usage.dur(ar.modelData[1]) + (ar.lim > 0 ? " / " + Usage.dur(ar.lim) : "") }
                }
            }
            Text { visible: pg.best.length === 0; width: parent.width; height: 90; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; text: Tr.t("It counts from now on"); color: pg.bp.dim; font.family: Fonts.main; font.pixelSize: 13 }
        }
    }
}
