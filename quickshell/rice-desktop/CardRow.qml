import QtQuick

// V8.20: one line of a list in the cards of the bar: an icon in a circle, a name with a line under it, and up to two buttons
// (acts: [icon, key, red]). chosen: it takes your color. It rises in, one after another (nth).
Item {
    id: r
    property var bp: null
    property string icon: ""
    property string name: ""
    property string sub: ""
    property bool chosen: false
    property bool busy: false
    property var acts: []
    property int nth: 0
    property real extra: 0                    // room below, for something that opens under the line
    default property alias more: box.data
    signal hit()
    signal act(string key)
    width: parent ? parent.width : 300; height: 56 + extra
    Behavior on height { NumberAnimation { duration: Look.ms(300); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    property real p: 0
    Component.onCompleted: inA.start()
    SequentialAnimation { id: inA; PauseAnimation { duration: Math.min(r.nth, 8) * 35 } NumberAnimation { target: r; property: "p"; to: 1; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.decel } }
    opacity: p; transform: Translate { y: (1 - r.p) * 18 }
    Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * (rm.pressed ? 18 : (r.chosen ? 22 : 28)); color: r.chosen ? r.bp.cont : (rm.containsMouse ? Qt.lighter(r.bp.chip, 1.25) : r.bp.chip); clip: true
        Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } } }
    MouseArea { id: rm; width: parent.width; height: 56; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); r.hit() } }
    Item { x: 8; y: 8; width: 40; height: 40
        Blob { anchors.fill: parent; kind: r.chosen || r.busy ? Look.shape : "circle"; color: r.chosen ? r.bp.acc : r.bp.cont
            RotationAnimator on rotation { from: 0; to: 360; duration: 1500; loops: Animation.Infinite; running: r.busy && r.visible } }
        MIcon { anchors.centerIn: parent; size: 20; name: r.icon; glyph: ""; color: r.chosen ? r.bp.ink : r.bp.inkCont } }
    Column { x: 60; width: parent.width - x - 12 - ar.width; y: (56 - height) / 2
        Text { width: parent.width; elide: Text.ElideRight; text: r.name; color: r.chosen ? r.bp.inkCont : r.bp.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
        Text { visible: text !== ""; width: parent.width; elide: Text.ElideRight; text: r.sub; color: r.busy ? r.bp.acc : r.bp.dim; font.family: Fonts.main; font.pixelSize: 11 } }
    Row { id: ar; anchors.right: parent.right; anchors.rightMargin: 8; y: 10; spacing: 4
        Repeater { model: r.acts
            delegate: Rectangle { required property var modelData; width: 36; height: 36; radius: Look.sq ? 0 : Look.rk * 18; color: am.containsMouse ? (modelData[2] ? Qt.rgba(1, 0.45, 0.42, 0.24) : Look.veil(0.1)) : "transparent"
                visible: rm.containsMouse || am.containsMouse || r.chosen || modelData[3] === true
                Behavior on color { ColorAnimation { duration: 140 } }
                MIcon { anchors.centerIn: parent; size: 18; name: modelData[0]; glyph: ""; color: am.containsMouse && modelData[2] ? Look.bad : r.bp.dim }
                MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); r.act(modelData[1]) } } } } }
    Item { id: box; y: 56; width: parent.width; height: r.extra; clip: true }
}
