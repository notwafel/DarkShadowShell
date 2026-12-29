import QtQuick
import qs

Item {
    id: fc
    property string name: ""
    required property var isl
    property bool keepMeasured: false
    readonly property bool act: isl.pillMode === name
    x: Math.round((parent.width - width) / 2)
    y: isl.down ? 0 : Math.round(parent.height - height)
    // Only the current face draws. The clock keeps its layout at zero opacity
    // because its width also sets the other faces' minimum size.
    visible: act || keepMeasured
    enabled: act
    opacity: act ? 1 : 0
    Behavior on opacity { enabled: fc.act; NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
}
