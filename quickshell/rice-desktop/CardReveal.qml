import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

Item {
    id: reveal
    anchors.fill: parent
    readonly property alias viewportItem: viewport
    default property alias content: viewport.data
    required property Joint glass
    property bool rounding: false
    // Both layers use the settled card size while the viewport is moving.
    required property size settledSize
    readonly property real dpr: Math.max(1, Screen.devicePixelRatio || 1)
    readonly property size textureSize: Qt.size(Math.max(64, Math.ceil(settledSize.width * dpr / 64) * 64),
                                                Math.max(64, Math.ceil(settledSize.height * dpr / 64) * 64))

    data: [
        // Mask the foreground with the same outline as the glass during the reveal.
        Shape {
            id: outline
            anchors.fill: parent
            visible: false
            layer.enabled: viewport.layer.enabled
            layer.textureSize: reveal.textureSize
            layer.smooth: true
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "white"
                strokeWidth: -1
                PathSvg { path: reveal.glass.cardPath }
            }
        },
        Item {
            id: viewport
            anchors.fill: parent
            clip: true
            layer.enabled: reveal.rounding && reveal.visible && width > 0 && height > 0
                && GraphicsInfo.api !== GraphicsInfo.Software
            layer.textureSize: reveal.textureSize
            layer.smooth: true
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: outline
            }
        }
    ]
}
