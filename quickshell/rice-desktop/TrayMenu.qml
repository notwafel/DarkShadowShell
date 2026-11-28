import Quickshell
import Quickshell.Widgets
import QtQuick

// The menu of an app in the tray (right-click its icon), drawn in the shell's Material 3 look: the app's own
// entries (with their submenus, checks and separators) and, at the bottom, Close app, which ends the app that
// runs in the background (rice-tray quit). It grows out of the bar under the icon and closes with Esc, a click
// outside or a click on an entry.
Item {
    id: tmu
    property var pal: null
    property var item: null                    // the SystemTrayItem
    property real ax: 0                        // where the icon is (centre, in the bar)
    property bool down: true                   // opens below the bar
    property real areaW: 1920
    property bool open: false
    property real maxH: 420                    // the most it can be tall: a longer menu scrolls
    // V7.27: right-clicking another icon used to swap the rows inside the open menu in one frame -- the last app's
    // menu never closed and the new one did not animate. Now the one on screen folds back quickly, then the new one
    // is drawn out of its own icon
    property var next: null
    property bool quick: false
    Timer { id: swapT; interval: 210; onTriggered: {
        tmu.open = false; tmu.item = tmu.next ? tmu.next.it : tmu.item; tmu.ax = tmu.next ? tmu.next.x : tmu.ax
        tmu.stack = []; tmu.next = null; tmu.quick = false; tmu.open = true } }
    function show(it, x) {
        if (open && it !== item) { next = { it: it, x: x }; quick = true; open = false; swapT.restart(); return }
        item = it; ax = x; stack = []; quick = false; open = true
    }
    function close() { open = false; quick = false; swapT.stop() }

    // the menu it shows: the app's menu, or the submenu you went into
    property var stack: []
    readonly property var cur: stack.length > 0 ? stack[stack.length - 1] : (item ? item.menu : null)
    QsMenuOpener { id: op; menu: tmu.cur }
    readonly property var entries: op.children ? op.children.values : []

    property real t: open ? 1 : 0
    // V7.26: the bar's menus' motion (DropCard): 520 ms both ways, the shape drawn out of the icon's pill through the
    // 46 px droplet, and closing is that motion backwards. It used to scale (0.86 / 0.6), move and fade, and every
    // row faded on its own, so the entries left before the menu did.
    // a swap folds the old menu back in 190 ms; opening is still the full 520 ms motion
    Behavior on t { NumberAnimation { duration: tmu.quick ? 190 : (Look.lite ? 240 : 520)
        easing.type: tmu.quick ? Easing.OutCubic : Easing.InOutCubic } }
    readonly property real tc: Math.max(0, t)
    readonly property real openE: { const p = Math.max(0, Math.min(1, (tc - 0.08) / 0.64)); return p * p * (3 - 2 * p) }
    readonly property real dp: { const p = Math.max(0, Math.min(1, (tc - 0.66) / 0.34)); return p * p * (3 - 2 * p) }
    readonly property real dropD: 46
    readonly property real seed: { const p = Math.max(0, Math.min(1, tc / 0.16)); return p * p * (3 - 2 * p) }
    visible: t > 0.001
    width: 264
    height: Math.min(col.implicitHeight + 16, maxH)
    x: Math.max(8, Math.min(areaW - width - 8, ax - width / 2))
    // the shape: the 46 px droplet on the icon spreading into the whole menu. This item already sits 8 px from the
    // bar, so the droplet starts flush and the last third pulls those 8 px away, as the bar's menus do
    readonly property real sw: Math.max(1, seed * (dropD + (width - dropD) * openE))
    readonly property real sh: Math.max(1, seed * (dropD + (height - dropD) * openE))
    readonly property real sc: ax - x
    readonly property real sx: Math.max(0, Math.min(width - sw, sc + (width / 2 - sc) * openE - sw / 2))
    readonly property real sy: (down ? -8 : 8) * (1 - dp)
    readonly property real rad: Look.sq ? 0 : Math.min(sh / 2, dropD / 2 + (24 - dropD / 2) * openE)

    Shadow { anchors.fill: shape; radius: tmu.rad; on: Look.shadows && Look.shadowPanels; size: Look.shadowSize * 0.8; strength: Look.shadowStrength }
    Item {
        id: shape
        x: tmu.sx; y: tmu.sy; width: tmu.sw; height: tmu.sh
        clip: true
        Rectangle { id: bg; anchors.fill: parent; radius: tmu.rad; color: tmu.pal ? tmu.pal.surface : "#141414" }
        // the glass line, once the shape is clearly away (the bar's cards have it too)
        Rectangle {
            anchors.fill: parent; radius: tmu.rad
            color: "transparent"; border.width: 1
            border.color: tmu.pal ? tmu.pal.line : Qt.rgba(1, 1, 1, 0.06)
            opacity: tmu.dp > 0.9 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
        Column {
            id: col
            x: 8 - shape.x; y: 8 - shape.y; width: tmu.width - 16
            // clip keeps the painting in, not the pointer: the rows are at their full place from the first frame, so
            // they only take a click once the menu is actually out
            enabled: tmu.t > 0.5
            spacing: 2
            // the app: its icon in your shape and its name; in a submenu, the way back
            Item {
                width: parent.width; height: 52
                Item { id: hIc; x: 6; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38
                    Blob { anchors.fill: parent; kind: Look.shape; color: tmu.pal ? tmu.pal.container : "#333" }
                    IconImage { anchors.centerIn: parent; implicitSize: 20; source: tmu.item ? Icons.src(tmu.item.icon) : ""; visible: tmu.stack.length === 0 }
                    MIcon { anchors.centerIn: parent; size: 18; name: "arrow_back"; glyph: ""; visible: tmu.stack.length > 0; color: tmu.pal ? tmu.pal.inkContainer : "white" }
                    MouseArea { anchors.fill: parent; enabled: tmu.stack.length > 0; cursorShape: Qt.PointingHandCursor
                        onClicked: tmu.stack = tmu.stack.slice(0, tmu.stack.length - 1) } }
                Column {
                    anchors.left: hIc.right; anchors.leftMargin: 12; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    Text { width: parent.width; elide: Text.ElideRight; color: tmu.pal ? tmu.pal.fg : "white"; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold
                        text: tmu.item ? (tmu.item.tooltipTitle || tmu.item.title || tmu.item.id) : "" }
                    Text { width: parent.width; elide: Text.ElideRight; color: tmu.pal ? tmu.pal.dim : "#aaa"; font.family: Fonts.main; font.pixelSize: 11
                        text: tmu.stack.length > 0 ? Tr.t("Back") : Tr.t("Running in the background") }
                }
            }
            // the entries scroll when the menu is taller than the room it has (header 52, line, Close app 44)
            Flickable {
                id: fl
                width: parent.width
                height: Math.min(ecol.implicitHeight, Math.max(120, tmu.maxH - 16 - 52 - 44 - 9 - 3 * col.spacing))
                contentWidth: width
                contentHeight: ecol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick
                interactive: contentHeight > height
                Column {
                    id: ecol
                    width: fl.width
                    spacing: 2
                    Repeater {
                        model: tmu.entries
                        delegate: Item {
                            id: en
                            readonly property var e: modelData
                            width: col.width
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
                                id: em; anchors.fill: parent; hoverEnabled: true; enabled: !en.e.isSeparator && en.e.enabled
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (en.e.hasChildren) { tmu.stack = tmu.stack.concat([en.e]); return }
                                    en.e.triggered()
                                    tmu.close()
                                }
                            }
                        }
                    }
                }
            }
            Rectangle { width: parent.width - 24; x: 12; height: 1; color: tmu.pal ? tmu.pal.line : "#333"; visible: tmu.entries.length > 0 }
            // end the app
            Item {
                width: parent.width; height: 44
                Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : (14); color: "#ff8a80"; opacity: qm.containsMouse ? 0.16 : 0
                    Behavior on opacity { NumberAnimation { duration: 140 } } }
                Row { x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                    MIcon { anchors.verticalCenter: parent.verticalCenter; size: 18; name: "close"; glyph: ""; color: "#ffb4ab" }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Close app"); color: "#ffb4ab"; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium } }
                MouseArea {
                    id: qm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (tmu.item) Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-tray\" quit \"$1\"", "_", tmu.item.id])
                        tmu.close()
                    }
                }
            }
        }
    }
}
