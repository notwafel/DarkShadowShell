import QtQuick

// One kind of what moves over your wallpaper (Settings > Wallpaper): it is there, small, over a piece of your own wallpaper, and
// moves while the pointer is on it. The same drawing as on the desktop (Sky.qml).
Rectangle {
    id: st
    property string kind: "off"
    property string name: ""
    property string sym: ""
    property string pic: ""
    property bool on: false
    property real amount: 0.6
    signal picked()
    height: 136; radius: M3.sq ? 0 : M3.rk * (ma.pressed ? M3.rS : M3.rM)
    color: on ? M3.secondaryContainer : (ma.containsMouse ? M3.cardHi : M3.card)
    Behavior on color { ColorAnimation { duration: M3.d(200) } }
    Behavior on radius { NumberAnimation { duration: M3.d(160) } }
    // the moment each one looks like itself
    readonly property real rest: ({ stars: 77.05, storm: 41.4 })[kind] || 103.2
    Item {
        id: stage
        x: 6; y: 6; width: parent.width - 12; height: 90
        RoundImage { anchors.fill: parent; cornerRadius: M3.sq ? 0 : 12; res: 480; fallback: ""; source: st.pic; opacity: st.kind === "off" ? 0.55 : 1 }
        // (dark enough to see white on a white wallpaper)
        Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * 12; color: Qt.rgba(0, 0, 0, st.kind === "off" ? 0.15 : 0.34) }
        Loader { anchors.fill: parent; anchors.margins: 3; active: st.kind !== "off"
            sourceComponent: Sky { id: sky; clip: true; kind: st.kind; low: true; near: ({ fireflies: 0.7, fireworks: 0.8, snow: 0.2, petals: 0.28 })[st.kind] || 0.4; t: st.rest; amount: st.amount; glow: M3.primary; dpr: 2; running: ma.containsMouse && Prefs.plays } }
        Icon { visible: st.kind === "off"; anchors.centerIn: parent; name: st.sym; glyph: ""; size: 26; color: "white" }
    }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter; y: 106; spacing: 6
        Icon { anchors.verticalCenter: parent.verticalCenter; name: st.on ? "check" : st.sym; glyph: ""; size: 15; color: st.on ? M3.inkSecondaryC : M3.inkDim }
        T { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, st.width - 34); elide: Text.ElideRight; text: st.name; font.pixelSize: 12; font.weight: st.on ? Font.DemiBold : Font.Normal; color: st.on ? M3.inkSecondaryC : M3.ink }
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); st.picked() } }
}
