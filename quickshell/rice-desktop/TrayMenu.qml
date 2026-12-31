import Quickshell
import Quickshell.Widgets
import QtQuick
import "pour.js" as P

// The menu of an app in the tray (right-click its icon), drawn in the shell's Material 3 look: the app's own
// entries (with their submenus, checks and separators) and, at the bottom, Close app, which ends the app that
// runs in the background (rice-tray quit). It grows out of the bar under the icon and closes with Esc, a click
// outside or a click on an entry.
Item {
    id: tmu
    property var ownerBar: null
    property var pal: null
    property var item: null                    // the SystemTrayItem
    property real ax: 0                        // where the icon is (centre, in the bar)
    property bool firstIcon: false
    property bool down: true                   // opens below the bar
    property real areaW: 1920
    property bool open: false
    property real maxH: 420                    // the most it can be tall: a longer menu scrolls
    // the part of the bar it grows out of: the tray icon (ax is its centre), as the cards of the bar grow out of their module
    property var host: null
    property color fill: pal ? pal.surface : "#141414"
    property bool grows: false
    property real joinSpan: 0
    readonly property alias joint: jt
    readonly property alias surface: shape
    property real pageProgress: 1
    property int pageDirection: 1
    function show(it, x, first) {
        const switching = open && item !== it && t > 0.01
        pageDirection = x >= ax ? 1 : -1
        item = it; ax = x; firstIcon = first; stack = []; open = true
        pageMotion.stop()
        pageProgress = switching ? 0 : 1
        if (switching) pageMotion.start()
    }
    SampledMotion {
        id: pageMotion
        target: tmu; property: "pageProgress"; from: 0; to: 1
        frameInterval: 1000 / 60
        duration: Look.ms(240); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph
    }
    function close() { open = false }

    // the menu it shows: the app's menu, or the submenu you went into
    property var stack: []
    readonly property var cur: stack.length > 0 ? stack[stack.length - 1] : (item ? item.menu : null)
    QsMenuOpener { id: op; menu: tmu.cur }
    readonly property var entries: op.children ? op.children.values : []

    // it pours out of the bar the way every card of the bar does (pour.js): from the icon, down and out to both sides,
    // one piece with the bar (Joint.qml), and folds back into it when it closes
    property real t: 0
    onOpenChanged: {
        tA.stop()
        if (joinSpan === 0 && t > 0.01) t = P.turn(t, open, give)
        tA.to = open ? 1 : 0; tA.duration = Math.max(1, open ? Look.ms(480) * (1 - t) : Look.ms(280) * t); tA.start()
    }
    SampledMotion {
        id: tA; target: tmu; property: "t"; easing.type: Easing.Linear
        onFinished: if (!tmu.open) { tmu.item = null; tmu.stack = [] }
    }
    visible: t > 0.01
    readonly property real give: Math.min(1.3, 0.8 * Look.give)
    readonly property real part: joinSpan > 0 && host ? P.islandPart(width, host.hw, host.hw)
        : Math.min(0.97, Math.max(28 / width, 0.38 + 0.62 * Look.broad))
    readonly property real kh: joinSpan > 0 ? P.islandHeight(t) : P.high(t, open, give)
    readonly property real kw: joinSpan > 0 ? P.islandWidth(t, part) : P.wide(t, open, give, part)
    readonly property real fit: P.fit(kw, kh, Look.broad)
    // (at rest: the content is laid out at its full size, so the entries are where they will be from the first moment)
    width: 264
    height: Math.min(col.implicitHeight + 16, maxH)
    Behavior on height {
        enabled: tmu.open && tmu.t > 0.01
        NumberAnimation { duration: Look.ms(180); easing.type: Easing.OutCubic }
    }
    readonly property real menuLeft: firstIcon && joinSpan > 0 && host
        ? Math.min(ax - width / 2 - 6, host.hx - 6) : ax - width / 2
    x: Math.max(8, Math.min(areaW - width - 8, menuLeft))
    Behavior on x {
        enabled: tmu.open && tmu.t > 0.01
        NumberAnimation { duration: Look.ms(240); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph }
    }
    readonly property real w: Math.max(20, width * kw - 2 * P.joinInset(host, t, joinSpan))
    readonly property real h: Math.max(0, height * kh)
    readonly property var islandBox: joinSpan <= 0 || !host ? null
        : P.islandBox(t, width, height, areaW, x + width / 2, x + width / 2,
                      part, P.joinInset(host, t, joinSpan), host.hw)
    Item {
        id: shape
        width: tmu.islandBox ? tmu.islandBox.width : tmu.w; height: tmu.h
        // under its icon at first, and never over the menu's own edges
        readonly property real go: Math.max(0, Math.min(1, (tmu.kw - tmu.part) / (1 - tmu.part)))
        x: { if (tmu.islandBox) return tmu.islandBox.x - tmu.x; const x = (tmu.ax - tmu.x) + (tmu.width / 2 - (tmu.ax - tmu.x)) * go - width / 2; return width > tmu.width ? (tmu.width - width) / 2 : Math.max(0, Math.min(tmu.width - width, x)) }
        y: tmu.down ? 0 : tmu.height - height
        // (Joint of the original V9.1.7: no from/throat here; a card grows out of its host, the menu out of its icon)
        Joint { id: jt; anchors.fill: parent;
            fill: tmu.fill; down: tmu.down; host: tmu.host; at: tmu.x + shape.x
            paintRoot: tmu.ownerBar ? tmu.ownerBar.islandGlass : null
            hostHeight: tmu.ownerBar ? tmu.ownerBar.barH : 0
            grows: tmu.grows; roundedJoin: tmu.joinSpan > 0
            shoulderProgress: tmu.joinSpan > 0 ? P.smooth(tmu.t / 0.66) : -1
            progress: P.clamp(tmu.t / (tmu.joinSpan || 0.6)) }
        MouseArea { anchors.fill: parent }        // clicks inside do not fall through to the desktop
        CardReveal {
            glass: jt
            settledSize: Qt.size(Math.min(tmu.width, tmu.areaW), Math.min(col.implicitHeight + 16, tmu.maxH))
            rounding: tmu.joinSpan > 0 && tmu.t < 0.999 && !Look.sq
            Item {
                id: hold
                x: tmu.joinSpan > 0 ? -shape.x : (shape.width - width) / 2
                y: tmu.down ? 0 : shape.height - height
                width: tmu.width; height: tmu.height
                opacity: tmu.joinSpan > 0 ? 1 : P.seen(tmu.kw, tmu.kh, tmu.open, Look.broad)
                scale: tmu.joinSpan > 0 ? 1 : tmu.fit
                transformOrigin: tmu.down ? Item.Top : Item.Bottom
    Column {
        id: col
        x: 8 + 14 * tmu.pageDirection * (1 - tmu.pageProgress); y: 8; width: tmu.width - 16
        opacity: tmu.pageProgress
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
            height: Math.max(0, Math.min(menuHeight, tmu.maxH - 16 - 52 - 44 - 9 - 3 * col.spacing))
            clip: true
            contentHeight: menuHeight
            boundsBehavior: Flickable.StopAtBounds
            interactive: menuHeight > height
            spacing: 2
            model: tmu.entries
            delegate: Item {
                id: en
                required property var modelData
                required property int index
                readonly property var e: modelData
                width: fl.width
                height: e.isSeparator ? 9 : 40
                // The island viewport reveals rows in place; other bar styles keep their existing fade.
                opacity: tmu.joinSpan > 0 ? 1 : Math.max(0, Math.min(1, (tmu.t - 0.15 - Math.min(index, 10) * 0.015) / 0.25))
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
                    enabled: tmu.open && !en.e.isSeparator && en.e.enabled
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
        Rectangle { width: parent.width - 24; x: 12; height: 1; color: tmu.pal ? tmu.pal.line : "#333"; visible: tmu.entries.length > 0 }
        // end the app
        Item {
            width: parent.width; height: 44
            Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : (14); color: Look.bad; opacity: qm.containsMouse ? 0.16 : 0
                Behavior on opacity { NumberAnimation { duration: 140 } } }
            Row { x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                MIcon { anchors.verticalCenter: parent.verticalCenter; size: 18; name: "close"; glyph: ""; color: Look.bad }
                Text { anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Close app"); color: Look.bad; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium } }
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
    }
}
