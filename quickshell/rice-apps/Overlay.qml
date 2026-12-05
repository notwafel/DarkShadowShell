import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland

// Everything that floats over an app: the menus, the dialogs, the snackbar and the tooltips. One per window; it puts
// itself into Ui.host, so any part reaches it with Ui.menu(...), Ui.ask(...), Ui.snack(...), Ui.tip(...).
Item {
    id: ov
    objectName: "overlay"
    anchors.fill: parent
    z: 1000
    readonly property bool modal: menu.open || dlg.open
    property var back: null           // what had the keyboard before a menu or a dialog took it
    // V7.31: Files is see-through; its menus were still solid. The window hands its own alpha here, so a menu is
    // the same glass as the app and the compositor's blur shows behind both
    property real glass: 1
    // V7.36: the compositor blurs what is behind the whole window, never inside it, so a menu drawn over the file
    // tiles had nothing blurred under it (the tiles themselves). `shot` is the app's own scene: a menu or a dialog
    // takes one still of it and blurs that, so it reads frosted like the bar's cards do
    property bool blurMenu: false
    property real blurAmount: 0.85      // 0..1: how hard the still behind a menu is blurred
    property Item shot: null
    // V7.42: a window can never blur what is behind an element inside it. On Hyprland the window's place on its
    // monitor is known, so the menu frosts the composited screen around it instead: the app or the desktop behind
    // the Files window included, and Menu blur strength is a real blur here. Elsewhere the in-app still is used
    property string winTitle: ""
    property var scrGeo: null
    // V7.48: over Hyprland the menu is a real popup window of the app (an xdg_popup), because that is what
    // decoration:blur:popups blurs - the same setting that makes the dock's menus frosted. Null elsewhere, and then
    // the in-window frost below is used
    property var layerMenu: null
    readonly property bool popupMenu: ov.layerMenu !== null && Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") !== ""
    function screenNamed(name) {
        const l = Quickshell.screens
        for (let i = 0; i < l.length; i++) if (l[i].name === name) return l[i]
        return null
    }
    function geometryForMenu() {
        try {
            const want = ov.winTitle
            let t = Hyprland.activeToplevel
            const ok = function(x) { return x && x.lastIpcObject && x.lastIpcObject.at && x.lastIpcObject.title === want }
            if (!ok(t)) {
                const l = Hyprland.toplevels.values || []
                t = null
                for (let i = 0; i < l.length; i++) if (ok(l[i])) { t = l[i]; break }
            }
            if (!ok(t)) return null
            const m = t.monitor, s = m ? screenNamed(m.name) : null
            if (!m || !s) return null
            // the still is drawn in the screen's own (logical) pixels, which is what the window is measured in too
            return { x: t.lastIpcObject.at[0] - m.x, y: t.lastIpcObject.at[1] - m.y, w: s.width, h: s.height, screen: s }
        } catch (e) { return null }
    }
    Component.onCompleted: Ui.host = ov
    function keep() { back = Window.activeFocusItem }
    function giveBack() { if (back) { try { back.forceActiveFocus() } catch (e) { } } back = null }

    // ---------------------------------------------------------------- menu
    property var items: []
    property real menuW: 220
    FontMetrics { id: fmT; font.family: Theme.font; font.pixelSize: 14 }
    FontMetrics { id: fmS; font.family: Theme.font; font.pixelSize: 12 }
    function openMenu(list, src, mx, my) {
        hideTip(null)
        // a second call before the first one is shown (a press and a click on the same button) toggles it away
        if (menu.open || (layerMenu && layerMenu.opened)) { closeMenu(); return }
        items = list.filter(function(i) { return i && (i.sep || i.text) })
        let w = 0
        for (let i = 0; i < items.length; i++) {
            const it = items[i]
            if (it.sep) continue
            w = Math.max(w, fmT.advanceWidth(it.text) + (it.key ? fmS.advanceWidth(it.key) + 28 : 0))
        }
        menuW = Math.ceil(w) + 12 + 12 + 22 + 12 + 24
        let p = src ? src.mapToItem(ov, mx || 0, my !== undefined ? my : src.height) : Qt.point(mx, my)
        menu.ox = p.x; menu.oy = p.y
        scrGeo = blurMenu ? geometryForMenu() : null
        // the real backdrop: a popup of our own, so Hyprland blurs what is under the card (another app included)
        if (popupMenu && blurMenu) {
            layerMenu.host = ov
            layerMenu.open(items, p.x, p.y, menuW)
            keep()
            return
        }
        if (scrGeo) Qt.callLater(frScr.refresh)
        keep()
        menu.cur = -1
        menu.open = true
        menu.forceActiveFocus()
        Qt.callLater(frMenu.refresh)
    }
    function closeMenu() {
        if (layerMenu && layerMenu.opened) { layerMenu.close(); return }
        if (menu.open) { menu.open = false; giveBack() }
    }
    // the popup menu put itself away (a click outside, Escape, the compositor): let go of the keys too
    function menuClosed() { giveBack() }
    // a click on another app or the desktop takes the focus away, and the menu has to go with it (a window cannot
    // hear clicks outside itself)
    Connections {
        target: Window.window
        function onActiveChanged() { if (!Window.window.active && !(ov.layerMenu && ov.layerMenu.opened)) ov.closeMenu() }
    }
    // V7.54: with the menu as a popup window (Hyprland), a click inside the app but outside the popup dismisses it
    // here. The popup itself is a separate surface, so this only catches clicks on the app; the compositor handles
    // clicks on other apps and the desktop. No focus grab is used: one that could not keep the popup left it stuck.
    MouseArea {
        anchors.fill: parent
        visible: menu.open || (ov.layerMenu !== null && ov.layerMenu.opened)
        acceptedButtons: Qt.AllButtons
        onPressed: ov.closeMenu()
        onWheel: ov.closeMenu()
    }
    Rectangle {
        id: menu
        property bool open: false
        property real ox: 0
        property real oy: 0
        property int cur: -1
        readonly property bool up: oy + col.implicitHeight + 16 > ov.height
        readonly property bool toLeft: ox + width + 8 > ov.width
        width: Math.max(200, Math.min(ov.width - 16, 420, ov.menuW))
        height: col.implicitHeight + 12
        x: Math.max(8, Math.min(ov.width - width - 8, left ? ox - width : ox))
        y: Math.max(8, Math.min(ov.height - height - 8, up ? oy - height : oy + 4))
        radius: Theme.sq ? 0 : (Theme.rL)
        // V7.33: a lighter surface so the menu does not read as a black slab over the glass.
        // V7.36: with the frosted still behind it, the tint can be much lighter: the blur does the work
        color: ov.blurMenu && ov.shot ? "transparent" : (ov.glass < 1 ? Theme.alpha(Theme.surfaceHigh, ov.glass) : Theme.surfaceHigh)
        border.width: 1
        border.color: Theme.alpha(Theme.outlineVariant, 0.6)
        visible: opacity > 0.01
        opacity: open ? 1 : 0
        // V7.44: the frost is a crop of the screen in window coordinates, so it cannot follow a growing card: the
        // menu fades instead of scaling, or its backdrop lagged behind its corners for the whole animation
        Behavior on opacity { NumberAnimation { duration: Theme.d(menu.open ? 180 : 120) } }
        // V7.42: the real screen under the menu when Hyprland knows where the window is (another app and the desktop
        // behind it are blurred for real), otherwise the app's own still
        ScreenFrost {
            id: frScr
            anchors.fill: parent
            screen: ov.scrGeo ? ov.scrGeo.screen : null
            winX: ov.scrGeo ? ov.scrGeo.x : 0
            winY: ov.scrGeo ? ov.scrGeo.y : 0
            monW: ov.scrGeo ? ov.scrGeo.w : 1
            monH: ov.scrGeo ? ov.scrGeo.h : 1
            area: Qt.rect(menu.x, menu.y, menu.width, menu.height)
            amount: ov.blurAmount
            tint: 0.6 - 0.2 * ov.blurAmount
            rad: Theme.sq ? 0 : (Theme.rL)
            z: -1
            visible: ov.blurMenu && ov.scrGeo !== null && frScr.ready && menu.visible
        }
        Frosted {
            id: frMenu
            anchors.fill: parent
            from: ov.shot
            area: Qt.rect(menu.x, menu.y, menu.width, menu.height)
            amount: ov.blurAmount
            tint: 0.6 - 0.2 * ov.blurAmount
            rad: Theme.sq ? 0 : (Theme.rL)
            z: -1
            visible: ov.blurMenu && (ov.scrGeo === null || !frScr.ready) && ov.shot !== null && menu.visible
        }
        Keys.onEscapePressed: ov.closeMenu()
        Keys.onDownPressed: step(1)
        Keys.onUpPressed: step(-1)
        Keys.onReturnPressed: if (cur >= 0) ov.run(ov.items[cur])
        function step(d) {
            let i = cur
            for (let n = 0; n < ov.items.length; n++) {
                i = (i + d + ov.items.length) % ov.items.length
                const it = ov.items[i]
                if (!it.sep && it.enabled !== false) { cur = i; return }
            }
        }
        Column {
            id: col
            x: 6; y: 6
            width: menu.width - 12
            Repeater {
                model: menu.open ? ov.items : []
                Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool off: modelData.enabled === false
                    width: col.width
                    implicitWidth: rowIn.implicitWidth + 40
                    height: modelData.sep ? 9 : 44
                    Rectangle { visible: !!row.modelData.sep; anchors.centerIn: parent; width: parent.width - 16; height: 1; color: Theme.outlineVariant }
                    Rectangle {
                        visible: !row.modelData.sep
                        anchors.fill: parent
                        radius: Theme.sq ? 0 : (Theme.rS)
                        color: row.modelData.danger ? Theme.error : Theme.ink
                        opacity: row.off ? 0 : (im.pressed ? 0.14 : (im.containsMouse || menu.cur === row.index ? 0.08 : 0))
                    }
                    Row {
                        id: rowIn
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
                        cursorShape: Qt.PointingHandCursor; onClicked: ov.run(row.modelData); onContainsMouseChanged: if (containsMouse) menu.cur = row.index }
                }
            }
        }
    }
    function run(it) {
        if (!it || it.sep || it.enabled === false) return
        closeMenu()
        if (typeof it.act === "function") Qt.callLater(it.act)
    }

    // ---------------------------------------------------------------- dialog
    property var dlgO: ({})
    function ask(o) {
        closeMenu()
        dlgO = o
        field.text = o.field !== undefined ? String(o.field) : ""
        keep()
        dlg.open = true
        Qt.callLater(frDlg.refresh)
        if (o.field !== undefined) {
            field.forceActiveFocus()
            const s = o.select || [0, field.text.length]
            field.select(s[0], s[1])
        } else dlg.forceActiveFocus()
    }
    function answer(ok) {
        if (!dlg.open) return
        const o = dlgO, v = field.text
        if (ok && o.field !== undefined && v.trim() === "") return
        dlg.open = false
        giveBack()
        if (ok && typeof o.onOk === "function") o.onOk(v)
        if (!ok && typeof o.onCancel === "function") o.onCancel()
    }
    // V7.36: a grey slab over a blurred window read as flat grey. With the frosted still behind it the scrim can be
    // light, and it is the same glass as the menus rather than a solid colour
    Rectangle {
        anchors.fill: parent
        color: ov.blurMenu && ov.shot ? Theme.alpha("#000000", 0.28) : Theme.scrim
        opacity: dlg.open ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Theme.d(200) } }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: ov.answer(false); onWheel: {} }
    }
    Rectangle {
        id: dlg
        property bool open: false
        width: Math.min(ov.width - 48, 420)
        height: dc.implicitHeight + 48
        anchors.centerIn: parent
        radius: Theme.sq ? 0 : (Theme.rXL)
        color: ov.blurMenu && ov.shot ? "transparent" : Theme.surfaceHigh
        visible: opacity > 0.01
        opacity: open ? 1 : 0
        scale: open ? 1 : 0.92
        Behavior on opacity { NumberAnimation { duration: Theme.d(180) } }
        Behavior on scale { NumberAnimation { duration: Theme.d(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emph } }
        Frosted {
            id: frDlg
            anchors.fill: parent
            from: ov.shot
            area: Qt.rect(dlg.x, dlg.y, dlg.width, dlg.height)
            amount: ov.blurAmount
            tint: 0.68 - 0.18 * ov.blurAmount
            rad: Theme.sq ? 0 : (Theme.rXL)
            z: -1
            visible: ov.blurMenu && ov.shot !== null && dlg.visible
        }
        Keys.onEscapePressed: ov.answer(false)
        Keys.onReturnPressed: ov.answer(true)
        MouseArea { anchors.fill: parent }
        Column {
            id: dc
            x: 24; y: 24
            width: dlg.width - 48
            spacing: 16
            Ic { visible: !!ov.dlgO.icon; name: ov.dlgO.icon || ""; size: 26; color: ov.dlgO.danger ? Theme.error : Theme.secondary; anchors.horizontalCenter: parent.horizontalCenter }
            T { text: ov.dlgO.title || ""; role: "headline"; width: parent.width; wrapMode: Text.Wrap; elide: Text.ElideNone
                horizontalAlignment: ov.dlgO.icon ? Text.AlignHCenter : Text.AlignLeft }
            T { visible: !!ov.dlgO.text; text: ov.dlgO.text || ""; color: Theme.inkVar; width: parent.width; wrapMode: Text.Wrap; elide: Text.ElideNone; maximumLineCount: 8 }
            Rectangle {
                visible: ov.dlgO.field !== undefined
                width: parent.width; height: 56
                radius: Theme.sq ? 0 : (Theme.rXS)
                color: "transparent"
                border.width: field.activeFocus ? 2 : 1
                border.color: field.activeFocus ? Theme.primary : Theme.outline
                TextInput {
                    id: field
                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: Theme.font; font.pixelSize: 16
                    color: Theme.ink
                    selectionColor: Theme.alpha(Theme.primary, 0.4)
                    selectedTextColor: Theme.ink
                    selectByMouse: true
                    clip: true
                    Keys.onEscapePressed: ov.answer(false)
                    onAccepted: ov.answer(true)
                }
            }
            Row {
                anchors.right: parent.right
                spacing: 8
                Btn { kind: "text"; text: ov.dlgO.cancel || "Cancel"; visible: ov.dlgO.cancel !== ""; onClicked: ov.answer(false) }
                Btn { kind: ov.dlgO.danger ? "danger" : "filled"; text: ov.dlgO.ok || "OK"; onClicked: ov.answer(true) }
            }
        }
    }

    // ---------------------------------------------------------------- snackbar
    property string snackText: ""
    property string snackAct: ""
    property var snackFn: null
    property real prog: -2            // -2: no progress; -1: busy without a number; 0..1
    function snack(text, action, fn) { prog = -2; snackText = text; snackAct = action || ""; snackFn = fn || null; sb.open = true; sbT.restart() }
    function progress(text, v) {
        if (v === null || v === undefined || v >= 1) { if (prog > -2) { prog = -2; sb.open = false } return }
        prog = v; snackText = text; snackAct = ""; sb.open = true; sbT.stop()
    }
    Timer { id: sbT; interval: 4200; onTriggered: sb.open = false }
    Rectangle {
        id: sb
        property bool open: false
        width: Math.min(ov.width - 32, Math.max(300, sbRow.implicitWidth + 32))
        height: ov.prog > -2 ? 64 : 48
        anchors.horizontalCenter: parent.horizontalCenter
        y: open ? ov.height - height - 20 : ov.height + 10
        Behavior on y { NumberAnimation { duration: Theme.d(360); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.emph } }
        radius: Theme.sq ? 0 : (Theme.rM)
        color: Theme.dark ? "#e3e2e6" : "#303034"
        visible: y < ov.height
        Row {
            id: sbRow
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: ov.prog > -2 ? -6 : 0
            spacing: 16
            T { text: ov.snackText; color: Theme.dark ? "#303034" : "#e3e2e6"; width: Math.min(implicitWidth, ov.width - 180); anchors.verticalCenter: parent.verticalCenter }
            T { visible: ov.snackAct !== ""; text: ov.snackAct; role: "label"; color: Theme.mix(Theme.primary, "#000000", Theme.dark ? 0.45 : 0); anchors.verticalCenter: parent.verticalCenter
                MouseArea { anchors.fill: parent; anchors.margins: -10; cursorShape: Qt.PointingHandCursor
                    onClicked: { sb.open = false; if (typeof ov.snackFn === "function") ov.snackFn() } } }
        }
        Rectangle {
            visible: ov.prog > -2
            x: 16; width: parent.width - 32; height: 4; radius: Theme.sq ? 0 : (2)
            anchors.bottom: parent.bottom; anchors.bottomMargin: 14
            color: Theme.alpha(Theme.dark ? "#303034" : "#e3e2e6", 0.18)
            clip: true
            Rectangle {
                visible: ov.prog >= 0
                height: parent.height; radius: Theme.sq ? 0 : (2)
                color: Theme.mix(Theme.primary, "#000000", Theme.dark ? 0.45 : 0)
                width: parent.width * Math.max(0, ov.prog)
                Behavior on width { NumberAnimation { duration: 200 } }
            }
            Rectangle {
                id: bar
                visible: ov.prog === -1
                height: parent.height; radius: Theme.sq ? 0 : (2)
                width: parent.width * 0.3
                color: Theme.mix(Theme.primary, "#000000", Theme.dark ? 0.45 : 0)
                NumberAnimation on x {
                    running: ov.prog === -1 && sb.visible
                    loops: Animation.Infinite
                    from: -bar.width; to: bar.parent.width; duration: 1100; easing.type: Easing.InOutQuad
                }
            }
        }
    }

    // ---------------------------------------------------------------- tooltip
    property var tipSrc: null
    property string tipText: ""
    function showTip(src, text) { tipSrc = src; tipText = text; tip.shown = false; tipT.restart() }
    function hideTip(src) { if (src === null || src === tipSrc) { tipT.stop(); tip.shown = false; tipSrc = null } }
    Timer { id: tipT; interval: 550; onTriggered: if (ov.tipSrc && !ov.modal) { tip.place(); tip.shown = true } }
    Rectangle {
        id: tip
        property bool shown: false
        function place() {
            const s = ov.tipSrc; if (!s) return
            const p = s.mapToItem(ov, s.width / 2, s.height)
            x = Math.max(6, Math.min(ov.width - width - 6, p.x - width / 2))
            y = p.y + 6 + height > ov.height ? s.mapToItem(ov, 0, 0).y - height - 6 : p.y + 6
        }
        width: tt.implicitWidth + 16
        height: 26
        radius: Theme.sq ? 0 : (Theme.rXS)
        color: Theme.dark ? "#e3e2e6" : "#303034"
        opacity: shown ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 140 } }
        T { id: tt; anchors.centerIn: parent; text: ov.tipText; role: "small"; color: Theme.dark ? "#303034" : "#e3e2e6" }
    }

    // a frosted pane: one still of the app behind, blurred, cut to the pane's corners, then tinted like the glass.
    // The still is taken when the pane opens (live: false), so nothing renders it again while it is up
    // shortcut: the backdrop is a still, so content that moves under an open menu is not re-blurred until it reopens
    component Frosted: Item {
        id: fr
        property Item from: null
        property rect area: Qt.rect(0, 0, 1, 1)
        property real amount: 0.85
        property real tint: 0.5
        property real rad: 0
        function refresh() { ss.scheduleUpdate() }
        ShaderEffectSource {
            id: ss
            sourceItem: fr.from
            sourceRect: fr.area
            live: true
            visible: false
        }
        Item {
            id: msk
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle { anchors.fill: parent; radius: fr.rad; color: "white" }
        }
        MultiEffect {
            anchors.fill: parent
            source: ss
            blurEnabled: true
            blur: fr.amount
            blurMax: 64
            maskEnabled: true
            maskSource: msk
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
        Rectangle { anchors.fill: parent; radius: fr.rad; color: Theme.alpha(Theme.surfaceHigh, fr.tint) }
    }
}
