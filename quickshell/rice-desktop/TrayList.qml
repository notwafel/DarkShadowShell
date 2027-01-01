import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick

Item {
    id: tray
    property var pal: null
    property var filter: null
    property var selected: null
    property var shownItem: null
    onSelectedChanged: {
        if (selected) shownItem = selected
        else if (detail.opacity === 0) shownItem = null
    }
    property bool opened: false
    signal close()
    readonly property var apps: SystemTray.items.values
    property bool split: false
    property real listWidth: width
    readonly property bool expanded: split && !!selected
    implicitHeight: Math.max(list.height, selected ? detail.height : 0, 48)
    onAppsChanged: if (selected && !apps.includes(selected)) selected = null

    ListView {
        id: list
        visible: tray.split || !tray.selected
        anchors.right: parent.right
        width: Math.min(tray.listWidth, parent.width)
        height: Math.min(contentHeight, 376)
        spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        model: tray.apps.filter(item => item && (!tray.filter || tray.filter(item)))
        SmoothWheel { flick: list }
        delegate: Rectangle {
            id: row
            required property var modelData
            width: list.width
            height: 44
            radius: Look.sq ? 0 : 16
            color: input.containsMouse || tray.selected === modelData ? tray.pal.chip : "transparent"
            IconImage {
                id: icon
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 20
                source: row.modelData ? Icons.src(row.modelData.icon) : ""
            }
            Text {
                anchors { left: icon.right; leftMargin: 10; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                text: row.modelData ? row.modelData.tooltipTitle || row.modelData.title || row.modelData.id : ""
                elide: Text.ElideRight
                color: tray.pal.fg
                font.family: Fonts.main
                font.pixelSize: 13
            }
            MouseArea {
                id: input
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: event => {
                    const entry = row.modelData
                    if (!entry) return
                    if (event.button === Qt.RightButton || entry.onlyMenu)
                        tray.selected = tray.selected === entry ? null : entry
                    else if (event.button === Qt.MiddleButton) entry.secondaryActivate()
                    else { entry.activate(); tray.close() }
                }
            }
        }
    }

    Rectangle {
        id: detail
        readonly property int inset: tray.split ? 12 : 0
        width: tray.split ? Math.max(0, parent.width - list.width - 16) : parent.width
        height: menu.item ? menu.item.implicitHeight + 2 * inset : 0
        radius: Look.sq ? 0 : 22
        color: tray.split ? tray.pal.card : "transparent"
        clip: true
        visible: menu.active && width > 0 && opacity > 0
        onOpacityChanged: if (opacity === 0 && !tray.selected) tray.shownItem = null
        opacity: tray.selected ? 1 : 0
        Behavior on opacity {
            enabled: tray.opened
            NumberAnimation { duration: Look.ms(200); easing.type: Easing.OutCubic }
        }
        transform: Translate { x: tray.split ? -12 * (1 - detail.opacity) : 0 }
        Loader {
            id: menu
            active: !!tray.shownItem
            x: detail.inset; y: detail.inset
            width: Math.max(0, detail.width - 2 * detail.inset)
            sourceComponent: TrayMenu {
                maxHeight: 400 - 2 * detail.inset
                enabled: tray.opened
                pal: tray.pal
                item: tray.shownItem
                listBack: !tray.split
                onBackToList: tray.selected = null
                onClose: tray.selected = null
            }
        }
        // Keep the outgoing rows visible through the shrink, but give them no input.
        MouseArea {
            anchors.fill: parent
            visible: !tray.selected
            acceptedButtons: Qt.AllButtons
        }
    }
}
