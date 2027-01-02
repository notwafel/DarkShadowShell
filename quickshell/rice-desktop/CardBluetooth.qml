import QtQuick

// V8.20: the Bluetooth card of the bar: what is connected, big, with its battery in a ring; your devices; and the search, with
// waves that run out from the middle while it listens (BtSvc.qml does the work).
Item {
    id: bl
    property var bp: null
    readonly property var ph: [mine.implicitHeight, near.implicitHeight]
    implicitHeight: ph[bp ? bp.tab : 0] || 240
    Component.onCompleted: { BtSvc.users++; BtSvc.msg = "" }
    Component.onDestruction: BtSvc.users = Math.max(0, BtSvc.users - 1)
    readonly property var now: BtSvc.now
    readonly property int batt: now && !isNaN(now.batt) ? now.batt : -1
    readonly property var rest: BtSvc.mine.filter(function(n) { return !bl.now || n.mac !== bl.now.mac })
    function sub(n) { return BtSvc.busyFor === n.mac ? Tr.t("Connecting…") : (n.active ? Tr.t("Connected") + (isNaN(n.batt) ? "" : "  ·  " + n.batt + "%") : (n.paired ? Tr.t("Paired") : Tr.t("Tap to pair"))) }

    CardPage {
        id: mine
        bp: bl.bp; nth: 0
        implicitHeight: hero.height + (ls.visible ? ls.implicitHeight + 10 : 0) + erH; height: implicitHeight
        readonly property real erH: er.visible ? er.implicitHeight + 10 : 0
        Rectangle {
            id: hero
            width: parent.width; height: BtSvc.radio && bl.now ? 116 : 76; radius: Look.sq ? 0 : Look.rk * 30; color: bl.now && BtSvc.radio ? bl.bp.cont : bl.bp.chip
            Behavior on height { NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } } Behavior on color { ColorAnimation { duration: 220 } }
            readonly property bool big: BtSvc.radio && !!bl.now
            Item { id: hi; x: hero.big ? 14 : 12; anchors.verticalCenter: parent.verticalCenter; width: hero.big ? 88 : 52; height: width
                Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
                WavyArc { visible: hero.big && bl.batt >= 0; anchors.fill: parent; value: bl.batt / 100; moving: bl.bp.open && mine.on; thick: 4; color: bl.batt <= 15 ? Look.bad : bl.bp.acc; track: Look.veil(0.12) }
                Blob { anchors.centerIn: parent; width: parent.width * (hero.big && bl.batt >= 0 ? 0.74 : 1); height: width; kind: BtSvc.radio ? Look.shape : "circle"; color: BtSvc.radio ? bl.bp.acc : bl.bp.cont; SlowSpin { turn: 360; period: 26000; running: hero.big && bl.bp.open && mine.on } }
                MIcon { anchors.centerIn: parent; size: hero.big ? 30 : 24; name: hero.big ? BtSvc.iconOf(bl.now)[0] : (BtSvc.radio ? "bluetooth" : "bluetooth_disabled"); glyph: ""; color: BtSvc.radio ? bl.bp.ink : bl.bp.inkCont } }
            Column { anchors.left: hi.right; anchors.leftMargin: 14; anchors.right: sw.left; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                Text { width: parent.width; elide: Text.ElideRight; text: hero.big ? bl.now.name : "Bluetooth"; color: hero.big ? bl.bp.inkCont : bl.bp.fg; font.family: Fonts.main; font.pixelSize: 17; font.weight: Font.Bold }
                Text { width: parent.width; elide: Text.ElideRight; text: hero.big ? bl.sub(bl.now) : (BtSvc.radio ? Tr.t("Nothing connected") : Tr.t("Off")); color: bl.bp.dim; font.family: Fonts.main; font.pixelSize: 12 }
                Item { visible: hero.big; width: 1; height: 5 }
                Rectangle { visible: hero.big; width: dt.implicitWidth + 28; height: 30; radius: Look.sq ? 0 : Look.rk * 15; color: dm.containsMouse ? bl.bp.acc : Look.veil(0.1); Behavior on color { ColorAnimation { duration: 150 } }
                    Text { id: dt; anchors.centerIn: parent; text: Tr.t("Disconnect"); color: dm.containsMouse ? bl.bp.ink : bl.bp.inkCont; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold }
                    MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); BtSvc.drop(bl.now) } } } }
            CardSwitch { id: sw; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; bp: bl.bp; on: BtSvc.radio; onFlipped: BtSvc.power(!BtSvc.radio) }
        }
        CardList { id: ls; y: hero.height + 10 + mine.erH; width: parent.width; bp: bl.bp; maxH: 342 - hero.height - mine.erH; visible: BtSvc.radio
            Repeater { model: bl.rest
                delegate: CardRow { required property var modelData; required property int index; bp: bl.bp; nth: index; icon: BtSvc.iconOf(modelData)[0]; name: modelData.name; sub: bl.sub(modelData); chosen: modelData.active; busy: BtSvc.busyFor === modelData.mac
                    acts: [[modelData.active ? "link_off" : "delete", "drop", true]]; onHit: BtSvc.pick(modelData); onAct: BtSvc.drop(modelData) } }
            CardRow { bp: bl.bp; nth: bl.rest.length; icon: "add"; name: Tr.t("Connect a new device"); onHit: bl.bp.setTab(1) }
        }
        Text { id: er; visible: BtSvc.msg !== ""; x: 8; y: hero.height + 8; width: parent.width - 16; wrapMode: Text.WordWrap; text: BtSvc.msg; color: Look.bad; font.family: Fonts.main; font.pixelSize: 12 }
    }
    CardPage {
        id: near
        bp: bl.bp; nth: 1
        implicitHeight: 118 + (nl.visible ? nl.implicitHeight + 8 : 28); height: implicitHeight
        property real wave: 0
        NumberAnimation on wave { from: 0; to: 1; duration: 2700; loops: Animation.Infinite; running: BtSvc.scanning && near.on && bl.bp.open }
        onOnChanged: if (on && BtSvc.radio) BtSvc.scan()
        Item { width: parent.width; height: 112
            // the waves
            Repeater { model: 3
                delegate: Rectangle { required property int index; anchors.centerIn: parent; readonly property real p: (near.wave + index / 3) % 1; width: 56 + 150 * p; height: width; radius: Look.sq ? 0 : Look.rk * width / 2; color: "transparent"; border.width: 2; border.color: bl.bp.acc; opacity: BtSvc.scanning ? (1 - p) * 0.6 : 0; clip: true
                    transform: Scale { origin.x: width / 2; origin.y: height / 2; yScale: 0.52 } } }
            Blob { id: nb; anchors.centerIn: parent; width: 62; height: 62; kind: Look.shape; color: BtSvc.scanning ? bl.bp.acc : bl.bp.cont; Behavior on color { ColorAnimation { duration: 260 } } SlowSpin { turn: 360; period: BtSvc.scanning ? 6000 : 40000; running: near.on && bl.bp.open } }
            MIcon { anchors.centerIn: nb; size: 26; name: BtSvc.scanning ? "bluetooth_searching" : "refresh"; glyph: ""; color: BtSvc.scanning ? bl.bp.ink : bl.bp.inkCont }
            MouseArea { anchors.fill: nb; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); if (!BtSvc.radio) BtSvc.power(true); else BtSvc.scan() } } }
        Text { visible: !nl.visible; y: 116; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: !BtSvc.radio ? Tr.t("Bluetooth is off") : (BtSvc.scanning ? Tr.t("Looking for devices…") : Tr.t("Nothing new nearby. Press to search again")); color: bl.bp.dim; font.family: Fonts.main; font.pixelSize: 13 }
        CardList { id: nl; y: 118; width: parent.width; bp: bl.bp; maxH: 212; visible: BtSvc.near.length > 0
            Repeater { model: BtSvc.near
                delegate: CardRow { required property var modelData; required property int index; bp: bl.bp; nth: index; icon: BtSvc.iconOf(modelData)[0]; name: modelData.name; sub: bl.sub(modelData); busy: BtSvc.busyFor === modelData.mac; onHit: BtSvc.pick(modelData) } } }
    }
}
