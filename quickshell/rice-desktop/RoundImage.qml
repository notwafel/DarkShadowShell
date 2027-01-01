import QtQuick
import QtQuick.Effects

Item {
    id: ri
    property string source: ""
    property real cornerRadius: width / 2
    property color fallbackBackground: "#202022"
    readonly property alias emptyTile: placeholder
    readonly property bool ready: img.status === Image.Ready
    property string fallback: ""

    Image {
        id: img
        anchors.fill: parent
        source: ri.source
        fillMode: Image.PreserveAspectCrop
        visible: false
        asynchronous: true
        cache: false
        sourceSize.width: 256
        sourceSize.height: 256
    }
    Item {
        id: msk
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : (ri.cornerRadius) }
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
        radius: Look.sq ? 0 : (ri.cornerRadius)
        color: ri.fallbackBackground
        visible: img.status !== Image.Ready
        T { anchors.centerIn: parent; text: ri.fallback; font.pixelSize: parent.width * 0.42; color: "#8a8a8a" }
    }
}
