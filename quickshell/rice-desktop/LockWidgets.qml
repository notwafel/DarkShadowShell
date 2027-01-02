import QtQuick

// V9.1.7: the widgets on the lock screen (Edit mode > Lock screen): every widget of the desktop can stand here too, with a place, a
// size and a look of its own (rice-lock widgets). conf: { id: { enabled, x, y, scale ... } }, base: the screen they were placed on.
// The lock screen loads this file on its own (LockDepth.qml): should something in it fail, the lock works without the widgets.
Item {
    id: lw
    property var conf: ({})
    property var base: [0, 0]
    property string wall: ""
    property Item soft: null
    property var book: null
    property real t: 1
    property bool live: true
    // V9.7.2: a card of the Frost glass (LockFace.qml) is on the screen: the lock screen reads its small soft
    // picture only then, not for every lock that has no cards
    property bool glassOn: false
    property var kids: []
    function scan() { glassOn = live && kids.some(function(x) { return x && x.glassOn === true }) }
    onLiveChanged: scan()
    readonly property var ids: ["visualizer", "media", "resources", "battery", "focus", "date", "sky", "player", "storage", "trio", "forecast", "music", "datepill", "week", "month", "count", "photo", "world", "net", "words", "solar", "cradle",
        "hello", "day", "year", "timer", "sun", "moon", "meteo", "art", "pet", "own", "own2", "own3", "own4"]
    readonly property real bw: base && base[0] > 0 ? base[0] : width
    readonly property real bh: base && base[1] > 0 ? base[1] : height
    // V10.01: where they lie (the sound, which stands behind everything, left out): the lock screen's own parts keep clear of them
    readonly property var taken: {
        const o = []
        for (const x of kids) { if (!x || x.free) continue
            const w = x.dispW * x.ks, h = x.dispH * x.ks
            o.push({ x: (x.px + x.dispW / 2) * x.kx - w / 2, y: (x.py + x.dispH / 2) * x.ky - h / 2, w: w, h: h }) }
        return o
    }
    LumGrid { visible: lw.book === null && Look.adapt; path: visible ? lw.wall : ""; sw: lw.width; sh: lw.height }
    Repeater {
        model: lw.ids
        delegate: Loader {
            id: ld
            required property string modelData
            required property int index
            readonly property var wc: lw.conf && lw.conf[modelData] ? lw.conf[modelData] : ({})
            active: wc.enabled === true && lw.width > 0
            onLoaded: { lw.kids = lw.kids.concat([item]); lw.scan() }
            onStatusChanged: lw.scan()
            sourceComponent: LockWidget {
                wid: ld.modelData; wc: ld.wc; book: lw.book; bw: lw.bw; bh: lw.bh; kx: lw.width / lw.bw; ky: lw.height / lw.bh
                soft: lw.soft; softK: lw.soft ? lw.soft.width / Math.max(1, lw.width) : 0.25; running: lw.live
                readonly property real a: 0.4 + 0.3 * Math.max(0, Math.min(1, py / Math.max(1, lw.bh)))
                p: { const v = Math.max(0, Math.min(1, (lw.t - a) / 0.3)); return 1 - Math.pow(1 - v, 3) }
                onGlassOnChanged: lw.scan()
            }
        }
    }
}
