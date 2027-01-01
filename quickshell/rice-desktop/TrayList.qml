import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick

Item {
    id: tray
    property var pal: null
    property var filter: null
    property var selected: null
    signal close()
    readonly property var apps: SystemTray.items.values
    readonly property bool split: width >= 426
    implicitHeight: Math.max(Math.min(list.contentHeight, 390), detail.visible ? detail.implicitHeight : 0, 40)
    onEnabledChanged: if (!enabled) selected = null
    onAppsChanged: if (selected && !apps.includes(selected)) selected = null

    ListView {
        id: list
        visible: tray.split || !tray.selected
        anchors.right: parent.right
        width: tray.split && tray.selected ? 172 : parent.width
        height: Math.min(contentHeight, 390)
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        model: tray.apps.filter(item => item && (!tray.filter || tray.filter(item)))
        SmoothWheel { flick: list }
        delegate: Rectangle {
            id: row
            required property var modelData
            width: list.width
            height: 40
            radius: Look.sq ? 0 : 14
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

    TrayMenu {
        id: detail
        width: tray.split ? parent.width - 184 : parent.width
        maxHeight: 400
        visible: !!tray.selected
        enabled: visible && tray.enabled
        pal: tray.pal
        item: tray.selected
        listBack: !tray.split
        onBackToList: tray.selected = null
        onClose: tray.selected = null
    }
}
