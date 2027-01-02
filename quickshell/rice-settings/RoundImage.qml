import QtQuick

Item {
    id: ri
    property string source: ""
    property real cornerRadius: width / 2
    property int res: 256        // the size it is decoded at (bigger for big pictures)
    property string fallback: ""

    Image {
        id: img
        anchors.fill: parent
        source: ri.source
        fillMode: Image.PreserveAspectCrop
        visible: false
        asynchronous: true
        cache: false
        sourceSize.width: ri.res
        sourceSize.height: ri.res
    }
    readonly property bool ok: img.status === Image.Ready
    ShaderEffect {
        anchors.fill: parent
        visible: ri.ok
        fragmentShader: Qt.resolvedUrl("round.frag.qsb")
        property var source: img
        property real r: M3.sq ? 0 : M3.rk * Math.min(ri.cornerRadius, width / 2, height / 2)
        property size size: Qt.size(width, height)
        readonly property real pa: img.implicitHeight > 0 ? img.implicitWidth / img.implicitHeight : 1
        readonly property real wa: height > 0 ? width / height : 1
        property point sc: pa > wa ? Qt.point(wa / pa, 1) : Qt.point(1, pa / wa)
    }
    Rectangle {
        anchors.fill: parent
        radius: M3.sq ? 0 : M3.rk * (ri.cornerRadius)
        color: M3.outlineVariant
        visible: img.status !== Image.Ready
        T { scaled: false; anchors.centerIn: parent; text: ri.fallback; font.pixelSize: parent.width * 0.42; color: M3.inkDim }
    }
}
