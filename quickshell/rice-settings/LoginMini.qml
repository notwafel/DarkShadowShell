import QtQuick

// The looks of the login screen from before the scenes, in small (rice-sddm clock classic, stacked, center, pill, shapes).
Item {
    id: l
    property var page: null
    property string style: "classic"
    readonly property real k: height / 1080
    Image { id: im; anchors.fill: parent; source: l.page ? l.page.small : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 480 }
    Rectangle { anchors.fill: parent; color: "black"; opacity: im.status === Image.Ready ? 0.34 : 0.6 }
    readonly property string hh: page ? page.hh() : "10"
    readonly property string mm: page ? page.mm() : "22"
    component W: T { scaled: false; color: "white"; font.family: Fonts.family("number"); font.weight: Font.DemiBold }
    W { visible: l.style === "classic"; x: 70 * l.k; anchors.bottom: parent.bottom; anchors.bottomMargin: 40 * l.k; text: l.hh + ":" + l.mm; font.pixelSize: 250 * l.k }
    Column { visible: l.style === "stacked"; x: 90 * l.k; anchors.verticalCenter: parent.verticalCenter; spacing: -90 * l.k
        W { text: l.hh; font.pixelSize: 330 * l.k; font.weight: Font.Black } W { text: l.mm; font.pixelSize: 330 * l.k; font.weight: Font.Black; color: M3.primary } }
    W { visible: l.style === "center"; anchors.centerIn: parent; text: l.hh + ":" + l.mm; font.pixelSize: 300 * l.k; font.weight: Font.Light }
    Rectangle { visible: l.style === "pill"; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 110 * l.k; width: 620 * l.k; height: 210 * l.k; radius: M3.sq ? 0 : M3.rk * height / 2; color: M3.primaryContainer
        W { anchors.centerIn: parent; text: l.hh + ":" + l.mm; font.pixelSize: 130 * l.k; color: M3.inkPrimaryC } }
    Row { visible: l.style === "shapes"; anchors.centerIn: parent; spacing: 40 * l.k
        Rectangle { width: 330 * l.k; height: width; radius: M3.sq ? 0 : M3.rk * 90 * l.k; color: M3.primaryContainer; W { anchors.centerIn: parent; text: l.hh; font.pixelSize: 170 * l.k; color: M3.inkPrimaryC } }
        Blob { width: 330 * l.k; height: width; kind: "cookie"; color: M3.primary; W { anchors.centerIn: parent; text: l.mm; font.pixelSize: 170 * l.k; color: M3.inkPrimary } } }
}
