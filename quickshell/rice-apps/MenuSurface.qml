import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

// The Files right-click menu, on its own layer surface. A window cannot blur what is behind itself (the compositor
// only blurs the backdrop of a layer), so a menu drawn inside the window could never show a real blur: another app
// behind stayed sharp. Here Hyprland's blur sits behind the card for real (config: rice-files-menu-blur). Drawn only
// in Hyprland; elsewhere the in-window frost in Overlay.qml is used.
PanelWindow {
    id: win
    property var host: null            // the Overlay that opened it (closes back through it)
    property var items: []
    property real cardW: 220
    property real mx: 0                // where the click is, in this screen's own coordinates
    property real my: 0
    property int cur: -1
    property bool opened: false
    property string wantScreen: ""

    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/rice-apps-helper"
    readonly property var scr: pick(Quickshell.screens, wantScreen)
    readonly property real sw: scr ? scr.width : 1920
    readonly property real sh: scr ? scr.height : 1080
    function pick(l, n) {
        if (!l || l.length === 0) return null
        if (n !== "") for (let i = 0; i < l.length; i++) if (l[i].name === n) return l[i]
        return l[0]
    }

    visible: opened
    screen: scr
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-files-menu"
    WlrLayershell.keyboardFocus: win.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Process {
        id: ptr
        command: ["bash", "-c", "\"$1\" pointer 2>/dev/null", "_", win.helper]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const p = JSON.parse(text)
                    win.wantScreen = p.screen || ""
                    win.mx = p.x; win.my = p.y
                } catch (e) { }
                win.opened = true
                Qt.callLater(keyRoot.forceActiveFocus)
            }
        }
    }
    function popup(list, w) {
        items = list.filter(function(i) { return i && (i.sep || i.text) })
        cardW = w
        cur = -1
        ptr.running = true
    }
    function close() {
        if (!opened) return
        opened = false
        const h = host
        if (h) Qt.callLater(function() { h.layerMenuClosed() })
    }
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

    // a click anywhere else, or Escape, closes it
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
        // the compositor's blur is the glass here; the card only tints it, so the alpha stays low enough for it to show
        color: Theme.alpha(Theme.surfaceHigh, 0.55)
        border.width: 1
        border.color: Theme.alpha(Theme.outlineVariant, 0.6)
        opacity: win.opened ? 1 : 0
        scale: win.opened ? 1 : 0.9
        transformOrigin: toLeft ? (up ? Item.BottomRight : Item.TopRight) : (up ? Item.BottomLeft : Item.TopLeft)
        Behavior on opacity { NumberAnimation { duration: Theme.d(160) } }
        Behavior on scale { NumberAnimation { duration: Theme.d(240); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emph } }
        MouseArea { anchors.fill: parent }

        Column {
            id: col
            x: 6; y: 6
            width: card.width - 12
            Repeater {
                model: win.opened ? win.items : []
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
