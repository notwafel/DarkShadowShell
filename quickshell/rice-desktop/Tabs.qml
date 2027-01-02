import QtQuick

// V8.10: a row of tabs: icons, and the open one stretched into a pill with its name (the cards of the bar, Edit mode).
Item {
    id: ts
    property var tabs: []                    // [[icon, name], ...]
    property int at: 0
    property color acc: "#9ec9bd"
    property color ink: "#10201c"
    property color chip: "#2a2c30"
    property color dim: "#A9ADB2"
    property bool moves: true
    property real small: 46
    property int over: -1
    signal picked(int i)
    height: 38
    readonly property real big: width - (tabs.length - 1) * (small + 6)
    // V8.40: one number moves and everything follows from it, so the pill, the names and the icons never pass through each other
    property real ap: at
    Behavior on ap { enabled: ts.moves; NumberAnimation { duration: Look.ms(440); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
    clip: true
    // Dynamic, and room for it: every name is there, and a line under the open one
    readonly property bool line: !!Look.sk && Look.sk.glass === true && tabs.length > 0 && width / tabs.length >= 92
    readonly property real col: width / Math.max(1, tabs.length)
    Rectangle { visible: ts.line; x: ts.ap * ts.col + (ts.col - width) / 2; y: ts.height - 3; width: ts.col * 0.5 * (1 + 0.5 * Math.min(1, Math.abs(ts.at - ts.ap))); height: 3; radius: 1.5; color: ts.acc }
    Repeater {
        model: ts.line ? ts.tabs : []
        delegate: Item {
            id: tl
            required property var modelData
            required property int index
            readonly property bool on: ts.at === index
            x: index * ts.col; width: ts.col; height: ts.height
            Rectangle { anchors.fill: parent; anchors.margins: 2; anchors.bottomMargin: 6; radius: Look.sq ? 0 : Look.rk * 12; color: ts.chip; opacity: tlm.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 160 } } }
            Row { anchors.centerIn: parent; anchors.verticalCenterOffset: -2; spacing: 7
                MIcon { anchors.verticalCenter: parent.verticalCenter; size: 17; name: tl.modelData[0]; glyph: ""; filled: tl.on; color: tl.on ? ts.acc : ts.dim }
                Text { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, ts.col - 34); elide: Text.ElideRight; text: tl.modelData[1]; color: tl.on ? ts.acc : ts.dim; font.family: Fonts.main; font.pixelSize: 13; font.weight: tl.on ? Font.Bold : Font.DemiBold } }
            MouseArea { id: tlm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); ts.picked(tl.index) } }
        }
    }
    Repeater {
        model: ts.line ? [] : ts.tabs
        delegate: Item {
            id: tb
            required property var modelData
            required property int index
            readonly property real k: Math.max(0, 1 - Math.abs(index - ts.ap))      // how much it is the open one
            x: index * (ts.small + 6) + (ts.big - ts.small) * Math.max(0, Math.min(1, index - ts.ap))
            width: ts.small + (ts.big - ts.small) * k; height: ts.height
            Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * height / 2; color: ts.chip; opacity: ts.over === tb.index ? 1 : 0.7; Behavior on opacity { NumberAnimation { duration: 180 } } }
        }
    }
    Rectangle { visible: !ts.line; height: parent.height; radius: Look.sq ? 0 : Look.rk * height / 2; color: ts.acc; x: ts.ap * (ts.small + 6); width: ts.big }
    Repeater {
        model: ts.line ? [] : ts.tabs
        delegate: Item {
            id: tn
            required property var modelData
            required property int index
            readonly property real k: Math.max(0, 1 - Math.abs(index - ts.ap))
            x: index * (ts.small + 6) + (ts.big - ts.small) * Math.max(0, Math.min(1, index - ts.ap))
            width: ts.small + (ts.big - ts.small) * k; height: ts.height; clip: k > 0.02 && k < 0.98
            Item {
                anchors.centerIn: parent; height: parent.height; width: 19 + (8 + nm.implicitWidth) * tn.k
                MIcon { anchors.verticalCenter: parent.verticalCenter; size: 19; name: tn.modelData[0]; glyph: ""; color: tn.k > 0.5 ? ts.ink : ts.dim }
                Text { id: nm; x: 27; opacity: Math.max(0, tn.k * 2 - 1); visible: opacity > 0; anchors.verticalCenter: parent.verticalCenter; text: tn.modelData[1]; color: ts.ink; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
            }
            MouseArea { id: tbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onContainsMouseChanged: ts.over = containsMouse ? tn.index : (ts.over === tn.index ? -1 : ts.over); onClicked: { Sfx.play("click"); ts.picked(tn.index) } }
        }
    }
}
