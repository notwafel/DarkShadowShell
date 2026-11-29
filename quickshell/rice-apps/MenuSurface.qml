import Quickshell
import Quickshell.Wayland
import QtQuick

// V7.46: the Files menu on its own layer surface, the way the dock's menu already works. A window can never blur
// what is behind an element inside it, and a screen capture proved unreliable (a blank still left the tiles sharp).
// Over Hyprland this layer gets its own blur rule (desktop-set writes rice-files-menu-blur), so the compositor blurs
// the real backdrop: the files under it, another app behind the window, the desktop. Outside Hyprland Overlay keeps
// its in-window frost.
PanelWindow {
    id: win
    property var host: null            // the Overlay that opened it (closes and runs back through it)
    property var items: []
    property real cardW: 220
    property real mx: 0                // the click, in this screen's own coordinates
    property real my: 0
    property int cur: -1
    property bool opened: false
    property real t: 0
    property string wantScreen: ""
    readonly property var scr: pick(Quickshell.screens, wantScreen)
    readonly property real sw: scr ? scr.width : 1920
    readonly property real sh: scr ? scr.height : 1080
    function pick(l, n) {
        if (!l || l.length === 0) return null
        if (n !== "") for (let i = 0; i < l.length; i++) if (l[i].name === n) return l[i]
        return l[0]
    }
    Behavior on t { NumberAnimation { duration: win.opened ? 160 : 120 } }
    onOpenedChanged: t = opened ? 1 : 0

    // the rule lives in rice-dock.lua (desktop-set); write it once if an older config is still around
    Component.onCompleted: if (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE"))
        Quickshell.execDetached(["bash", "-c", "grep -q rice-files-menu \"$HOME/.config/hypr/rice-dock.lua\" 2>/dev/null || \"$HOME/.local/bin/desktop-set\" dock-blur"])

    function open(list, screenName, x, y, w) {
        items = list.filter(function(i) { return i && (i.sep || i.text) })
        wantScreen = screenName || ""
        mx = x; my = y; cardW = w; cur = -1
        opened = true
        Qt.callLater(keyRoot.forceActiveFocus)
    }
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

    visible: opened || t > 0.01
    screen: scr
    color: "transparent"
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-files-menu"
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: win.close() }
    Item {
        id: keyRoot
        focus: win.opened
        Keys.onEscapePressed: win.close()
        Keys.onDownPressed: win.step(1)
        Keys.onUpPressed: win.step(-1)
        Keys.onReturnPressed: if (win.cur >= 0) win.run(win.items[win.cur])
    }

    Rectangle {
        id: card
        readonly property real h: col.implicitHeight + 12
        readonly property bool toLeft: win.mx + width + 8 > win.sw
        readonly property bool up: win.my + h + 16 > win.sh
        width: Math.max(200, Math.min(win.sw - 16, 420, win.cardW))
        height: h
        x: Math.max(8, Math.min(win.sw - width - 8, toLeft ? win.mx - width : win.mx))
        y: Math.max(8, Math.min(win.sh - height - 8, up ? win.my - height : win.my + 4))
        radius: Theme.sq ? 0 : (Theme.rL)
        // the compositor's blur is the glass; the card only tints it, so the alpha stays low enough for it to show
        color: Theme.alpha(Theme.surfaceHigh, 0.62)
        border.width: 1
        border.color: Theme.alpha(Theme.outlineVariant, 0.6)
        opacity: win.t
        scale: 0.96 + 0.04 * win.t
        transformOrigin: toLeft ? (up ? Item.BottomRight : Item.TopRight) : (up ? Item.BottomLeft : Item.TopLeft)
        MouseArea { anchors.fill: parent }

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
