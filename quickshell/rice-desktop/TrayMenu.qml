import Quickshell
import Quickshell.Widgets
import QtQuick

// Tray entries are a page of BarPop, with their own submenu stack.
Column {
    id: tmu
    property var pal: null
    property var item: null
    property real maxHeight: 428
    signal close()
    signal backToList()
    property bool listBack: false
    readonly property bool hasBack: stack.length > 0 || listBack
    spacing: 2

    property var stack: []
    property bool quitting: false
    onItemChanged: {
        quitting = false
        stack = []
        if (!item && enabled) close()
    }
    onEnabledChanged: {
        if (enabled) quitting = false
        else stack = []
    }
    // Release the remote menu as soon as the card loses input, even while it animates away.
    readonly property var cur: !enabled || quitting || !item ? null : stack.length > 0 ? stack[stack.length - 1] : item.menu
    QsMenuOpener { id: op; menu: tmu.cur }
    readonly property var entries: op.children ? op.children.values : []

    // the app: its icon in your shape and its name; in a submenu, the way back
    Item {
        id: header
        width: parent.width; height: 52
        Item { id: hIc; x: 6; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38
            Blob { anchors.fill: parent; kind: Look.shape; color: tmu.pal ? tmu.pal.container : "#333" }
            IconImage { anchors.centerIn: parent; implicitSize: 20; source: tmu.item ? Icons.src(tmu.item.icon) : ""; visible: !tmu.hasBack }
            MIcon { anchors.centerIn: parent; size: 18; name: "arrow_back"; glyph: ""; visible: tmu.hasBack; color: tmu.pal ? tmu.pal.inkContainer : "white" }
            MouseArea { anchors.fill: parent; enabled: tmu.hasBack; cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (tmu.stack.length > 0) tmu.stack = tmu.stack.slice(0, tmu.stack.length - 1)
                    else tmu.backToList()
                } } }
        Column {
            anchors.left: hIc.right; anchors.leftMargin: 12; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            Text { width: parent.width; elide: Text.ElideRight; color: tmu.pal ? tmu.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold
                text: tmu.item ? (tmu.item.tooltipTitle || tmu.item.title || tmu.item.id) : "" }
            Text { width: parent.width; elide: Text.ElideRight; color: tmu.pal ? tmu.pal.dim : "#aaa"; font.family: Fonts.main; font.pixelSize: 11
                text: tmu.hasBack ? Tr.t("Back") : Tr.t("Running in the background") }
        }
    }
    // the entries scroll when the menu is taller than the room it has (header 52, line, Close app 44)
    ListView {
        SmoothWheel { flick: fl }
        id: fl
        width: parent.width
        readonly property real menuHeight: {
            const rows = tmu.entries
            let h = Math.max(0, rows.length - 1) * spacing
            for (let i = 0; i < rows.length; i++) h += rows[i].isSeparator ? 9 : 40
            return h
        }
        readonly property real fitHeight: Math.max(0, Math.min(menuHeight, tmu.maxHeight - header.height - quitRow.height - 1 - 3 * tmu.spacing))
        property real lastOpenHeight: 0
        onFitHeightChanged: if (tmu.cur) lastOpenHeight = fitHeight
        height: tmu.enabled && tmu.cur ? fitHeight : lastOpenHeight
        clip: true
        contentHeight: menuHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: menuHeight > height
        spacing: 2
        model: tmu.entries
        delegate: Item {
            id: en
            required property var modelData
            readonly property var e: modelData
            width: fl.width
            height: e.isSeparator ? 9 : 40
            Rectangle { visible: en.e.isSeparator; anchors.centerIn: parent; width: parent.width - 24; height: 1; color: tmu.pal ? tmu.pal.line : "#333" }
            Rectangle {
                visible: !en.e.isSeparator
                anchors.fill: parent; radius: Look.sq ? 0 : (14)
                color: tmu.pal ? tmu.pal.fg : "white"
                opacity: em.containsMouse && en.e.enabled ? 0.08 : 0
                Behavior on opacity { NumberAnimation { duration: 140 } }
            }
            Row {
                visible: !en.e.isSeparator
                x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                width: parent.width - 28
                // a check or a dot for entries that can be on
                MIcon { visible: en.e.buttonType !== 0; anchors.verticalCenter: parent.verticalCenter; size: 17; glyph: ""; filled: true
                    name: en.e.buttonType === 2 ? (en.e.checkState === Qt.Checked ? "radio_button_checked" : "radio_button_unchecked")
                                                 : (en.e.checkState === Qt.Checked ? "check_box" : "check_box_outline_blank")
                    color: tmu.pal ? tmu.pal.primary : "white" }
                IconImage { visible: en.e.buttonType === 0 && en.e.icon !== ""; anchors.verticalCenter: parent.verticalCenter; implicitSize: 16; source: Icons.src(en.e.icon) }
                Text { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 60; elide: Text.ElideRight
                    text: String(en.e.text || "").replace(/_(?=\S)/, ""); color: tmu.pal ? tmu.pal.fg : "white"; opacity: en.e.enabled ? 1 : 0.4
                    font.family: Fonts.main; font.pixelSize: 13 }
            }
            MIcon { visible: en.e.hasChildren; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                size: 18; name: "chevron_right"; glyph: ""; color: tmu.pal ? tmu.pal.dim : "#aaa" }
            MouseArea {
                id: em
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
                enabled: !en.e.isSeparator && en.e.enabled
                cursorShape: Qt.PointingHandCursor
            }
            TapHandler {
                enabled: em.enabled
                onTapped: {
                    const entry = en.e
                    if (entry.hasChildren) tmu.stack = tmu.stack.concat([entry])
                    else {
                        entry.triggered()
                        tmu.close()
                    }
                }
            }
        }
    }
    Rectangle { width: parent.width - 24; x: 12; height: 1; color: tmu.pal ? tmu.pal.line : "#333"; visible: fl.height > 0 }
    // end the app
    Item {
        id: quitRow
        width: parent.width; height: 44
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : (14); color: Look.bad; opacity: qm.containsMouse ? 0.16 : 0
            Behavior on opacity { NumberAnimation { duration: 140 } } }
        Row { x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 10
            MIcon { anchors.verticalCenter: parent.verticalCenter; size: 18; name: "close"; glyph: ""; color: Look.bad }
            Text { anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Close app"); color: Look.bad; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium } }
        MouseArea {
            id: qm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: {
                const id = tmu.item ? tmu.item.id : ""
                tmu.quitting = true
                tmu.close()
                if (id) Qt.callLater(() => Quickshell.execDetached(
                    [Quickshell.env("HOME") + "/.local/bin/rice-tray", "quit", id]))
            }
        }
    }
}
