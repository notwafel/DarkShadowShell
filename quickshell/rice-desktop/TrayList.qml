import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick

Item {
    id: tray
    property var pal: null
    property var filter: null
    property var selected: null
    property bool opened: false
    signal close()
    readonly property var apps: SystemTray.items.values
    readonly property bool split: width >= 426
    readonly property real appsWidth: Math.min(220, width * 0.44)
    implicitHeight: Math.max(list.height, detail.height, 48)
    onAppsChanged: if (selected && !apps.includes(selected)) selected = null

    ListView {
        id: list
        visible: tray.split || !tray.selected
        anchors.right: parent.right
        width: tray.split && tray.selected ? tray.appsWidth : parent.width
        Behavior on width {
            enabled: tray.opened && tray.split
            NumberAnimation { duration: Look.ms(240); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph }
        }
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
        visible: menu.active && width > 0
        opacity: tray.selected ? 1 : 0
        Behavior on opacity {
            enabled: tray.opened
            NumberAnimation { duration: Look.ms(200); easing.type: Easing.OutCubic }
        }
        transform: Translate { x: tray.split ? -12 * (1 - detail.opacity) : 0 }
        Loader {
            id: menu
            active: !!tray.selected
            x: detail.inset; y: detail.inset
            width: tray.split ? tray.width - tray.appsWidth - 16 - 2 * detail.inset : tray.width
            sourceComponent: TrayMenu {
                maxHeight: 400 - 2 * detail.inset
                enabled: tray.opened
                pal: tray.pal
                item: tray.selected
                listBack: !tray.split
                onBackToList: tray.selected = null
                onClose: tray.selected = null
            }
        }
    }
}
