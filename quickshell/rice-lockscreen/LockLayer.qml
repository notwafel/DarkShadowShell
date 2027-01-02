import QtQuick
import QtQuick.Effects

// V10: your widgets (Edit mode > Lock screen) on every style of the lock screen and on every screen: LockWidgets.qml, loaded on its
// own. Should something in it fail, the lock works without the widgets. soft: a small blurred copy of the wallpaper for their glass; a
// style that has none (Cards, Glance, Classic) gets one here.
Item {
    id: ll
    property var cfg: ({})
    property string wall: ""
    property Item soft: null
    property bool mine: false                // make the soft copy here
    property real t: 1
    property bool live: visible
    readonly property var taken: wl.item && wl.item.taken ? wl.item.taken : []
    readonly property bool some: { const w = cfg.widgets || {}; for (const k in w) if (w[k] && w[k].enabled === true) return true; return false }
    Image { id: im; visible: false; width: 480; height: Math.round(480 * ll.height / Math.max(1, ll.width)); source: ll.mine && ll.some && ll.wall !== "" ? "file://" + ll.wall : ""; sourceSize.width: 480; fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false }
    MultiEffect { id: se; visible: false; width: im.width; height: im.height; source: im; autoPaddingEnabled: false; blurEnabled: true; blurMax: 32; blur: 0.85; saturation: 0.25; layer.enabled: true }
    Loader {
        id: wl
        anchors.fill: parent
        active: ll.some
        source: active ? "LockWidgets.qml" : ""
        onStatusChanged: if (status === Loader.Error) console.warn("[lock] the widgets did not load; the lock screen goes on without them")
        onLoaded: {
            const o = ll.cfg.wlook || {}
            Look.locked = true; Look.widgetAlpha = o.alpha !== undefined ? o.alpha : 1; Look.adapt = o.adapt !== false; Look.blur = o.blur !== false
            item.conf = Qt.binding(function() { return ll.cfg.widgets || ({}) }); item.base = Qt.binding(function() { return ll.cfg.wbase || [0, 0] })
            item.wall = Qt.binding(function() { return ll.wall }); item.soft = Qt.binding(function() { return ll.mine ? (im.status === Image.Ready ? se : null) : ll.soft })
            item.t = Qt.binding(function() { return ll.t }); item.live = Qt.binding(function() { return ll.live })
        }
    }
}
