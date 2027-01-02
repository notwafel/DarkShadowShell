import QtQuick

// V9.1.9, the wallpaper picker: many wallpapers at once. Only the rows you see are made. A click looks at one, a second
// click sets it; the arrows go through it like through the others.
Rectangle {
    id: wg
    required property var picker
    required property var colors
    radius: Look.sq ? 0 : Look.rk * 32
    color: colors.surface
    Frame { }
    MouseArea { anchors.fill: parent; onWheel: function(e) { e.accepted = true } }
    readonly property int cols: Math.max(2, Math.floor((width - 24) / 270))
    function row(n) {
        const to = picker.sel + n * cols, last = picker.shown.length - 1
        if (to >= 0 && to <= last) picker.go(to)
        else if (n > 0 && Math.floor(picker.sel / cols) < Math.floor(last / cols)) picker.go(last)
    }
    function show(now) {
        const top = Math.floor(picker.sel / cols) * gv.cellHeight, most = Math.max(0, gv.contentHeight - gv.height)
        let y = gv.contentY
        if (top < y + 4) y = top - (top > 0 ? gv.cellHeight * 0.35 : 0)
        else if (top + gv.cellHeight > y + gv.height - 4) y = top + gv.cellHeight * 1.35 - gv.height
        else return
        y = Math.max(0, Math.min(most, y))
        if (now) { gv.contentY = y; return }
        glide.stop(); glide.to = y; glide.start()
    }
    Connections { target: wg.picker
        function onSelChanged() { wg.show(false) }
        function onShownChanged() { Qt.callLater(wg.show, true) } }
    Component.onCompleted: Qt.callLater(show, true)
    NumberAnimation { id: glide; target: gv; property: "contentY"; duration: Look.ms(320); easing.type: Easing.OutCubic }

    GridView {
        id: gv
        anchors.fill: parent; anchors.margins: 12
        clip: true
        cellWidth: Math.floor(width / wg.cols); cellHeight: Math.round((cellWidth - 12) * 0.62) + 12
        // numbers and not the list itself: typing a letter or a new preview does not make every card again
        model: wg.picker.shown.length
        reuseItems: true
        cacheBuffer: 400
        boundsBehavior: Flickable.StopAtBounds
        // the wheel: it runs softly to where the notches point
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: function(e) {
                const most = Math.max(0, gv.contentHeight - gv.height), lim = function(v) { return Math.max(0, Math.min(most, v)) }
                if (e.pixelDelta.y !== 0 && Math.abs(e.angleDelta.y) < 120) { glide.stop(); gv.contentY = lim(gv.contentY - e.pixelDelta.y * 1.4); return }
                const from = glide.running ? glide.to : gv.contentY
                glide.stop(); glide.to = lim(from - e.angleDelta.y / 120 * gv.cellHeight * 0.9); glide.start()
            }
        }
        delegate: Item {
            id: ce
            required property int index
            readonly property var w: index < wg.picker.shown.length ? wg.picker.shown[index] : null
            readonly property bool on: wg.picker.sel === index
            readonly property bool now: w !== null && wg.picker.isNow(w)
            width: gv.cellWidth; height: gv.cellHeight
            // they come in one after another, row by row, only the ones you see
            readonly property int turn: Math.max(0, Math.min(24, index - Math.floor(gv.contentY / gv.cellHeight) * wg.cols))
            readonly property real come: Math.min(wg.picker.ease((wg.picker.t - turn * 0.018) / 0.55), wg.picker.ease((wg.picker.ft - turn * 0.018) / 0.55))
            opacity: come
            Item {
                anchors.fill: parent; anchors.margins: 6
                scale: (0.9 + 0.1 * ce.come) * (cm.pressed ? 0.97 : ce.on ? 0.955 : 1)
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                WallCardPic {
                    anchors.fill: parent
                    readW: 640; readH: 400
                    rad: Look.sq ? 0 : Look.rk * 20
                    base: wg.colors.card
                    file: ce.w && ce.w.thumb ? "file://" + wg.picker.enc(ce.w.thumb) : ""
                    dim: cm.containsMouse || ce.on ? 0 : 0.1
                    Behavior on dim { NumberAnimation { duration: 160 } }
                }
                Rectangle { anchors.fill: parent; anchors.margins: -6; radius: Look.sq ? 0 : Look.rk * 26; color: "transparent"; border.width: 3; border.color: wg.colors.primary; opacity: ce.on ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 160 } } }
                // its name while you are on it
                Rectangle {
                    x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 10
                    width: Math.min(parent.width - 20, nT.implicitWidth + 22); height: 26; radius: Look.sq ? 0 : Look.rk * 13; color: Qt.rgba(0, 0, 0, 0.6)
                    opacity: cm.containsMouse || ce.on ? 1 : 0; visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 140 } }
                    Text { id: nT; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 22); elide: Text.ElideRight; text: ce.w ? wg.picker.nice(ce.w) : ""; color: "white"; font.family: Fonts.main; font.pixelSize: 11; font.weight: Font.DemiBold }
                }
                Row {
                    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 9
                    spacing: 5
                    component Tag: Rectangle { property string icon: ""; property bool key: false
                        width: 26; height: 26; radius: Look.sq ? 0 : Look.rk * 13; color: key ? wg.colors.primary : Qt.rgba(0, 0, 0, 0.58)
                        MIcon { anchors.centerIn: parent; size: 15; filled: true; name: parent.icon; glyph: ""; color: parent.key ? wg.colors.inkPrimary : "white" } }
                    Tag { visible: ce.w !== null && ce.w.live === true; icon: "play_arrow" }
                    Tag { visible: ce.w !== null && wg.picker.isFav(ce.w.path); icon: "star" }
                    Tag { visible: ce.now; icon: "check"; key: true }
                }
                MouseArea { id: cm; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: { if (ce.on) wg.picker.take(ce.w); else wg.picker.go(ce.index) } }
            }
        }
    }
}
