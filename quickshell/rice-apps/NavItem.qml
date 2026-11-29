import QtQuick

// One place in the drawer: a full pill when it is the one you are in. In a rail: the icon in a small pill, the name
// under it. Folders and drives take files dropped on them.
Item {
    id: n
    property var fa: null
    property bool rail: false
    property string icon: ""
    property string text: ""
    property string sub: ""
    property string badge: ""
    property string path: ""
    property real usage: -1
    property bool on: false
    signal clicked()
    signal menu(var item)
    width: parent ? parent.width : 220
    // a drive gets a little more room: its free space reads under the name, not squeezed against it
    height: rail ? 60 : (usage >= 0 ? 64 : 48)
    readonly property bool dropOn: da.containsDrag

    Rectangle {
        id: pill
        x: n.rail ? (n.width - 56) / 2 : 0
        y: n.rail ? 4 : 0
        width: n.rail ? 56 : n.width
        height: n.rail ? 32 : n.height
        // V7.28: a soft rounded selection, not a full Material pill (the drawer read as Android)
        // V7.30: a drive is a soft card of its own even when it is not selected (it was a plain row next to the folders,
        // so the small things were easy to miss)
        radius: Theme.sq ? 0 : (n.rail ? Theme.rS : Theme.rM)
        color: n.on || n.dropOn ? Theme.alpha(Theme.primary, 0.18)
               : (n.usage >= 0 && !n.rail ? (ma.containsMouse ? Theme.alpha(Theme.ink, 0.075) : Theme.alpha(Theme.ink, 0.04))
                                          : (ma.containsMouse && !n.rail ? Theme.alpha(Theme.ink, 0.05) : "transparent"))
        Behavior on color { ColorAnimation { duration: 160 } }
        Layer { area: ma; ink: Theme.primary }
        // a drive's icon sits on its own soft square, so "drives" read as devices, not as another folder
        Rectangle {
            visible: !n.rail && n.usage >= 0
            x: 12; width: 34; height: 34
            radius: Theme.sq ? 0 : (Theme.rS)
            // V7.31: the square follows the icon (both sit on the top row); before, the icon was moved up inside a
            // square that stayed centred, so the little drive icons read as drifting up
            anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -9
            color: Theme.alpha(n.on ? Theme.primary : Theme.ink, n.on ? 0.22 : 0.07)
        }
        Ic { id: ic; name: n.icon; size: n.usage >= 0 && !n.rail ? 20 : 22; color: n.on ? Theme.primary : Theme.inkVar
             x: n.rail ? (parent.width - width) / 2 : (n.usage >= 0 ? 19 : 16); anchors.verticalCenter: parent.verticalCenter
             anchors.verticalCenterOffset: !n.rail && n.usage >= 0 ? -9 : 0 }

        // how full the drive is, in one number, above the bar (it was only a thin line under the name)
        T {
            visible: !n.rail && n.usage >= 0
            anchors.right: parent.right; anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -9
            text: Math.round(n.usage * 100) + "%"; role: "small"
            color: n.usage > 0.9 ? Theme.error : (n.on ? Theme.primary : Theme.inkVar)
        }
        T {
            visible: !n.rail
            x: n.usage >= 0 ? 56 : 52; width: parent.width - x - (badgeR.visible ? badgeR.width + 24 : (n.usage >= 0 ? 56 : 16))
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: n.usage >= 0 ? -9 : 0
            text: n.text; role: "label"
            color: n.on ? Theme.primary : Theme.inkVar
        }
        Rectangle {
            id: badgeR
            visible: !n.rail && n.badge !== ""
            anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
            width: Math.max(22, bt.implicitWidth + 12); height: 22; radius: Theme.sq ? 0 : (11)
            color: Theme.alpha(n.on ? Theme.primary : Theme.inkVar, 0.14)
            T { id: bt; anchors.centerIn: parent; text: n.badge; role: "small"; color: n.on ? Theme.primary : Theme.inkVar }
        }
        // how full a drive is
        Item {
            visible: !n.rail && n.usage >= 0
            x: 56; width: parent.width - x - 14; height: 22
            anchors.top: parent.verticalCenter; anchors.topMargin: 9
            Rectangle { y: 0; width: parent.width; height: 3; radius: Theme.sq ? 0 : (2); color: Theme.alpha(Theme.inkVar, 0.16)
                Rectangle { width: parent.width * Math.max(0.02, n.usage); height: 3; radius: Theme.sq ? 0 : (2)
                            color: n.usage > 0.9 ? Theme.error : Theme.primary } }
            T { y: 8; text: n.sub; role: "small"; color: Theme.alpha(Theme.inkVar, 0.85); width: parent.width }
        }
    }
    T {
        visible: n.rail
        anchors.horizontalCenter: parent.horizontalCenter
        y: 38
        width: n.width - 4
        horizontalAlignment: Text.AlignHCenter
        text: n.text; role: "small"; font.weight: n.on ? 600 : 500
        color: n.on ? Theme.ink : Theme.inkVar
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(m) {
            Ui.untip(n)
            if (m.button === Qt.RightButton) n.menu(n)
            else if (m.button === Qt.MiddleButton) { if (n.path !== "") Sys.app("files", [n.path]) }
            else n.clicked()
        }
        onContainsMouseChanged: if (n.rail) { if (containsMouse) Ui.tip(n, n.text); else Ui.untip(n) }
    }
    DropArea {
        id: da
        anchors.fill: parent
        enabled: n.path !== "" && n.fa !== null
        onDropped: function(d) { if (n.fa) n.fa.dropInto(n.path, d) }
    }
}
