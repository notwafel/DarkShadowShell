import QtQuick
import QtQuick.Effects

// V9.1.7: one desktop widget on the lock screen: the same thing as WidgetWindow.qml shows, in one picture with the rest of the lock
// screen. Edit mode moves it like a desktop widget (px, py, sc, fw, fh, op, bgv, sty, flp, vcolor).
Item {
    id: w
    property string wid: ""
    property var wc: ({})
    property var book: null                     // Edit mode: LockDesk.qml
    property real bw: 1920                      // the screen it was placed on
    property real bh: 1080
    property real kx: 1                         // ... and this one
    property real ky: 1
    property Item soft: null                    // the small soft copy of the wallpaper (LockFace.qml), its glass
    property real softK: 0.25
    // V9.7.2: the Frost glass of this widget is on screen: the lock screen reads the small soft picture only then
    readonly property bool glassOn: soft !== null && !free && bgv * Look.widgetAlpha > 0.05
    property bool running: true
    property real p: 1                          // on its way in: 0 .. 1
    readonly property bool free: body.free
    readonly property bool passive: free
    readonly property int cw: body.natW
    readonly property int ch: body.natH
    readonly property int defW: bw
    readonly property int defH: 180
    readonly property int defX: free ? 0 : Math.round((bw - cw) / 2)
    readonly property int defY: free ? bh - 180 : Math.round(bh * 0.6)
    property real px: 0
    property real py: 0
    property real sc: 1
    property real fw: 600
    property real fh: 160
    property real op: 1
    property real bgv: 1
    property string sty: ""
    property bool flp: false
    property bool mir: false                    // V10: mirrored, and turned by so many degrees
    property real trn: 0
    readonly property real tsin: Math.abs(Math.sin(trn * Math.PI / 180))
    readonly property real tcos: Math.abs(Math.cos(trn * Math.PI / 180))
    property string vcolor: ""
    property bool dragging: false
    readonly property real dispW: free ? fw : trn === 0 ? cw * sc : Math.round((cw * tcos + ch * tsin) * sc)
    readonly property real dispH: free ? fh : trn === 0 ? ch * sc : Math.round((ch * tcos + cw * tsin) * sc)
    function adopt() {
        if (dragging) return
        const c = wc || {}
        sc = c.scale !== undefined ? c.scale : 1
        fw = c.w !== undefined ? c.w : defW
        fh = c.h !== undefined ? c.h : defH
        px = c.x !== undefined ? c.x : defX
        py = c.y !== undefined ? c.y : defY
        op = c.opacity !== undefined ? c.opacity : 1
        bgv = c.bg !== undefined ? c.bg : 1
        sty = c.style !== undefined ? c.style : ""
        flp = c.flip === true
        mir = c.mirror === true
        trn = free ? 0 : c.turn || 0
        vcolor = c.color !== undefined ? c.color : ""
        fit()
    }
    // always all on the screen
    function fit() {
        if (dragging) return
        if (dispW < bw) px = Math.max(0, Math.min(bw - dispW, px))
        if (dispH < bh) py = Math.max(0, Math.min(bh - dispH, py))
    }
    onWcChanged: adopt()
    onDispWChanged: fitT.restart()
    onDispHChanged: fitT.restart()
    Timer { id: fitT; interval: 60; onTriggered: w.fit() }
    Component.onCompleted: { adopt(); if (book) book.reg(wid, w) }
    Component.onDestruction: if (book) book.unreg(wid)
    // how bright the wallpaper is behind it
    property real lum: 0.3
    readonly property real lumNow: dragging ? -1 : Look.lumAt(px, py, dispW, dispH, bw, bh)
    onLumNowChanged: if (lumNow >= 0) lum = lumNow
    WPal { id: wp; wall: w.lum; k: w.bgv * Look.widgetAlpha }
    readonly property var pal: wp

    // on another screen: the same part of it, and as much smaller or bigger as the screen is
    readonly property real ks: Math.min(kx, ky)
    width: free ? fw * kx : dispW; height: free ? fh * ky : dispH
    x: free ? px * kx : (px + dispW / 2) * kx - dispW / 2
    y: free ? py * ky : (py + dispH / 2) * ky - dispH / 2
    scale: (free ? 1 : ks) * (0.92 + 0.08 * p)
    opacity: op * Math.min(1, p * 1.4)
    transform: Translate { y: (1 - w.p) * 36 }
    z: dragging ? 1 : 0

    // frosted glass: the soft wallpaper cut out by what the widget draws
    Loader {
        active: w.soft !== null && !w.free && w.bgv * Look.widgetAlpha > 0.05
        anchors.fill: parent; z: -1
        sourceComponent: Item {
            ShaderEffectSource { id: gm; anchors.fill: parent; visible: false; sourceItem: whole; live: true }
            ShaderEffectSource { id: gp; anchors.fill: parent; visible: false; sourceItem: w.soft
                readonly property real sw: w.width * w.ks
                readonly property real sh: w.height * w.ks
                sourceRect: Qt.rect((w.x + (w.width - sw) / 2) * w.softK, (w.y + (w.height - sh) / 2) * w.softK, Math.max(1, sw * w.softK), Math.max(1, sh * w.softK)) }
            MultiEffect { anchors.fill: parent; source: gp; autoPaddingEnabled: false; maskEnabled: true; maskSource: gm; maskThresholdMin: 0.2; maskSpreadAtMin: 0.3 }
        }
    }
    Item { id: whole; anchors.fill: parent
    Item {
        id: inner
        width: w.free ? w.width : w.cw; height: w.free ? w.height : w.ch
        x: w.trn === 0 ? 0 : (w.width - w.cw * w.sc) / 2; y: w.trn === 0 ? 0 : (w.height - w.ch * w.sc) / 2
        scale: w.free ? 1 : w.sc; transformOrigin: Item.TopLeft
        transform: [
            Scale { origin.x: inner.width * inner.scale / 2; xScale: w.mir ? -1 : 1 },
            Rotation { origin.x: inner.width * inner.scale / 2; origin.y: inner.height * inner.scale / 2; angle: w.trn }
        ]
        WidgetBody { id: body; anchors.fill: parent; wid: w.wid; pal: wp; bg: w.bgv; sty: w.sty; conf: w.wc || ({}); running: w.running; color: w.vcolor; flip: w.flp }
    } }
}
