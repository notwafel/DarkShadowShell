import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects

// A surface just big enough for the widget (and its shadow), placed where the widget is; only the widget
// rectangle receives input (mask). While you edit the widgets they are all drawn in the editor's window.
// (A full-screen surface for every widget made Hyprland redraw and blur each one over the whole screen: with many
// widgets, laptops stuttered.)
// Outside the editor the widget only takes clicks (calendar arrows, timer, notes...). The editor moves it.
// The widget editor (EditorWindow.qml) changes px/py/sc/fw/fh/op/bgv/sty/flp live and saves on release.
PanelWindow {
    screen: Mon.widgetScreen
    id: w
    property string wid: ""
    property var wc: ({})
    property int defX: 100
    property int defY: 100
    property int cw: 300          // natural size of the content
    property int ch: 200
    property bool free: false     // free width and height (visualizer) instead of scaling
    property int defW: 600
    property int defH: 160
    property int bw: screen ? screen.width : 1920
    property int bh: screen ? screen.height : 1080
    property bool active: true
    property bool draggable: true    // kept for old configs; moving is done in the widget editor
    property bool passive: false  // never takes clicks (visualizer)
    property bool editing: false
    // V8.60: they leave while windows are open and come back in one wave (Desk.qml has the clock). wp: how far this one is
    // on its way in. The ones near the bar go first, the others follow; one that you just turned on comes in by itself
    readonly property bool upright: Desk.edge === "top" || Desk.edge === "bottom"
    readonly property real wait: {
        const cx = (px + dispW / 2) / Math.max(1, bw), cy = (py + dispH / 2) / Math.max(1, bh)
        const far = Desk.edge === "bottom" ? 1 - cy : (Desk.edge === "left" ? cx : (Desk.edge === "right" ? 1 - cx : cy))
        return Desk.spread * Math.max(0, Math.min(1, 0.72 * far + 0.28 * (upright ? cx : cy)))
    }
    property real born: 1
    readonly property bool secondaryOnTold: Wm.told && screen !== Mon.widgetScreen
    readonly property real wp: editing ? 1 : secondaryOnTold ? (Wm.busyOn(screen ? screen.name : "") ? 0 : born) : Math.max(0, Math.min(born, (Desk.t - wait) / Desk.each))
    readonly property real fk: Desk.soft(wp / 0.45)       // seen early on its way, so the glass behind it does not pop up late
    readonly property real gone: 1 - Desk.ease(wp)        // the way that is left
    // the clock behind something in your wallpaper: it stays in its place (what stands in front must not move), its
    // digits come up in it
    property bool fixed: wantsDepth
    property bool wallDepth: wc.wallDepth === true
    readonly property bool wantsDepth: wallDepth && Depth.on && GraphicsInfo.api !== GraphicsInfo.Software
        && (!screen || !Walls.of(screen.name) || Walls.of(screen.name) === Depth.current)
    readonly property bool depthVisible: !full && holder.parent === w.contentItem && depthMask.layer.enabled
    readonly property real tx: fixed ? 0 : gone * (free ? 0 : (Desk.edge === "left" ? -44 : (Desk.edge === "right" ? 44 : 0)))
    readonly property real ty: fixed ? 0 : gone * (free ? (py > bh / 2 ? 60 : -60) : (Desk.edge === "top" ? -44 : (Desk.edge === "bottom" ? 44 : 0)))
    readonly property real ts: fixed || free ? 1 : 1 - 0.1 * gone
    NumberAnimation { id: bornA; target: w; property: "born"; from: 0; to: 1; duration: Desk.each }

    // current look; the editor changes these while you drag
    property real px: defX
    property real py: defY
    property real sc: 1
    property real fw: defW
    property real fh: defH
    property real op: 1
    property real bgv: 1
    property string sty: ""
    property bool flp: false
    property bool dragging: false
    property string vcolor: ""    // visualizer color (accent, gradient, rainbow, mono)
    property bool keys: false     // takes the keyboard when you click it (To-do, Notes)
    property bool typing: false   // a text field in the widget has the keyboard
    // a click anywhere else (the desktop, another window) or Esc ends the typing and gives the keyboard back
    function releaseKeys() { holder.forceActiveFocus() }
    property var grab: null
    Component.onDestruction: if (grab) grab.active = false
    onTypingChanged: if (grab) grab.active = typing && !editing
    // brightness of the wallpaper behind this widget, and the colors that follow from it
    // (not while you drag it: new colors for all its texts on every step made dragging heavy)
    property real lum: 0.3
    readonly property real lumNow: dragging ? -1 : Look.lumAt(px, py, dispW, dispH, bw, bh)
    onLumNowChanged: if (lumNow >= 0) lum = lumNow
    // the card: its own strength (the editor) times the transparency of all widgets (Settings > Widgets)
    readonly property var pal: WPal { bare: ["clock", "words", "visualizer"].indexOf(w.wid) >= 0; wall: w.lum; k: w.bgv * Look.widgetAlpha }
    readonly property real dispW: free ? fw : cw * sc
    readonly property real dispH: free ? fh : ch * sc

    signal moved(string id, int x, int y)
    default property alias content: inner.data

    function adopt() {
        if (dragging) return
        px = wc.x !== undefined ? wc.x : defX
        py = wc.y !== undefined ? wc.y : defY
        sc = wc.scale !== undefined ? wc.scale : 1
        fw = wc.w !== undefined ? wc.w : defW
        fh = wc.h !== undefined ? wc.h : defH
        op = wc.opacity !== undefined ? wc.opacity : 1
        bgv = wc.bg !== undefined ? wc.bg : 1
        sty = wc.style !== undefined ? wc.style : ""
        flp = wc.flip === true
        vcolor = wc.color !== undefined ? wc.color : ""
        fit()
    }
    // V4.95: always all on the screen. A widget saved near an edge that got bigger (another style, a bigger clock)
    // or a smaller screen put part of it off the screen (a clock cut at the top, a card cut at the left)
    function fit() {
        if (dragging || bw <= 0 || bh <= 0) return
        if (dispW < bw) px = Math.max(0, Math.min(bw - dispW, px))
        if (dispH < bh) py = Math.max(0, Math.min(bh - dispH, py))
    }
    onDispWChanged: fitT.restart()
    onDispHChanged: fitT.restart()
    onBwChanged: fitT.restart()
    onBhChanged: fitT.restart()
    Timer { id: fitT; interval: 60; onTriggered: w.fit() }
    onWcChanged: adopt()
    // V4.97: a moment later (a clock that changed its style changed its size, so its default place, which read its
    // style again in the same breath: a binding loop)
    onDefXChanged: Qt.callLater(adopt)
    onDefYChanged: Qt.callLater(adopt)
    onDefWChanged: Qt.callLater(adopt)
    onDefHChanged: Qt.callLater(adopt)
    Component.onCompleted: {
        adopt()
        if (Desk.t >= Desk.total && !editing) bornA.start()
        // Hyprland tells us when you click outside this widget. Made on the fly, so a Quickshell without Hyprland
        // support only loses this one nicety instead of failing to load the whole shell.
        // (niri and MangoWM have no focus grab: there a click outside ends the typing through the mask instead)
        if (keys && Wm.hypr) {
            try {
                grab = Qt.createQmlObject('import Quickshell.Hyprland\nHyprlandFocusGrab { property var win; windows: [win]; active: false; onCleared: win.releaseKeys() }', w, "focusgrab")
                grab.win = w
            } catch (e) { grab = null }
        }
    }

    readonly property var outputRects: Desk.outputRects[screen ? screen.name : ""] || Desk.noRects
    readonly property bool coveredByWindows: {
        if (editing || Look.locked || ts <= 0 || outputRects.length === 0) return false
        const parts = Desk.visibleParts(px + tx + dispW * (1 - ts) / 2, py + ty + dispH * (1 - ts) / 2,
                                        dispW, dispH, ts, outputRects)
        return parts !== null && parts.length === 0
    }
    // The bottom layer keeps its last frame. Only pause updates after the window has had time to animate in.
    property bool occluded: false
    onCoveredByWindowsChanged: {
        if (coveredByWindows) coverDelay.restart()
        else { coverDelay.stop(); occluded = false }
    }
    Timer { id: coverDelay; interval: 350; onTriggered: w.occluded = w.coveredByWindows }
    readonly property bool contentActive: active && (visible || full) && fk > 0 && !occluded && !Look.locked
    visible: active && !full && !editorHandoff && (Desk.warm || fk > 0)
    // Edit mode: its content moves into the editor's window (Look.editHost), and back when you are done
    color: "transparent"
    readonly property bool editorHandoff: editing && Look.editHandoff
    readonly property bool full: editing && Look.editHost !== null
    readonly property int pad: 56                  // room around the widget for its shadow and the way in
    readonly property int mx: Math.max(0, Math.round(px) - pad)
    readonly property int my: Math.max(0, Math.round(py) - pad)
    anchors { top: true; left: true }
    margins { left: w.mx; top: w.my }
    // never wider or taller than the screen: niri does not show a layer bigger than its output (the visualizer, a
    // full-width strip at the bottom, was missing there), and a widget at the edge needs no room past it
    implicitWidth: Math.max(1, Math.min(bw > 0 ? bw - mx : 1e6, Math.ceil(px - mx + dispW) + pad))
    implicitHeight: Math.max(1, Math.min(bh > 0 ? bh - my : 1e6, Math.ceil(py - my + dispH) + pad))
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "rice-widget"
    // To-do and Notes: a click gives them the keyboard (typing), nothing takes it otherwise
    WlrLayershell.keyboardFocus: (keys && !editing) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    // only the widget itself takes clicks; the visualizer (passive) and widgets in the editor take none,
    // so whatever is under them (other widgets, the desktop) stays clickable
    mask: Region { item: (w.passive || w.editing || w.fk < 0.6) ? nothing : holder }
    // niri: the blurred wallpaper behind the card (Settings > Widgets > Blur; Hyprland blurs this layer with a rule)
    // only behind the widget's cards (Card.qml): widgets drawn as a shape (the clock, the gauges ...) get no square
    // of blur around them, and a widget made of a few cards gets it behind each card
    readonly property var blurCards: holder.cards
    NiriBlur { win: w; items: w.blurCards; radius: w.pal.radius
        on: Look.blur && !w.passive && w.bgv * Look.widgetAlpha > 0.05 && !w.editing && !w.depthVisible }
    Item { id: nothing; width: 0; height: 0 }
    // The desktop mask stays in its own window when the widget moves into the editor.
    Loader {
        id: depthMask
        parent: w.contentItem
        width: holder.width; height: holder.height
        visible: false
        clip: true
        layer.enabled: !w.full && item !== null && item.ready && w.backingWindowVisible
        layer.smooth: true
        active: w.wantsDepth
        sourceComponent: Item {
            readonly property bool ready: cutout.status === Image.Ready
            readonly property bool failed: cutout.status === Image.Error
            Subject { id: cutout }
        }
    }

    component Subject: Image {
        x: -w.px; y: -w.py
        width: w.bw; height: w.bh
        source: "file://" + Depth.cut
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    Item {
        id: holder
        readonly property bool widgetHolder: true
        property var cards: []                    // the Card items inside (they add themselves)
        parent: w.editorHandoff ? null : w.full ? Look.editHost : w.contentItem
        z: w.dragging ? 1 : 0                     // the one you hold is on top of the others
        x: w.full ? w.px : w.px - w.mx
        y: w.full ? w.py : w.py - w.my
        width: w.dispW
        height: w.dispH
        // op: how solid it is (the editor); its own change is soft, the way in and out is not slowed down by that
        property real opS: w.op
        Behavior on opS { NumberAnimation { duration: 120 } }
        opacity: opS * w.fk
        visible: w.fk > 0 && (w.full || !w.wantsDepth || w.depthVisible || (depthMask.item && depthMask.item.failed))
        scale: w.ts
        transform: Translate { x: w.tx; y: w.ty }

        layer.enabled: w.depthVisible
        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            maskEnabled: true
            maskInverted: true
            maskSource: depthMask
        }
        // V8.40: glass in Edit mode too: the soft wallpaper that lies under the widget, cut out by what the widget draws (as
        // Hyprland does it for the layer: where it is more than a hint)
        // V9.7.1: MangoWM blurs behind the bar and the menus, but nothing that lies on the wallpaper: its widgets take the same
        // glass, from the wallpaper itself
        readonly property bool ownGlass: Wm.mango && !w.full && !w.passive && Look.blur && !Look.flat && Look.wallPath !== "" && w.bw > 0 && w.bh > 0 && w.bgv * Look.widgetAlpha > 0.05
        Loader {
            active: holder.ownGlass && w.contentActive
            z: -2; width: holder.width; height: holder.height
            sourceComponent: Item {
                readonly property real sk: 480 / Math.max(1, w.bw)
                Image { id: si; visible: false; width: 480; height: Math.max(1, Math.round(w.bh * 480 / Math.max(1, w.bw))); source: "file://" + Look.wallPath; sourceSize.width: 480; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                MultiEffect { id: se; visible: false; width: si.width; height: si.height; source: si; autoPaddingEnabled: false; blurEnabled: true; blurMax: 32; blur: 0.8; saturation: 0.2; layer.enabled: true }
                ShaderEffectSource { id: om; anchors.fill: parent; visible: false; sourceItem: inner; live: true }
                ShaderEffectSource { id: op; anchors.fill: parent; visible: false; sourceItem: se
                    sourceRect: Qt.rect(w.px * parent.sk, w.py * parent.sk, Math.max(1, w.dispW * parent.sk), Math.max(1, w.dispH * parent.sk)) }
                MultiEffect { anchors.fill: parent; visible: si.status === Image.Ready; source: op; autoPaddingEnabled: false; maskEnabled: true; maskSource: om; maskThresholdMin: 0.2; maskSpreadAtMin: 0.3 }
            }
        }
        Loader {
            active: w.full && !w.wallDepth && Look.editSoft !== null && holder.Window.window !== null && holder.Window.window === Look.editSoft.Window.window && w.bgv * Look.widgetAlpha > 0.05
            z: -2; width: holder.width; height: holder.height
            sourceComponent: Item {
                ShaderEffectSource { id: gm; anchors.fill: parent; visible: false; sourceItem: inner; live: true }
                ShaderEffectSource { id: gp; anchors.fill: parent; visible: false; sourceItem: Look.editSoft
                    sourceRect: Qt.rect(w.px * Look.editSoftK, w.py * Look.editSoftK, Math.max(1, w.dispW * Look.editSoftK), Math.max(1, w.dispH * Look.editSoftK)) }
                MultiEffect { anchors.fill: parent; source: gp; autoPaddingEnabled: false; maskEnabled: true; maskSource: gm; maskThresholdMin: 0.2; maskSpreadAtMin: 0.3 }
            }
        }

        Item {
            id: inner
            width: w.free ? holder.width : w.cw
            height: w.free ? holder.height : w.ch
            scale: w.free ? 1 : w.sc
            transformOrigin: Item.TopLeft
        }

        // A regular image previews the foreground without an editor-side texture mask.
        Loader {
            anchors.fill: parent
            z: 2
            clip: true
            active: w.full && w.wantsDepth
            sourceComponent: Item { Subject {} }
        }

        // a click on a part of the widget that is not a field ends the typing
        MouseArea { anchors.fill: parent; z: -1; onPressed: function(m) { w.releaseKeys(); m.accepted = false } }
        // widgets are clicked, not dragged: moving and resizing happen in the widget editor only
        SfxTap {}
    }
}
