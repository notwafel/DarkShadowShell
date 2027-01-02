import QtQuick

// V10, the side of the Material window (Appearance > Look of Settings): the button that folds it, the logo and the name, your account,
// the search (shell.qml puts it here), and every page in a plain list under the name of its group.
Item {
    id: ms
    property var win
    signal faceAsked()
    property int faceRev: 0
    readonly property bool slim: win.slim
    readonly property int rowH: 40
    readonly property int capH: 36
    // the list: a name for every group that has more than one page, then its pages
    readonly property var rows: {
        const out = []
        let y = 0
        for (const g of win.rail) {
            if (g.pages.length > 1 || g.gid === "tools") { if (!slim) { out.push({ cap: g.name, page: -1, y: y }); y += capH } else if (out.length) y += 10 }
            else if (slim && out.length) y += 10
            for (const p of g.pages) { out.push({ cap: "", page: p, y: y }); y += rowH }
        }
        return out
    }
    readonly property real listH: rows.length ? rows[rows.length - 1].y + rowH : 0
    readonly property var cur: rows.find(r => r.page === win.page) || null
    function rectOf(i) { const r = rows.find(x => x.page === i); return { x: list.x + 10, y: list.y + (r ? r.y : 0) - list.contentY, w: ms.width - 20, h: rowH } }

    component Round: Rectangle {
        id: rb
        property string sym: ""
        property string gl: ""
        signal hit()
        width: 40; height: 40; radius: M3.sq ? 0 : M3.rk * (rbm.pressed ? 13 : 20)
        color: rbm.containsMouse ? M3.veil(0.1) : "transparent"
        Behavior on radius { NumberAnimation { duration: 160 } }
        Behavior on color { ColorAnimation { duration: 140 } }
        Icon { anchors.centerIn: parent; name: rb.sym; glyph: rb.gl; size: 22; color: M3.ink }
        MouseArea { id: rbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); rb.hit() } }
    }
    Round { id: fold; visible: ms.win.width >= 900; x: ms.slim ? (ms.width - 40) / 2 : 14; y: 18; sym: "menu"; gl: "\uf0c9"; onHit: Prefs.setFolded(!Prefs.folded) }

    Item {
        visible: !ms.slim
        x: 62; y: 16; width: ms.width - 74; height: 44
        AtomLogo { id: logo; anchors.verticalCenter: parent.verticalCenter; size: 36; extras: false; running: ms.win.visible && Prefs.moves }
        Column {
            x: 46; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x; spacing: 0
            T { kind: "title"; width: parent.width; elide: Text.ElideRight; text: "DarkShadowShell"; font.pixelSize: 15; font.weight: Font.Bold }
            T { width: parent.width; elide: Text.ElideRight; text: I18n.t("Settings"); font.pixelSize: 12; color: M3.inkDim }
        }
    }

    // you: a click changes your picture
    Rectangle {
        id: acc
        x: ms.slim ? (ms.width - width) / 2 : 12; y: ms.slim && !fold.visible ? 18 : 72
        width: ms.slim ? 50 : ms.width - 24; height: ms.slim ? 50 : 60; radius: M3.sq ? 0 : M3.rk * (am.pressed ? 16 : height / 2 > 25 && ms.slim ? 25 : 22)
        color: am.containsMouse ? M3.cardHi : M3.card
        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on radius { NumberAnimation { duration: 180 } }
        Item {
            id: face
            x: ms.slim ? 5 : 10; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40
            Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * 20; color: M3.primary }
            T { anchors.centerIn: parent; text: ms.win.userName.length ? ms.win.userName[0].toUpperCase() : "?"; font.pixelSize: 17; font.bold: true; color: M3.inkPrimary }
            RoundImage { id: fi; anchors.fill: parent; source: "file://" + ms.win.home + "/.face"; visible: ok }
        }
        Column {
            visible: !ms.slim
            x: 62; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 62 - 34; spacing: 0
            T { width: parent.width; elide: Text.ElideRight; text: ms.win.userName.length ? ms.win.userName[0].toUpperCase() + ms.win.userName.slice(1) : ""; font.pixelSize: 15; font.weight: Font.DemiBold }
            T { width: parent.width; elide: Text.ElideRight; text: ms.win.osName || ms.win.userName; font.pixelSize: 12; color: M3.inkDim }
        }
        Icon { visible: !ms.slim; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; name: "chevron_right"; glyph: "\uf054"; size: 18; color: M3.inkDim }
        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); ms.faceAsked() } }
    }
    onFaceRevChanged: { fi.source = ""; fi.source = "file://" + win.home + "/.face" }

    Flickable {
        id: list
        y: ms.slim ? acc.y + acc.height + 14 : 200
        width: parent.width; height: parent.height - y - foot.height - 6
        contentWidth: width; contentHeight: ms.listH + 10
        clip: true; boundsBehavior: Flickable.StopAtBounds
        WheelScroll { id: wh; flick: list }
        Behavior on contentY { enabled: !list.dragging && !list.flicking && !wh.active; NumberAnimation { duration: M3.d(380); easing.type: Easing.OutCubic } }
        function keep() { const r = ms.cur; if (!r) return; const a = r.y - 50, b = r.y + ms.rowH + 50; let y = contentY; if (b > y + height) y = b - height; if (a < y) y = a; contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), y)) }
        Connections { target: ms.win; function onPageChanged() { Qt.callLater(list.keep) } function onSlimChanged() { Qt.callLater(list.keep) } }
        Component.onCompleted: Qt.callLater(keep)
        // the one you are on: a soft pill that glides to it
        Rectangle {
            visible: ms.cur !== null
            x: 10; width: ms.width - 20; height: ms.rowH - 2; y: ms.cur ? ms.cur.y + 1 : 0; radius: M3.sq ? 0 : M3.rk * 19
            color: M3.secondaryContainer
            Behavior on y { NumberAnimation { duration: M3.d(M3.bouncy ? 440 : 320); easing.type: M3.springy; easing.overshoot: 0.8 * Prefs.bounce } }
        }
        Repeater {
            model: ms.rows
            delegate: Item {
                id: it
                required property var modelData
                readonly property bool cap: modelData.page < 0
                readonly property bool on: !cap && ms.win.page === modelData.page
                y: modelData.y; width: ms.width; height: cap ? ms.capH : ms.rowH
                T { visible: it.cap; x: 24; y: 13; width: parent.width - 40; elide: Text.ElideRight; text: it.cap ? I18n.t(it.modelData.cap) : ""; font.pixelSize: 12; font.weight: Font.DemiBold; color: M3.inkDim }
                Rectangle { visible: !it.cap; x: 10; y: 1; width: parent.width - 20; height: ms.rowH - 2; radius: M3.sq ? 0 : M3.rk * 19; color: M3.veil(0.07); opacity: im.containsMouse && !it.on ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 130 } } }
                Icon { visible: !it.cap; x: ms.slim ? (ms.width - width) / 2 : 24; anchors.verticalCenter: parent.verticalCenter; name: it.cap ? "" : ms.win.symOf(it.modelData.page); glyph: it.cap ? "" : ms.win.pages[it.modelData.page].icon; size: 19
                    color: it.on ? M3.inkSecondaryC : M3.ink; Behavior on color { ColorAnimation { duration: 180 } } }
                T { visible: !it.cap && !ms.slim; x: 56; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 72; elide: Text.ElideRight; text: it.cap ? "" : I18n.t(ms.win.pages[it.modelData.page].name)
                    font.pixelSize: 14; font.weight: it.on ? Font.DemiBold : Font.Medium; color: it.on ? M3.inkSecondaryC : M3.ink }
                MouseArea { id: im; anchors.fill: parent; enabled: !it.cap; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ms.win.page = it.modelData.page
                    onContainsMouseChanged: if (ms.slim) ms.win.tipAt(containsMouse ? it.modelData.page : -1, it.mapToItem(ms, 0, 0).y) }
            }
        }
    }
    // what you changed, and a click that puts it back (the page Changes)
    Item {
        id: foot
        visible: !ms.slim; anchors.bottom: parent.bottom; width: parent.width; height: visible ? 46 : 0
        T { id: ft; x: 24; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("Undo changes"); font.pixelSize: 13; font.weight: Font.DemiBold; color: M3.light ? "#b3261e" : "#ff8a80"; opacity: fm.containsMouse ? 0.75 : 1 }
        MouseArea { id: fm; x: 14; width: ft.implicitWidth + 20; height: parent.height; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ms.win.page = 73 }
    }
}
