import QtQuick
import QtQuick.Shapes

// The boot animation in Settings, big or as a tile: what Plymouth draws (bin/rice-boot), drawn here the same way. own: your picture, GIF
// or video, as the row of pictures rice-boot made of it.
Item {
    id: b
    property string style: "atom"
    property bool live: true
    property var st: ({})                         // rice-boot state
    property int stamp: 0                         // a new one of your own was drawn
    property int typed: 0                         // letters of the password
    property bool asks: false
    readonly property real u: height / 1000
    readonly property color main: M3.light ? Qt.hsla(M3.hue, M3.pSat, 0.78, 1) : M3.primary
    readonly property color pale: Qt.hsla(M3.hue, M3.sat, 0.92, 1)
    property real t: 1.3
    FrameAnimation { running: b.live && b.visible; onTriggered: b.t += Math.min(0.05, frameTime) }
    Rectangle { anchors.fill: parent; color: b.style === "own" || b.style === "other" ? "black" : Qt.hsla(M3.hue, M3.sat * 0.35, 0.055, 1) }

    component Ball: Rectangle {
        property real cx: 0
        property real cy: 0
        property real d: 34
        width: d * b.u; height: width; radius: width / 2; x: b.width / 2 + cx * b.u - width / 2; y: b.height / 2 + (cy - 60) * b.u - height / 2
        gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(b.pale, 1.05) } GradientStop { position: 1; color: Qt.darker(b.pale, 1.7) } }
    }
    Rectangle { visible: b.style === "atom" || b.style === "orbit"; width: 460 * b.u; height: width; radius: width / 2; x: (b.width - width) / 2; y: b.height / 2 - 60 * b.u - height / 2; color: b.main; opacity: 0.05 + 0.02 * Math.sin(b.t * 2) }
    Rectangle { visible: b.style === "atom" || b.style === "orbit"; width: 270 * b.u; height: width; radius: width / 2; x: (b.width - width) / 2; y: b.height / 2 - 60 * b.u - height / 2; color: b.main; opacity: 0.07 + 0.03 * Math.sin(b.t * 2) }

    Loader { anchors.fill: parent; active: b.style === "atom"; sourceComponent: Component { Item {
        Repeater { model: 3
            Shape { required property int index; anchors.fill: parent; opacity: 0.5; preferredRendererType: Shape.CurveRenderer
                transform: Rotation { origin.x: b.width / 2; origin.y: b.height / 2 - 60 * b.u; angle: index * 60 }
                ShapePath { strokeColor: b.main; strokeWidth: Math.max(1, 3 * b.u); fillColor: "transparent"
                    PathAngleArc { centerX: b.width / 2; centerY: b.height / 2 - 60 * b.u; radiusX: 250 * b.u; radiusY: 92 * b.u; startAngle: 0; sweepAngle: 360 } } } }
        Repeater { model: 3 + Math.min(12, b.typed)
            Ball { required property int index
                readonly property int n: index % 3
                readonly property real a: b.t * (1.7 + n * 0.35) + n * 2.1 + (index < 3 ? 0 : 6.2832 * Math.floor(index / 3) / 5)
                readonly property real ex: 250 * Math.cos(a)
                readonly property real ey: 92 * Math.sin(a)
                cx: ex * Math.cos(n * 1.0472) - ey * Math.sin(n * 1.0472); cy: ex * Math.sin(n * 1.0472) + ey * Math.cos(n * 1.0472)
                opacity: 0.72 + 0.28 * Math.sin(a); z: Math.sin(a) > 0 ? 5 : 1 } }
        Blob { width: 118 * b.u; height: width; x: (b.width - width) / 2; y: b.height / 2 - 60 * b.u - height / 2; kind: "cookie"; color: b.main; z: 3 }
    } } }
    Loader { anchors.fill: parent; active: b.style === "orbit"; sourceComponent: Component { Item {
        Repeater { model: [125, 195, 275]
            Rectangle { required property real modelData; width: modelData * 2 * b.u; height: width; radius: width / 2; x: (b.width - width) / 2; y: b.height / 2 - 60 * b.u - height / 2; color: "transparent"; border.width: Math.max(1, 2.4 * b.u); border.color: b.main; opacity: 0.42 } }
        Repeater { model: [[125, 1.5, 26], [195, 0.95, 38], [275, 0.6, 58]]
            Ball { required property var modelData; required property int index; d: modelData[2]; cx: modelData[0] * Math.cos(b.t * modelData[1] + index * 2); cy: modelData[0] * Math.sin(b.t * modelData[1] + index * 2) } }
        Blob { width: 130 * b.u; height: width; x: (b.width - width) / 2; y: b.height / 2 - 60 * b.u - height / 2; kind: "cookie"; color: b.main }
    } } }
    Loader { anchors.fill: parent; active: ["night", "aurora", "bloom", "morph", "galaxy", "drops"].indexOf(b.style) >= 0; sourceComponent: Component { BootMore { b: b_ } } }
    readonly property var b_: b
    Loader { anchors.fill: parent; active: b.style === "own"; sourceComponent: Component { Item {
        readonly property int n: b.st.drawn || 0
        property int at: 0
        Timer { interval: 70; repeat: true; running: parent.n > 1 && b.live && b.visible; onTriggered: parent.at = (parent.at + 1) % parent.n }
        Image { visible: parent.n > 0; height: b.height * (b.st.size || 45) / 100; width: Math.min(implicitWidth > 0 ? height * sourceSize.width / Math.max(1, sourceSize.height) : height, b.width * 0.96); anchors.horizontalCenter: parent.horizontalCenter
            y: (b.height - height) / 2 - ((b.st.size || 45) < 80 ? 40 * b.u : 0); fillMode: Image.PreserveAspectFit; retainWhileLoading: true; cache: false; asynchronous: true
            source: parent.n > 0 ? "file://" + b.st.out + "/f" + parent.at + ".png?" + b.stamp : "" }
        Icon { visible: parent.n === 0; anchors.centerIn: parent; name: "add_photo_alternate"; glyph: "\uf03e"; size: Math.max(28, 120 * b.u); color: b.main }
    } } }
    Icon { visible: b.style === "other"; anchors.centerIn: parent; name: "movie"; glyph: "\uf03d"; size: Math.max(28, 120 * b.u); color: b.main }

    // the row of dots, or the field for the password
    Row { visible: !b.asks && b.style !== "other"; anchors.horizontalCenter: parent.horizontalCenter; y: b.height / 2 + 400 * b.u - height / 2; spacing: 9 * b.u
        readonly property real far: (b.t * 0.14) % 1.25
        Repeater { model: 24; Rectangle { required property int index; width: 9 * b.u; height: width; radius: width / 2; color: b.main; opacity: 0.16 + 0.84 * Math.max(0, Math.min(1, parent.far * 24 - index)) } } }
    Rectangle { visible: b.asks && b.style !== "other"; width: 460 * b.u; height: 72 * b.u; radius: height / 2; anchors.horizontalCenter: parent.horizontalCenter; y: b.height / 2 + 364 * b.u; color: Qt.hsla(M3.hue, M3.sat * 0.6, 0.3, 1)
        Icon { x: 18 * b.u; anchors.verticalCenter: parent.verticalCenter; name: "key"; glyph: "\uf084"; size: 40 * b.u; color: b.pale }
        Row { x: 74 * b.u; anchors.verticalCenter: parent.verticalCenter; spacing: 6 * b.u; Repeater { model: Math.min(14, b.typed); Rectangle { width: 20 * b.u; height: width; radius: width / 2; color: b.main } } } }
}
