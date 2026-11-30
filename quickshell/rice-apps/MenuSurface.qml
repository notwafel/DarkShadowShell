import Quickshell
import Quickshell.Hyprland
import QtQuick

// V7.48: the Files right-click menu is a real popup window (an xdg_popup of the app's window), because that is what
// Hyprland's `decoration:blur:popups` blurs - the same setting that makes the dock's menus frosted. A menu drawn
// inside the window can never be: the compositor only blurs what is behind a surface, and inside the window the
// tiles are in front of the wallpaper. Drawn on Hyprland only; elsewhere Overlay.qml keeps its in-window frost.
PopupWindow {
    id: win
    property var host: null            // the Overlay that opened it (closes and runs back through it)
    property var holder: null          // the app's window: the popup is anchored to it
    property var items: []
    property real cardW: 220
    property real ox: 0                // where the click is, in the app window's own coordinates
    property real oy: 0
    property int cur: -1
    property bool opened: false

    readonly property real rowsH: { let h = 0; for (let i = 0; i < items.length; i++) h += items[i].sep ? 9 : 44; return h }
    width: Math.max(200, Math.min(420, cardW))
    height: rowsH + 12
    anchor.window: holder
    anchor.rect.x: ox
    anchor.rect.y: oy
    // a click outside or the compositor puts it away by itself, and then the shell has to let the keys go too
    visible: opened
    onVisibleChanged: if (!visible && opened) { opened = false; const h = host; host = null; if (h) Qt.callLater(function() { h.menuClosed() }) }
    color: "transparent"
    grabFocus: true
    // V7.54: on Hyprland a click anywhere outside this popup (the file list included) clears the grab and closes the
    // menu. Without it the popup stayed up on a click to the side, and the next right-click reused it in the old place.
    HyprlandFocusGrab {
        windows: [win]
        active: win.opened
        onCleared: win.close()
    }

    function open(list, x, y, w) {
        items = list.filter(function(i) { return i && (i.sep || i.text) })
        cardW = w; cur = -1
        // keep the menu inside the app window: a right-click near an edge used to put it off the window
        const mw = Math.max(200, Math.min(420, cardW))
        const mh = rowsH + 12
        const W = holder ? holder.width : 0
        const H = holder ? holder.height : 0
        let nx = x, ny = y
        if (W > 0) { if (nx + mw + 8 > W) nx = x - mw; nx = Math.max(8, Math.min(W - mw - 8, nx)) }
        if (H > 0) { if (ny + mh + 8 > H) ny = y - mh; ny = Math.max(8, Math.min(H - mh - 8, ny)) }
        ox = nx; oy = ny
        // hide then show, so a popup left open is rebuilt at the new anchor instead of staying where it was
        if (opened) { opened = false; Qt.callLater(show) } else show()
    }
    function show() { opened = true; Qt.callLater(card.forceActiveFocus) }
    function close() {
        if (!opened) return
        opened = false
        const h = host
        host = null
        if (h) Qt.callLater(function() { h.menuClosed() })
    }
    function run(it) {
        if (!it || it.sep || it.enabled === false) return
        if (host) host.run(it)
        else close()
    }
    function step(d) {
        let i = cur
        for (let n = 0; n < items.length; n++) {
            i = (i + d + items.length) % items.length
            const it = items[i]
            if (!it.sep && it.enabled !== false) { cur = i; return }
        }
    }

    Rectangle {
        id: card
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: win.close()
        Keys.onDownPressed: win.step(1)
        Keys.onUpPressed: win.step(-1)
        Keys.onReturnPressed: if (win.cur >= 0) win.run(win.items[win.cur])
        radius: Theme.sq ? 0 : (Theme.rL)
        // the compositor's blur is the glass; the card only tints it, so the alpha stays low enough for it to show.
        // V7.53: Menu blur strength reaches this popup too: 0 almost solid, 1 full glass (0.85 is the old 0.62)
        color: Theme.alpha(Theme.surfaceHigh, 0.92 - 0.35 * (win.host && win.host.blurAmount !== undefined ? win.host.blurAmount : 0.85))
        border.width: 1
        border.color: Theme.alpha(Theme.outlineVariant, 0.6)

        Column {
            id: col
            x: 6; y: 6
            width: card.width - 12
            Repeater {
                model: win.items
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
                        opacity: row.off ? 0 : (im.pressed ? 0.14 : (im.containsMouse || win.cur === row.index ? 0.08 : 0))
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
                        cursorShape: Qt.PointingHandCursor; onClicked: win.run(row.modelData); onContainsMouseChanged: if (containsMouse) win.cur = row.index }
                }
            }
        }
    }
}
