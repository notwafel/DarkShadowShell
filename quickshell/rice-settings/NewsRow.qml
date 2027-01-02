import QtQuick

// V8.30: one line of what is new: an icon for it, its bold beginning as the title, the rest under it. Long ones show two lines
// and open with a click. They come in one after another.
Rectangle {
    id: nr
    property string line: ""               // "**Title.** the rest", as in the CHANGELOG
    property int nth: 0
    property bool open: false
    readonly property var cut: { const m = /^\s*\*\*(.+?)\*\*[.:]?\s*([\s\S]*)$/.exec(line) || /^([^.:]{4,70})[.:]\s+([\s\S]*)$/.exec(line); return m ? [m[1].replace(/[.:]$/, ""), m[2]] : [line, ""] }
    readonly property string head: cut[0].replace(/\*\*|`/g, "")
    readonly property string body: { const b = cut[1].replace(/\*\*|`/g, "").replace(/^[,:;.]\s*/, ""); return b.charAt(0).toUpperCase() + b.slice(1) }
    width: parent ? parent.width : 400
    height: Math.max(64, tx.implicitHeight + 26)
    radius: M3.sq ? 0 : M3.rk * (nm.pressed ? 14 : M3.rM + 6)
    color: nm.containsMouse ? M3.cardHi : M3.card
    Behavior on color { ColorAnimation { duration: 140 } }
    Behavior on radius { NumberAnimation { duration: 200 } }
    Behavior on height { enabled: nr.p === 1; NumberAnimation { duration: 280; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
    property real p: 0
    Component.onCompleted: inA.start()
    SequentialAnimation { id: inA; PauseAnimation { duration: Math.min(10, nr.nth) * 55 } NumberAnimation { target: nr; property: "p"; to: 1; duration: 460; easing.type: Easing.OutCubic } }
    opacity: p; transform: Translate { x: (1 - nr.p) * 30 }
    Rectangle { x: 13; y: 12; width: 40; height: 40; radius: M3.sq ? 0 : M3.rk * 20; color: M3.secondaryContainer
        Icon { anchors.centerIn: parent; size: 19; glyph: "\uf005"; color: M3.inkSecondaryC; name: /^fixed|^bug/i.test(nr.head) ? "build" : /^removed|^gone/i.test(nr.head) ? "delete_sweep" : /update/i.test(nr.head) ? "system_update_alt" : Symbols.of(nr.head) || Symbols.of(nr.body) || "auto_awesome" } }
    Column { id: tx; x: 68; width: parent.width - 68 - 40; anchors.verticalCenter: parent.verticalCenter; spacing: 2
        T { width: parent.width; wrapMode: Text.WordWrap; text: nr.head; font.pixelSize: 14; font.weight: Font.DemiBold }
        T { id: bt; visible: nr.body !== ""; width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: nr.open ? 40 : 2; elide: Text.ElideRight; text: nr.body; font.pixelSize: 12; color: M3.inkDim; lineHeight: 1.1 } }
    Icon { visible: bt.truncated || nr.open; anchors.right: parent.right; anchors.rightMargin: 14; y: 22; name: "expand_more"; glyph: "\uf078"; size: 18; color: M3.inkDim; rotation: nr.open ? 180 : 0; Behavior on rotation { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } }
    MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; cursorShape: bt.truncated || nr.open ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (bt.truncated || nr.open) { Sfx.play("click"); nr.open = !nr.open } }
}
