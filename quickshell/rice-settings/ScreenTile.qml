import QtQuick

// One of your screens (or all of them), as a small monitor with the wallpaper it shows: the next wallpaper you click goes there
// (Settings > Wallpaper, with two screens or more).
Rectangle {
    id: sc
    property string name: ""
    property string what: ""
    property var pics: []                   // one, or two for "all": they stand behind each other
    property bool on: false
    signal picked()
    width: 178; height: 142; radius: M3.sq ? 0 : M3.rk * (ma.pressed ? M3.rS : M3.rL)
    color: on ? M3.secondaryContainer : (ma.containsMouse ? M3.cardHi : M3.card)
    border.width: on ? 2 : 0; border.color: M3.primary
    Behavior on color { ColorAnimation { duration: M3.d(200) } }
    Behavior on radius { NumberAnimation { duration: M3.d(160) } }
    component Moni: Item {
        id: mo
        property string pic: ""
        width: 104; height: 72
        Rectangle { width: 104; height: 61; radius: M3.sq ? 0 : M3.rk * 9; color: "#101114"; border.width: 1; border.color: M3.veil(0.14)
            RoundImage { anchors.fill: parent; anchors.margins: 4; cornerRadius: M3.sq ? 0 : 6; res: 240; fallback: ""; source: mo.pic } }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 61; width: 12; height: 7; color: M3.surfaceHighest }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 67; width: 40; height: 4; radius: M3.sq ? 0 : M3.rk * 2; color: M3.surfaceHighest }
    }
    Repeater {
        model: sc.pics
        Moni { required property var modelData; required property int index; pic: modelData
            x: (sc.width - width) / 2 + (sc.pics.length > 1 ? (index === 0 ? 18 : -14) : 0); y: 14 + (sc.pics.length > 1 ? (index === 0 ? -5 : 4) : 0)
            scale: sc.pics.length > 1 ? 0.88 : 1 }
    }
    T { x: 12; y: 94; width: parent.width - 24; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: sc.name; font.pixelSize: 13; font.weight: Font.DemiBold; color: sc.on ? M3.inkSecondaryC : M3.ink }
    T { x: 12; y: 114; width: parent.width - 24; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: sc.what; font.pixelSize: 11; color: sc.on ? M3.inkSecondaryC : M3.inkDim }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); sc.picked() } }
}
