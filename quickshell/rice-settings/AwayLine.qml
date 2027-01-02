import QtQuick

// What happens after you leave, on one line: the picture, the lock, the dark screen, sleep, each at its minute (LockPage.qml).
Rectangle {
    id: a
    property var steps: []                    // [{sym, n, m}], m: minutes, 0 = never
    readonly property var list: [{ sym: "directions_walk", n: "You leave", m: 0 }].concat(steps.filter(function(s) { return s.m > 0 }).sort(function(x, y) { return x.m - y.m }))
    readonly property real last: list.length > 1 ? list[list.length - 1].m : 1
    width: parent ? parent.width : 400; height: 128; radius: M3.sq ? 0 : M3.rk * M3.rL; color: M3.card
    // (the square root: the first minutes are the ones that matter)
    function at(i) { const m = list[i].m, f = Math.sqrt(m / Math.max(1, last)), n = list.length; return 54 + (width - 108) * (n < 2 ? 0 : 0.45 * f + 0.55 * i / (n - 1)) }
    Rectangle { x: 54; y: 48; width: parent.width - 108; height: 6; radius: 3; color: M3.surfaceHighest }
    Rectangle { x: 54; y: 48; height: 6; radius: 3; color: M3.primary; width: a.list.length > 1 ? a.at(a.list.length - 1) - 54 : 0; Behavior on width { NumberAnimation { duration: M3.d(500); easing.type: Easing.OutCubic } } }
    Repeater {
        model: a.list.length
        delegate: Item {
            id: s
            required property int index
            readonly property var d: a.list[index] || ({ sym: "", n: "", m: 0 })
            x: a.at(index); y: 51
            Behavior on x { NumberAnimation { duration: M3.d(520); easing.type: M3.springy; easing.overshoot: 1.2 * Prefs.bounce } }
            Blob { x: -22; y: -22; width: 44; height: 44; kind: ["circle", "cookie", "clover", "flower", "puffy"][s.index % 5]; color: s.index ? M3.primary : M3.primaryContainer }
            Icon { x: -width / 2; y: -height / 2; name: s.d.sym; glyph: "\uf017"; size: 20; color: s.index ? M3.inkPrimary : M3.inkPrimaryC }
            T { x: -width / 2; y: 28; text: I18n.t(s.d.n); font.pixelSize: 12; font.weight: Font.DemiBold }
            T { x: -width / 2; y: 45; visible: s.d.m > 0; text: s.d.m + " min"; font.pixelSize: 11; color: M3.inkDim }
        }
    }
}
