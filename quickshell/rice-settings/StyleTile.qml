import QtQuick

// One look of the lock screen, the picture while you are away or the login screen (LockPage.qml): the look itself, small and drawn
// with your wallpaper and your colors. Point at it and it moves; the one you use has a ring and a sign that opens like a flower.
Item {
    id: tile
    property var page: null
    property var look: ({ k: "atom", n: "Atom" })
    property bool on: false
    property int order: 0
    readonly property bool scene: look.scene !== false
    readonly property bool lively: m.containsMouse || on
    signal picked(string k)
    height: pic.height + 40
    scale: m.pressed ? 0.965 : m.containsMouse ? 1.018 : 1
    Behavior on scale { NumberAnimation { duration: M3.d(260); easing.type: M3.springy; easing.overshoot: 1.6 * Prefs.bounce } }
    // they come in one after another
    property real t0: 0
    Timer { interval: 30 + tile.order * 55; running: true; onTriggered: inA.start() }
    NumberAnimation { id: inA; target: tile; property: "t0"; from: 0; to: 1; duration: Prefs.moves ? 1500 : 1 }
    opacity: Math.min(1, t0 * 5)
    transform: Translate { y: 26 * Math.pow(1 - Math.min(1, tile.t0 * 2.2), 3) }

    Item {
        id: pic
        width: parent.width; height: Math.round(width * 9 / 16)
        // cut round (round.frag, as the pictures are)
        readonly property real r: M3.sq ? 0 : M3.rk * (tile.on ? 30 : m.containsMouse ? 24 : 18)
        property real rr: r
        Behavior on rr { NumberAnimation { duration: M3.d(420); easing.type: M3.springy; easing.overshoot: 1.6 * Prefs.bounce } }
        layer.enabled: true; layer.smooth: true
        layer.effect: ShaderEffect { fragmentShader: Qt.resolvedUrl("round.frag.qsb"); property real r: pic.rr; property size size: Qt.size(width, height); property point sc: Qt.point(1, 1) }
        Loader {
            // (one after the other, between two pictures: nine of them at once held the page up)
            asynchronous: true; anchors.fill: parent; active: tile.scene
            sourceComponent: Component { LockScene { page: tile.page; style: tile.look.k; mode: "mini"; t: tile.t0; live: tile.lively && Prefs.shown && Prefs.moves; wall: tile.page.small; pics: tile.page.few } }
        }
        Loader { asynchronous: true; anchors.fill: parent; active: tile.look.old === "lock"; sourceComponent: Component { LockMini { page: tile.page; style: tile.look.k } } }
        Loader { asynchronous: true; anchors.fill: parent; active: tile.look.old === "login"; sourceComponent: Component { LoginMini { page: tile.page; style: tile.look.k } } }
        Loader { asynchronous: true; anchors.fill: parent; active: tile.look.old === "boot"; sourceComponent: Component { BootMini { style: tile.look.k; st: tile.page.st; stamp: tile.page.stamp; live: tile.lively && Prefs.shown && Prefs.moves } } }
        // nothing: the screen just stays
        Rectangle { visible: tile.look.k === "off"; anchors.fill: parent; color: M3.surfaceHigh
            Icon { anchors.centerIn: parent; name: "block"; glyph: "\uf05e"; size: 40; color: M3.inkDim } }
    }
    Rectangle { x: -4; y: -4; width: pic.width + 8; height: pic.height + 8; radius: M3.sq ? 0 : pic.rr + 4; color: "transparent"; border.width: 3; border.color: M3.primary; opacity: tile.on ? 1 : 0; scale: tile.on ? 1 : 0.95
        Behavior on opacity { NumberAnimation { duration: 200 } } Behavior on scale { NumberAnimation { duration: M3.d(420); easing.type: M3.springy; easing.overshoot: 2 * Prefs.bounce } } }
    Item {
        x: pic.width - width - 10; y: pic.height - height - 10; width: 34; height: 34; visible: scale > 0.02
        scale: tile.on ? 1 : 0; rotation: tile.on ? 0 : -140
        Behavior on scale { NumberAnimation { duration: M3.d(460); easing.type: M3.springy; easing.overshoot: 2.2 * Prefs.bounce } } Behavior on rotation { NumberAnimation { duration: M3.d(520); easing.type: Easing.OutCubic } }
        Blob { anchors.fill: parent; kind: Prefs.accentShape; color: M3.primary }
        Icon { anchors.centerIn: parent; name: "check"; glyph: "\uf00c"; size: 18; color: M3.inkPrimary }
    }
    T { y: pic.height + 11; anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, parent.width - 8); elide: Text.ElideRight; text: I18n.t(tile.look.n); font.pixelSize: 13; font.weight: tile.on ? Font.Bold : Font.Medium; color: tile.on ? M3.primary : M3.ink
        Behavior on color { ColorAnimation { duration: 180 } } }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); tile.picked(tile.look.k) } }
}
