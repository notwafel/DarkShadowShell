import QtQuick
import QtQuick.Effects

// V9.2.4: a photo, sharp at any size (the Photo widget): read and drawn at the size it really has on the screen (k: how much bigger that is
// than its own pixels), cut into a shape of yours, or whole with round corners.
Item {
    id: pp
    property string source: ""
    property string kind: "cookie"
    property bool whole: false
    property real k: 2
    property bool ready: false
    property real ratio: 0
    // (a moment later: the widget takes these proportions, and with its size the picture is read again)
    function took() { if (im.status !== Image.Ready) { if (im.status !== Image.Loading) ready = false; return } if (im.implicitHeight > 0) ratio = im.implicitWidth / im.implicitHeight; ready = true }
    readonly property size px: Qt.size(Math.max(1, Math.ceil(width * k / 32) * 32), Math.max(1, Math.ceil(height * k / 32) * 32))      // (not a new picture for every pixel while you pull it)
    Image {
        id: im
        anchors.fill: parent; visible: false
        onStatusChanged: Qt.callLater(pp.took)
        source: pp.source; asynchronous: true; mipmap: true; autoTransform: true
        fillMode: pp.whole ? Image.PreserveAspectFit : Image.PreserveAspectCrop
        sourceSize: pp.px
        layer.enabled: true; layer.smooth: true; layer.textureSize: pp.px
    }
    Item {
        id: cut
        width: pp.width * pp.k; height: pp.height * pp.k; visible: false; layer.enabled: true
        Loader { anchors.fill: parent; active: !pp.whole; sourceComponent: Blob { kind: pp.kind; color: "white" } }
        Rectangle { visible: pp.whole; anchors.centerIn: parent; width: im.paintedWidth * pp.k; height: im.paintedHeight * pp.k; radius: Look.sq ? 0 : Look.rk * 26 * pp.k; color: "white"; antialiasing: true }
    }
    MultiEffect { anchors.fill: parent; visible: pp.ready; source: im; maskEnabled: true; maskSource: cut; maskThresholdMin: 0.5; maskSpreadAtMin: 0.9 }
}
