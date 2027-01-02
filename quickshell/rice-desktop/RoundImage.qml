import QtQuick
import QtQuick.Effects

Item {
    id: ri
    property string source: ""
    property real cornerRadius: width / 2
    property int px: 256                     // how large it is read
    property color fallbackBackground: "#202022"
    readonly property alias emptyTile: placeholder
    property string fallback: ""

    Image {
        id: img
        anchors.fill: parent
        source: ri.source
        fillMode: Image.PreserveAspectCrop
        visible: false
        asynchronous: true
        cache: false
        sourceSize.width: ri.px
        sourceSize.height: ri.px
    }
    Item {
        id: msk
        anchors.fill: parent
        visible: false
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: ri.px > 256 ? Qt.size(Math.ceil(width * 2.5), Math.ceil(height * 2.5)) : Qt.size(0, 0)
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * (ri.cornerRadius) }
    }
    MultiEffect {
        anchors.fill: parent
        source: img
        maskEnabled: true
        maskSource: msk
        visible: img.status === Image.Ready
    }
    Rectangle {
        id: placeholder
        anchors.fill: parent
        radius: Look.sq ? 0 : Look.rk * (ri.cornerRadius)
        color: ri.fallbackBackground
        visible: img.status !== Image.Ready
        T { anchors.centerIn: parent; text: ri.fallback; font.pixelSize: parent.width * 0.42; color: "#8a8a8a" }
    }
}
