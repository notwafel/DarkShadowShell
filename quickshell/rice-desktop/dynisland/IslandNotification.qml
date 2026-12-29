import QtQuick
import qs

Item {
    required property var isl
    width: 440; height: 96
    Item {
        id: nIc
        x: 16; y: 16; width: 46; height: 46
        Blob { anchors.fill: parent; kind: Look.shape; color: isl.pal ? isl.pal.container : "#333" }
        Image { id: nImg; anchors.centerIn: parent; width: 24; height: 24; sourceSize.width: 48; sourceSize.height: 48
            source: isl.said.icon !== "" ? (isl.said.icon.indexOf("/") === 0 ? "file://" + isl.said.icon : Icons.get(isl.said.icon, true)) : Icons.get((isl.said.app || "dialog-information").toLowerCase(), true)
            visible: status === Image.Ready }
        MIcon { anchors.centerIn: parent; size: 20; filled: true; name: "notifications"; glyph: ""; visible: nImg.status !== Image.Ready
            color: isl.pal ? isl.pal.inkContainer : "white" }
    }
    Column {
        x: 74; y: 14; width: parent.width - 74 - 46; spacing: 2
        Text { text: isl.said.app || Tr.t("Notification"); color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.main; font.pixelSize: 11 }
        Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: isl.said.sum
            color: isl.pal ? isl.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
        Text { width: parent.width; elide: Text.ElideRight; maximumLineCount: 1; textFormat: Text.PlainText
            text: isl.said.body; color: isl.pal ? isl.pal.dim : "#aaa"; font.family: Fonts.main; font.pixelSize: 12 }
    }
    // how long it stays, as a wave that runs out
    IslandLevel { x: 74; y: parent.height - 22; width: parent.width - 74 - 20; height: 14
        value: isl.noteLeft; handle: false;  thick: 3
        color: isl.pal ? isl.pal.primary : "white"; track: isl.pal ? isl.pal.track : "#444" }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
        onClicked: { isl.note = null; isl.bar.run("\"$HOME/.local/bin/rice-cc\" open") } }
    Rectangle {
        anchors.right: parent.right; anchors.rightMargin: 10; y: 10; width: 28; height: 28; radius: Look.sq ? 0 : (14)
        color: xm.containsMouse ? (isl.pal ? isl.pal.cardHi : "#444") : "transparent"
        MIcon { anchors.centerIn: parent; size: 15; name: "close"; glyph: ""; color: isl.pal ? isl.pal.dim : "#aaa" }
        MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: { if (isl.note && isl.nf) isl.nf.dismiss(isl.note); isl.note = null } }
    }
}
