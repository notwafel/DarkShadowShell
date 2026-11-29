import Quickshell
import Quickshell.Wayland
import QtQuick

// The Files right-click menu, as a real popup (xdg-popup) anchored to the Files window. A window cannot blur what
// is behind an element inside it, and a layer surface only blurs where the compositor's layer rule says; a popup
// gets its own backdrop blur from the compositor (Hyprland: decoration:blur:popups), so another app behind the
// Files window is blurred too, exactly under the card. Elsewhere the in-window frost in Overlay.qml is used.
PopupWindow {
    id: pop
    property var host: null            // the Overlay that opened it (closes back through it)
    property var hostWin: null         // the Files window it hangs on
    property var items: []
    property real cardW: 220
    property real px: 0               // the click, in the Files window
    property real py: 0
    property int cur: -1
    property bool opened: false

    color: "transparent"
    grabFocus: true
    visible: pop.opened
    width: Math.max(200, Math.min(420, pop.cardW))
    height: col.implicitHeight + 12
    anchor.window: pop.hostWin
    anchor.rect.x: pop.px
    anchor.rect.y: pop.py + 4
    anchor.rect.width: 1
    anchor.rect.height: 1
    anchor.edges: Edges.Top | Edges.Left
    anchor.gravity: Edges.Bottom | Edges.Right
    anchor.adjustment: PopupAdjustment.Flip | PopupAdjustment.Slide

    function open(list, x, y, w) {
        items = list.filter(function(i) { return i && (i.sep || i.text) })
        px = x; py = y; cardW = w; cur = -1
        opened = true
        Qt.callLater(keyRoot.forceActiveFocus)
    }
    function close() {
        if (!opened) return
        opened = false
    }
    // the compositor dismissed it (a click outside): the Overlay has to let go of the keys too
    onClosed: if (opened) { opened = false; if (host) host.menuClosed() }
    function run(it) {
        if (!it || it.sep || it.enabled === false) return
        close()
        if (typeof it.act === "function") Qt.callLater(it.act)
    }
    function step(d) {
        let i = cur
        for (let n = 0; n < items.length; n++) {
            i = (i + d + items.length) % items.length
            const it = items[i]
            if (!it.sep && it.enabled !== false) { cur = i; return }
        }
    }

    Item {
        id: keyRoot
        anchors.fill: parent
        focus: pop.opened
        Keys.onEscapePressed: pop.close()
        Keys.onDownPressed: pop.step(1)
        Keys.onUpPressed: pop.step(-1)
        Keys.onReturnPressed: if (pop.cur >= 0) pop.run(pop.items[pop.cur])
    }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: Theme.sq ? 0 : (Theme.rL)
        // the compositor's blur is the glass; the card only tints it
        color: Theme.alpha(Theme.surfaceHigh, 0.62)
        border.width: 1
        border.color: Theme.alpha(Theme.outlineVariant, 0.6)
        opacity: pop.opened ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.d(160) } }

        Column {
            id: col
            x: 6; y: 6
            width: card.width - 12
            Repeater {
                model: pop.items
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool off: modelData.enabled === false
                    width: col.width
                    height: modelData.sep ? 9 : 44
                    Rectangle { visible: !!row.modelData.sep; anchors.centerIn: parent; width: parent.width - 16; height: 1; color: Theme.outlineVariant }
                    Rectangle {
                        visible: !row.modelData.sep
                        anchors.fill: parent
                        radius: Theme.sq ? 0 : (Theme.rS)
                        color: row.modelData.danger ? Theme.error : Theme.ink
                        opacity: row.off ? 0 : (im.pressed ? 0.14 : (im.containsMouse || pop.cur === row.index ? 0.08 : 0))
                    }
                    Row {
                        visible: !row.modelData.sep
                        anchors.verticalCenter: parent.verticalCenter
                        x: 12
                        spacing: 12
                        opacity: row.off ? 0.38 : 1
                        Ic { name: row.modelData.icon || ""; size: 20; width: 22; color: row.modelData.danger ? Theme.error : Theme.inkVar; anchors.verticalCenter: parent.verticalCenter }
                        T { text: row.modelData.text || ""; color: row.modelData.danger ? Theme.error : Theme.ink; anchors.verticalCenter: parent.verticalCenter }
                    }
                    T { visible: !row.modelData.sep && !!row.modelData.key; text: row.modelData.key || ""; role: "small"; color: Theme.inkVar
                        anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter }
                    MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; enabled: !row.off && !row.modelData.sep
                        cursorShape: Qt.PointingHandCursor; onClicked: pop.run(row.modelData); onContainsMouseChanged: if (containsMouse) pop.cur = row.index }
                }
            }
        }
    }
}
