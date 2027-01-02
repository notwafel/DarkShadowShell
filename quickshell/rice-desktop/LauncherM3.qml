import Quickshell
import QtQuick
import "pour.js" as P

// How the launcher looks (V9.1.2, made anew). Launcher.qml finds things and owns the window; this file draws them.
//   from the bar   with the Flow bar it is one piece with it: it pours out of the middle like the battery or the Bluetooth card
//   Drawer         a rail of kinds on the left (one highlight glides along it), your most used apps, and all apps A to Z
//   Spotlight      only the search bar, and a list that grows and shrinks under it
//   Side sheet     the drawer as a tall panel at the edge of the screen
// While you type, the chosen thing has its own card on the right: a big icon, what it is and what you can do with it.
// It is quick because nothing is made while it opens: the lists are ready before, and only the whole card moves.
Item {
    id: m3
    property var ln: null
    property var pal: null
    anchors.fill: parent

    readonly property alias card: shape
    readonly property alias input: input
    readonly property bool home: ln.query.trim() === ""
    readonly property bool spot: ln.lay === "spotlight"
    readonly property bool side: ln.lay === "side"
    readonly property bool drawer: !spot
    readonly property bool hug: ln.hug
    readonly property bool compactMotion: spot && !hug
    readonly property bool up: ln.up                    // it grows upwards (a bar at the bottom, or placed there)
    readonly property real w0: ln.rs.width || 620
    readonly property real cw: side ? Math.max(460, Math.min(580, w0 - 100)) : (spot ? Math.max(560, Math.min(1000, w0 + 60)) : Math.max(680, Math.min(1120, w0 + 140)))
    readonly property int headH: 84
    readonly property int footH: 40
    readonly property real spotH: listV.count > 0 ? Math.min(ln.nlines * 58 + 28, listV.contentHeight + 6) : (home ? 0 : 130)
    readonly property real bodyMax: side ? (ln.screen ? ln.screen.height : 1080) - 2 * ln.padY - headH - footH : ln.nlines * 58 + 28
    readonly property real bodyH: spot ? spotH : bodyMax
    readonly property real fullMax: headH + bodyMax + footH
    property real bodyShown: bodyH
    Behavior on bodyShown { enabled: m3.spot && m3.t > 0.99; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    readonly property real fullH: headH + bodyShown + footH
    readonly property int railW: 62
    readonly property int cols: Math.max(4, Math.floor((cw - railW - 30) / (side ? 96 : 104)))
    readonly property bool panel: !home && !side && cw > 620 && sel !== null
    readonly property var sel: ln.results.length > 0 && ln.cur < ln.results.length ? ln.results[ln.cur] : null

    // ---------- opening and closing: t runs evenly, the shape eases on its own ----------
    property real t: 0
    SampledMotion { id: tA; target: m3; property: "t"; easing.type: Easing.Linear }
    function run(v, ms) { tA.stop(); tA.from = t; tA.to = v; tA.duration = Math.max(1, ms * Math.abs(v - t)); tA.start(); Look.hush(ms + 80) }
    Connections {
        target: ln
        function onOpenChanged() {
            tA.stop()
            const ms = m3.compactMotion ? (ln.open ? 300 : 200)
                : ln.open ? (m3.hug ? 336 : 252) : (m3.hug ? 196 : 168)
            m3.run(ln.open ? 1 : 0, Look.ms(ms))
        }
    }
    readonly property real soft: P.smooth(t)
    readonly property real kh: hug ? soft : 1
    readonly property real kw: hug && ln.bar.notch ? 0.6 + 0.4 * soft : 1
    // A small damped settle after the card reaches full size. Keep attached cards on their seam.
    readonly property real shake: {
        const p = P.clamp((t - 0.72) / 0.28)
        return !compactMotion && !hug && !side ? 2 * Math.min(1, Look.give) * Math.sin(2 * Math.PI * p) * Math.pow(1 - p, 2) : 0
    }

    readonly property real growScale: compactMotion ? 0.94 + 0.06 * soft
        : 0.96 + 0.04 * P.back(t, Math.min(0.55, 0.4 * Look.give))

    Item {
        id: shape
        width: Math.max(20, m3.cw * m3.kw)
        height: Math.max(0, m3.fullH * m3.kh)
        x: m3.side ? ln.padX - (m3.cw + 40) * (1 - m3.soft) : (m3.width - width) / 2
        y: m3.side ? ln.padY : (m3.up ? m3.height - height - ln.padEdge : ln.padEdge)
        visible: ln.mapped || m3.t > 0
        opacity: m3.soft
        scale: m3.hug || m3.side ? 1 : m3.growScale
        transform: Translate { x: m3.shake }
        transformOrigin: m3.compactMotion ? Item.Center : ln.atTop ? Item.Top : ln.atEnd ? Item.Bottom : Item.Center
        readonly property var skin: [bg, earL, earR]        // (NiriBlur.qml)
        Rectangle {
            id: bg
            anchors.fill: parent
            readonly property real r: Look.sq ? 0 : Look.rk * Math.min(height / 2, width / 2, 32)
            topLeftRadius: m3.hug && !m3.up ? 0 : r; topRightRadius: topLeftRadius
            bottomLeftRadius: m3.hug && m3.up ? 0 : r; bottomRightRadius: bottomLeftRadius
            color: m3.hug ? ln.hugFill : m3.pal.surface
            border.width: m3.hug ? 0 : 1; border.color: m3.pal.line
            Fog { under: bg; r: bg.r; flatT: m3.hug && !m3.up; flatB: m3.hug && m3.up }
            Skin { r: bg.r; edge: !m3.hug; live: true }
            Frame { }
        }
        readonly property real er: m3.hug && !(ln.bar && ln.bar.notch) ? Look.rk * Math.min(22, height * 0.5) : 0
        Ear { id: earL; visible: m3.hug && !Look.sq; r: shape.er; fill: ln.hugFill; turn: m3.up ? 2 : 1; x: -r; y: m3.up ? shape.height - r : 0 }
        Ear { id: earR; visible: m3.hug && !Look.sq; r: shape.er; fill: ln.hugFill; turn: m3.up ? 3 : 0; x: shape.width; y: m3.up ? shape.height - r : 0 }
        // Christmas (Fest.qml): lights along the edge that hangs free, snow on the one on top
        Loader {
            active: Fest.launcher && Fest.lights !== "" && ln.visible && !m3.side
            x: 22; width: parent.width - 44; y: m3.up ? -29 : parent.height - 5
            opacity: Math.max(0, Math.min(1, (m3.kh - 0.7) / 0.3))
            sourceComponent: FairyLights { up: m3.up }
        }
        Loader { active: Fest.launcher && Fest.caps && ln.visible && !m3.hug && !Look.sq; width: parent.width; sourceComponent: SnowCap { r: bg.r; size: 0.8 } }
        Pourer { bar: ln.bar; on: m3.hug && ln.visible; sx: ln.spot.x - ln.padX + shape.x; w: shape.width; h: shape.height; skin: shape.skin }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: { ln.ctx = null; ln.qs = false } }

        Item {
            anchors.fill: parent
            clip: true
            Loader {
                active: Fest.launcher && Fest.snow !== ""
                asynchronous: true
                anchors.fill: parent
                sourceComponent: Snowfall { strong: 0.42; speed: 0.8; running: ln.visible }
            }
            // everything is as big as the shape has room for, so nothing is ever cut off
            Item {
                id: card
                x: (shape.width - width) / 2; y: m3.up ? shape.height - height : 0
                width: m3.cw; height: m3.fullH

                // ---------- the search ----------
                Rectangle {
                    id: bar
                    x: 14; y: 14; width: parent.width - 28; height: 58; radius: Look.sq ? 0 : Look.rk * 29
                    color: m3.pal.card
                    Rectangle { x: 7; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44; radius: Look.sq ? 0 : Look.rk * (m3.home ? 22 : 14); color: m3.pal.container
                        Behavior on radius { enabled: m3.t > 0.99; NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                        Loader { z: 2; active: Fest.launcher && Fest.hats; sourceComponent: Hat { size: 44 } }
                        MIcon { anchors.centerIn: parent; size: 21; name: ln.query.indexOf(":") === 0 ? "mood" : ln.query.indexOf("/") === 0 ? "folder" : "search"; glyph: ""; color: m3.pal.inkContainer } }
                    TextInput {
                        id: input
                        x: 64; width: parent.width - x - tools.width - 14; anchors.verticalCenter: parent.verticalCenter
                        text: ln.query
                        color: m3.pal.fg; selectionColor: m3.pal.primary; selectedTextColor: m3.pal.inkPrimary
                        font.family: Fonts.main; font.pixelSize: 18
                        clip: true
                        onTextChanged: { if (text !== ln.query) { ln.query = text; if (activeFocus) Sfx.play("type") } }
                        Keys.onPressed: function(e) { ln.keyNav(e, input) }
                        Text { visible: input.text.length === 0; anchors.verticalCenter: parent.verticalCenter; width: parent.width; elide: Text.ElideRight
                            text: Tr.t("Apps, files, sums, what the shell can do ..."); font: input.font; color: m3.pal.dim }
                    }
                    Row {
                        id: tools
                        anchors.right: parent.right; anchors.rightMargin: 7; anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        RoundBtn { visible: !m3.home; sym: "close"; onPicked: { ln.query = ""; input.forceActiveFocus() } }
                        RoundBtn { sym: "tune"; on: ln.qs; onPicked: { ln.ctx = null; ln.qs = !ln.qs } }
                    }
                }

                // ---------- before you type: the rail and the apps ----------
                Item {
                    id: homeV
                    y: m3.headH; width: parent.width; height: m3.bodyMax
                    visible: m3.drawer && opacity > 0.01
                    opacity: m3.home ? 1 : 0
                    Behavior on opacity { enabled: m3.t > 0.99; NumberAnimation { duration: 140 } }

                    Flickable {
                        id: rail
                        x: 14; width: m3.railW - 10; height: parent.height
                        contentHeight: railC.height; clip: true; boundsBehavior: Flickable.StopAtBounds
                        SmoothWheel { flick: rail }
                        // the highlight: there once, and it glides
                        Rectangle {
                            width: 52; height: 46; radius: Look.sq ? 0 : Look.rk * 23; color: m3.pal.primary
                            y: Math.max(0, ln.cats.findIndex(function(c) { return c.id === ln.cat })) * 50
                            Behavior on y { enabled: m3.t > 0.99; NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
                        }
                        Column {
                            id: railC
                            spacing: 4
                            Repeater {
                                model: ln.cats
                                delegate: Item {
                                    id: ch
                                    required property var modelData
                                    readonly property bool on: ln.cat === modelData.id
                                    width: 52; height: 46
                                    Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 23; color: chm.containsMouse && !ch.on ? m3.pal.card : "transparent" }
                                    MIcon { anchors.centerIn: parent; size: 21; name: ch.modelData.sym || "apps"; glyph: ""; color: ch.on ? m3.pal.inkPrimary : m3.pal.dim
                                        Behavior on color { enabled: m3.t > 0.99; ColorAnimation { duration: 180 } } }
                                    MouseArea { id: chm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: { ln.cat = ch.modelData.id; input.forceActiveFocus() } }
                                }
                            }
                        }
                    }

                    Flickable {
                        id: apps
                        x: 14 + m3.railW; width: parent.width - x - 14; height: parent.height
                        contentHeight: gridT.y + 30 + Math.ceil(ln.results.length / m3.cols) * m3.cellH + 8
                        clip: true; interactive: false; boundsBehavior: Flickable.StopAtBounds
                        SmoothWheel { id: gridA; flick: apps; step: 200 }
                        // the ones you use most, on a card of their own
                        Rectangle {
                            id: freqBox
                            readonly property bool on: ln.cat === "" && ln.freqList.length > 0
                            visible: on
                            width: parent.width; height: on ? 118 : 0; radius: Look.sq ? 0 : Look.rk * 28; color: m3.pal.card
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter; y: 10
                                Repeater {
                                    model: freqBox.on ? ln.freqList.slice(0, m3.cols) : []
                                    delegate: Item {
                                        id: fq
                                        required property var modelData
                                        width: (apps.width - 16) / m3.cols; height: 98
                                        Rectangle { anchors.fill: parent; anchors.margins: 2; radius: Look.sq ? 0 : Look.rk * 22; color: m3.pal.cardHi; opacity: fqm.containsMouse ? 1 : 0; Behavior on opacity { enabled: m3.t > 0.99; NumberAnimation { duration: 120 } } }
                                        AppIcon { anchors.horizontalCenter: parent.horizontalCenter; y: 10; size: 54
                                            name: fq.modelData.icon || ""; keys: [fq.modelData.id, fq.modelData.name]; look: ln.iLook; shape: ln.iShape; colors: m3.pal
                                            hover: fqm.containsMouse; pressed: fqm.pressed }
                                        Text { x: 4; y: 72; width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                            text: fq.modelData.name; color: m3.pal.fg; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium }
                                        MouseArea { id: fqm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton
                                            onClicked: function(m) { if (m.button === Qt.RightButton) ln.menuFor(fq.modelData, mapToItem(m3, m.x, m.y)); else ln.activate(fq.modelData) } }
                                    }
                                }
                            }
                        }
                        Text { id: gridT; x: 8; y: freqBox.height + (freqBox.on ? 14 : 4); height: 24; verticalAlignment: Text.AlignVCenter
                            text: { const c = ln.cats.find(function(x) { return x.id === ln.cat }); return Tr.t(c && c.id !== "" ? c.name : "All apps") }
                            color: m3.pal.primary; font.family: Fonts.title; font.pixelSize: 15; font.weight: Font.DemiBold }
                        Text { anchors.right: parent.right; anchors.rightMargin: 8; y: gridT.y; height: 24; verticalAlignment: Text.AlignVCenter; text: ln.results.length
                            color: m3.pal.dim; font.family: Fonts.numbers; font.pixelSize: 12 }
                        // the chosen one
                        Rectangle {
                            visible: ln.results.length > 0
                            width: m3.cellW - 6; height: m3.cellH - 6; radius: Look.sq ? 0 : Look.rk * 26; color: m3.pal.container
                            x: ln.cur % m3.cols * m3.cellW + 3; y: grid.y + Math.floor(ln.cur / m3.cols) * m3.cellH + 3
                            Behavior on x { enabled: m3.t > 0.99; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                            Behavior on y { enabled: m3.t > 0.99; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        }
                        // only what is in sight (and a row more) is there: the rows are taken again while you scroll
                        Item {
                            id: grid
                            y: gridT.y + 30; width: parent.width
                            readonly property int per: m3.cols * (Math.ceil(apps.height / m3.cellH) + 2)
                            readonly property int from: Math.max(0, Math.floor((apps.contentY - y) / m3.cellH)) * m3.cols
                            Repeater {
                                model: grid.per
                                delegate: Item {
                                    id: cell
                                    required property int index
                                    // its place in the list: the same delegate shows another app once its row has left at the top
                                    readonly property int at: index + Math.ceil((grid.from - index) / grid.per) * grid.per
                                    readonly property var r: ln.homeList.length > at ? ln.homeList[at] : null
                                    readonly property bool sel: at === ln.cur
                                    visible: r !== null
                                    x: at % m3.cols * m3.cellW; y: Math.floor(at / m3.cols) * m3.cellH; width: m3.cellW; height: m3.cellH
                                    AppIcon { anchors.horizontalCenter: parent.horizontalCenter; y: 13; size: 46
                                        name: cell.r ? cell.r.icon || "" : ""; keys: cell.r ? [cell.r.id, cell.r.name] : []; look: ln.iLook; shape: ln.iShape; colors: m3.pal
                                        hover: cell.sel; pressed: cm.pressed }
                                    Text { x: 6; y: 67; width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap; lineHeight: 0.9
                                        text: cell.r ? cell.r.name : ""; color: cell.sel ? m3.pal.inkContainer : m3.pal.fg; font.family: Fonts.main; font.pixelSize: 12; font.weight: cell.sel ? Font.DemiBold : Font.Normal }
                                    MIcon { visible: !!cell.r && ln.isFav(cell.r.id); x: parent.width / 2 + 16; y: 8; size: 13; name: "star"; glyph: ""; color: m3.pal.primary }
                                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        onPositionChanged: function(m) { if (!ln.pointerMoved(cm, m)) return; ln.noScroll = true; ln.cur = cell.at; ln.noScroll = false }
                                        onClicked: function(m) { if (m.button === Qt.RightButton) ln.menuFor(cell.r, mapToItem(m3, m.x, m.y)); else ln.activate(cell.r) } }
                                }
                            }
                        }
                    }
                    Text { visible: m3.home && ln.results.length === 0; anchors.centerIn: apps; text: Tr.t("No apps here"); color: m3.pal.dim; font.family: Fonts.main; font.pixelSize: 14 }
                }

                // ---------- while you type: what it found ----------
                ListView {
                    id: listV
                    reuseItems: true
                    readonly property bool searching: m3.spot && ln.open && !m3.home && count > 0
                    property real reveal: 1
                    onSearchingChanged: {
                        resultReveal.stop()
                        if (searching) resultReveal.start()
                        else reveal = 1
                    }
                    NumberAnimation {
                        id: resultReveal
                        target: listV; property: "reveal"; from: 0; to: 1
                        duration: Look.ms(111); easing.type: Easing.OutCubic
                    }
                    transform: Translate { y: -6 * (1 - listV.reveal) }
                    x: 14; y: m3.headH; width: parent.width - 28 - (m3.panel ? side2.width + 12 : 0); height: m3.bodyMax
                    visible: opacity > 0.01
                    opacity: m3.home && m3.drawer ? 0 : reveal
                    Behavior on opacity { enabled: m3.drawer && m3.t > 0.99; NumberAnimation { duration: 140 } }
                    clip: true; interactive: false; boundsBehavior: Flickable.StopAtBounds
                    model: m3.home && m3.drawer ? [] : ln.results
                    currentIndex: ln.cur
                    highlightFollowsCurrentItem: false
                    SmoothWheel { id: listA; flick: listV; step: 190 }
                    // one highlight for all of them: it goes to the chosen row
                    highlight: Rectangle {
                        readonly property Item it: listV.currentItem
                        z: 0; width: listV.width; radius: Look.sq ? 0 : Look.rk * 24; color: m3.pal.container
                        y: it ? it.y + it.head + 2 : 0; height: it ? it.height - it.head - 4 : 0
                        Behavior on y { enabled: m3.t > 0.99; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    }
                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool sel: index === ln.cur
                        readonly property bool sum: modelData.kind === "calc"
                        readonly property bool first: index === 0 || (ln.results[index - 1] || {}).kind !== modelData.kind
                        readonly property real head: first ? 28 : 0
                        width: listV.width; height: head + (sum ? 72 : 56)
                        Text { visible: row.first; x: 12; y: 7; text: Tr.t(m3.home ? "Suggested" : ln.groupName(row.modelData.kind)); color: m3.pal.primary; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold }
                        ResIcon { id: ri; x: 12; y: row.head + (parent.height - row.head - height) / 2; size: 38; r: row.modelData; sel: row.sel }
                        Column {
                            x: ri.x + ri.width + 14; width: parent.width - x - 14; y: row.head + (parent.height - row.head - height) / 2; spacing: 1
                            Text { width: parent.width; elide: Text.ElideRight; text: row.modelData.name; color: row.sel ? m3.pal.inkContainer : m3.pal.fg
                                font.family: Fonts.main; font.pixelSize: row.sum ? 23 : 15; font.weight: row.sum || row.sel ? Font.DemiBold : Font.Medium }
                            Text { visible: text !== ""; width: parent.width; elide: Text.ElideMiddle; text: row.modelData.sub || ""; color: row.sel ? Qt.alpha(m3.pal.inkContainer, 0.72) : m3.pal.dim; font.family: Fonts.main; font.pixelSize: 12 }
                        }
                        MouseArea { id: rowM; anchors.fill: parent; anchors.topMargin: row.head; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onPositionChanged: function(m) { if (!ln.pointerMoved(rowM, m)) return; ln.noScroll = true; ln.cur = row.index; ln.noScroll = false }
                            onClicked: function(m) { if (m.button === Qt.RightButton) ln.menuFor(row.modelData, mapToItem(m3, m.x, m.y)); else ln.activate(row.modelData) } }
                    }
                }

                // ---------- the chosen one, big, and what you can do with it ----------
                Rectangle {
                    id: side2
                    visible: m3.panel
                    width: Math.round(parent.width * 0.36); x: parent.width - width - 14; y: m3.headH; height: m3.spot ? Math.min(m3.bodyShown - 4, dc.implicitHeight + 44) : m3.bodyMax
                    radius: Look.sq ? 0 : Look.rk * 28; color: m3.pal.card; clip: true
                    readonly property var r: m3.sel
                    readonly property bool pict: !!r && r.kind === "file" && /\.(png|jpe?g|webp|gif|bmp)$/i.test(r.name)
                    Column {
                        id: dc
                        x: 16; y: 22; width: parent.width - 32; spacing: 10
                        ResIcon { visible: !side2.pict; anchors.horizontalCenter: parent.horizontalCenter; size: 84; r: side2.r; big: true }
                        // a picture shows itself
                        Image { visible: side2.pict; width: parent.width; height: visible ? 130 : 0; asynchronous: true; fillMode: Image.PreserveAspectFit; sourceSize.width: 400
                            source: side2.pict ? "file://" + String(side2.r.path).split("/").map(encodeURIComponent).join("/") : "" }
                        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WrapAtWordBoundaryOrAnywhere; maximumLineCount: 2; elide: Text.ElideRight; text: side2.r ? side2.r.name : ""
                            color: m3.pal.fg; font.family: Fonts.title; font.pixelSize: 18; font.weight: Font.DemiBold }
                        Text { visible: text !== ""; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WrapAtWordBoundaryOrAnywhere; maximumLineCount: 3; elide: Text.ElideRight; text: side2.r ? side2.r.sub || "" : ""
                            color: m3.pal.dim; font.family: Fonts.main; font.pixelSize: 12 }
                        Item { width: 1; height: 2 }
                        Column {
                            width: parent.width; spacing: 4
                            Repeater {
                                model: ln.acts
                                delegate: Rectangle {
                                    id: ac
                                    required property var modelData
                                    required property int index
                                    readonly property bool on: ln.act === index
                                    width: dc.width; height: 40; radius: Look.sq ? 0 : Look.rk * (on ? 14 : 20)
                                    color: on ? m3.pal.primary : (acm.containsMouse ? m3.pal.cardHi : "transparent")
                                    Behavior on radius { enabled: m3.t > 0.99; NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                                    MIcon { x: 13; anchors.verticalCenter: parent.verticalCenter; size: 17; name: ac.modelData.sym; glyph: ""; color: ac.on ? m3.pal.inkPrimary : m3.pal.primary }
                                    Text { x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - (ac.on ? 30 : 10); elide: Text.ElideRight; text: ac.modelData.name; color: ac.on ? m3.pal.inkPrimary : m3.pal.fg
                                        font.family: Fonts.main; font.pixelSize: 13; font.weight: ac.on ? Font.DemiBold : Font.Medium }
                                    Text { visible: ac.on; anchors.right: parent.right; anchors.rightMargin: 13; anchors.verticalCenter: parent.verticalCenter; text: "↵"; color: m3.pal.inkPrimary; font.pixelSize: 14 }
                                    MouseArea { id: acm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ln.doAct(ac.index) }
                                }
                            }
                        }
                    }
                }
                Column {
                    visible: !m3.home && ln.results.length === 0
                    anchors.horizontalCenter: parent.horizontalCenter; y: m3.headH + m3.bodyH / 2 - 40; spacing: 10
                    Blob { anchors.horizontalCenter: parent.horizontalCenter; width: 56; height: 56; kind: "cookie"; color: m3.pal.container }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.t("Nothing found"); color: m3.pal.dim; font.family: Fonts.main; font.pixelSize: 14 }
                }

                // ---------- the keys ----------
                Row {
                    x: 24; anchors.bottom: parent.bottom; anchors.bottomMargin: 11
                    spacing: 14
                    Repeater {
                        model: m3.home ? (m3.side ? [["↵", "Open"], ["Ctrl D", "Favorite"], ["Ctrl Tab", "Kinds"]] : [["↵", "Open"], ["Ctrl Tab", "Kinds"], ["Ctrl D", "Favorite"], [":", "Emoji"], ["/", "Files"], ["2+2", "Sums"]])
                                       : [["↵", "Open"], ["→", "More"], ["Ctrl D", "Favorite"], ["Esc", "Close"]]
                        delegate: Row {
                            required property var modelData
                            spacing: 6
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: kt.implicitWidth + 12; height: 20; radius: Look.sq ? 0 : Look.rk * 6; color: m3.pal.card
                                Text { id: kt; anchors.centerIn: parent; text: modelData[0]; color: m3.pal.fg; font.family: Fonts.main; font.pixelSize: 10; font.weight: Font.DemiBold } }
                            Text { anchors.verticalCenter: parent.verticalCenter; text: Tr.t(modelData[1]); color: m3.pal.dim; font.family: Fonts.main; font.pixelSize: 11 }
                        }
                    }
                }
            }
        }
    }
    readonly property real cellW: (cw - railW - 28) / cols
    readonly property real cellH: 102

    // keep the chosen one in sight (the keys move it)
    function follow() {
        if (home && drawer) {
            const top = grid.y + Math.floor(ln.cur / cols) * cellH, y = ln.cur < cols ? 0 : top - 4, base = gridA.gliding ? gridA.goal : apps.contentY
            if (y < base) gridA.to(y)
            else if (top + cellH > base + apps.height) gridA.to(Math.min(apps.contentHeight - apps.height, top + cellH - apps.height + 4))
        } else {
            const it = listV.itemAtIndex(ln.cur)
            if (!it) { listV.positionViewAtIndex(ln.cur, ListView.Contain); return }
            const base = listA.gliding ? listA.goal : listV.contentY
            if (it.y < base + 4) listA.to(ln.cur === 0 ? 0 : it.y - 8)
            else if (it.y + it.height > base + bodyH - 4) listA.to(it.y + it.height - bodyH + 8)
        }
    }
    function reset() { gridA.stop(); listA.stop(); apps.contentY = 0; listV.contentY = 0 }

    // what a result looks like: the app's own icon, a folder or file, an emoji, a sum, something the shell can do
    component ResIcon: Item {
        id: rs
        property var r: null
        property real size: 38
        property bool sel: false
        property bool big: false
        readonly property string kind: r ? r.kind : ""
        width: size; height: size
        Loader { anchors.fill: parent; asynchronous: true; active: (rs.kind === "app" || rs.kind === "file") && ln.icons
            sourceComponent: AppIcon { size: rs.size
                name: rs.kind === "app" ? (rs.r.icon || "") : !rs.r ? "" : (rs.r.dir ? "folder" : ln.fileIcon(rs.r))
                keys: rs.kind === "app" ? [rs.r.id, rs.r.name] : []
                look: rs.kind === "app" ? ln.iLook : "original"; shape: rs.kind === "app" ? ln.iShape : ""; colors: m3.pal; hover: rs.sel && !rs.big } }
        Rectangle { visible: rs.kind === "calc" || rs.kind === "web" || rs.kind === "do" || rs.kind === "emoji"; anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * (rs.kind === "do" ? rs.size * 0.34 : rs.size / 2)
            color: rs.kind === "calc" || rs.sel || rs.big ? m3.pal.primary : m3.pal.card
            Text { visible: rs.kind === "emoji" || rs.kind === "calc"; anchors.centerIn: parent; text: rs.kind === "calc" ? "=" : (rs.r ? rs.r.val || "" : ""); color: m3.pal.inkPrimary; font.pixelSize: rs.size * 0.58; font.weight: Font.Bold
                font.family: rs.kind === "emoji" ? "Noto Color Emoji" : Fonts.main }
            MIcon { visible: rs.kind === "web" || rs.kind === "do"; anchors.centerIn: parent; size: rs.size * 0.52; name: rs.kind === "web" ? "travel_explore" : (rs.r ? rs.r.sym || "bolt" : "bolt"); glyph: ""; color: rs.sel || rs.big ? m3.pal.inkPrimary : m3.pal.primary } }
    }

    // a round icon button
    component RoundBtn: Rectangle {
        id: rb
        property string sym: ""
        property bool on: false
        signal picked()
        width: 44; height: 44; radius: Look.sq ? 0 : Look.rk * (on ? 14 : 22)
        color: on ? m3.pal.primary : (rbm.containsMouse ? m3.pal.cardHi : "transparent")
        Behavior on radius { enabled: m3.t > 0.99; NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
        MIcon { anchors.centerIn: parent; size: 20; name: rb.sym; glyph: ""; color: rb.on ? m3.pal.inkPrimary : m3.pal.dim }
        MouseArea { id: rbm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rb.picked() }
    }
}
