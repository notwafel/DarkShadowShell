import QtQuick

// Files: the box you drag on the empty space to choose files (Ctrl adds to what is chosen). It scrolls when it
// reaches the top or the bottom. A right click on the empty space: the folder's menu.
MouseArea {
    id: b
    property var view
    property var fv
    readonly property var fa: fv.fa
    readonly property bool isGrid: view.cellWidth !== undefined
    parent: view.contentItem
    z: -1
    x: 0
    y: view.originY
    width: view.width
    height: Math.max(view.contentHeight + view.bottomMargin + (isGrid ? 0 : 40), view.height + Math.abs(view.originY))
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    preventStealing: true
    // V7.44: the corners are kept in the view's own coordinates (not the content's): the box stays where the pointer
    // is while the files scroll underneath it, and the picture of it can sit above the files
    property point a: Qt.point(0, 0)
    property point p: Qt.point(0, 0)
    property bool on: false
    property bool add: false
    property var base: ({})
    onPressed: function(m) {
        b.fa.forceActiveFocus()
        if (m.button !== Qt.LeftButton) return
        add = (m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) !== 0
        base = add ? Object.assign({}, b.fa.sel) : ({})
        if (!add) b.fa.clearSel()
        a = b.view.mapFromItem(b, m.x, m.y)
        p = a
        on = false
    }
    onPositionChanged: function(m) {
        if (!(pressedButtons & Qt.LeftButton)) return
        p = b.view.mapFromItem(b, m.x, m.y)
        if (!on && Math.abs(p.x - a.x) + Math.abs(p.y - a.y) > 6) on = true
        if (on) pick()
    }
    onReleased: on = false
    onClicked: function(m) { if (m.button === Qt.RightButton) b.fv.bgMenu(b, m) }
    // V7.44: every file the box touches, taken from the finished tiles themselves, so the drawer's margins, the cell
    // size and the list columns cannot put the selection one column off (the old index arithmetic did)
    function pick() {
        const q0 = b.view.contentItem.mapFromItem(b.view, Math.min(a.x, p.x), Math.min(a.y, p.y))
        const q1 = b.view.contentItem.mapFromItem(b.view, Math.max(a.x, p.x), Math.max(a.y, p.y))
        const kids = b.view.contentItem.children, idx = []
        for (let k = 0; k < kids.length; k++) {
            const it = kids[k]
            if (it.filePath === undefined || it.index === undefined) continue
            const tl = it.mapToItem(b.view.contentItem, 0, 0)
            if (tl.x < q1.x && tl.x + it.width > q0.x && tl.y < q1.y && tl.y + it.height > q0.y) idx.push(it.index)
        }
        b.fa.selectSet(idx, add, base)
    }
    Timer {
        interval: 30
        repeat: true
        running: b.on
        onTriggered: {
            const v = b.view, edge = 36
            let d = 0
            if (b.p.y < edge) d = -Math.min(24, (edge - b.p.y) / 2)
            else if (b.p.y > v.height - edge) d = Math.min(24, (b.p.y - v.height + edge) / 2)
            if (d === 0) return
            const max = Math.max(v.originY, v.contentHeight + v.originY - v.height + v.bottomMargin)
            const ny = Math.max(v.originY, Math.min(max, v.contentY + d))
            if (ny === v.contentY) return
            v.contentY = ny
            b.pick()
        }
    }
    // the box is a child of the view itself, above the whole file list (a child of the content item could never be
    // trusted to paint over the tiles and the cells' own mouse areas)
    Rectangle {
        parent: b.view
        z: 100
        visible: b.on
        x: Math.min(b.a.x, b.p.x)
        y: Math.min(b.a.y, b.p.y)
        width: Math.abs(b.p.x - b.a.x)
        height: Math.abs(b.p.y - b.a.y)
        radius: Theme.sq ? 0 : (6)
        color: Theme.alpha(Theme.primary, 0.14)
        border.width: 1
        border.color: Theme.alpha(Theme.primary, 0.7)
    }
}