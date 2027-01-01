import QtQuick

// One settings page. Material 3 "shared axis": the page you leave slips away a little in the direction you go
// and fades out fast, the new one comes in from the other side on the emphasized-decelerate curve.
// Tabs of a group move sideways, groups of the rail move up or down.
Item {
    id: slot
    property int idx: 0
    property int cur: 0
    property var nav: null            // the window: navX / navY tell the direction
    readonly property bool on: idx === cur
    readonly property bool isPageSlot: true
    property bool made: false        // (all its properties are there: file and part belong together)
    property string part: ""         // V9.2.7: a page file that is several pages (Wallpaper, Motion): which one
    // the card on top scrolls away with the page: how much room it needs, and what scrolls (PageScroll.qml)
    readonly property real head: nav ? nav.headOf(idx) : 0
    readonly property alias pageItem: ld.item
    readonly property bool loading: ld.status === Loader.Loading
    property var scroller: null
    onScrollerChanged: if (on && nav) nav.scroller = scroller
    default property alias content: inner.data
    // the page itself, made when you first go there or a moment after the window opened (one after another), so
    // Settings opens fast: making every page at once (and starting all their helpers) took seconds on a laptop
    // by its file name, so the code of a page is read only when you go there (all thirty at the start made Settings
    // open twice as slow)
    property string file: ""
    // made when you first go there, never all at once (not for a search either: search.json knows what is on them)
    property bool seen: false
    // a page you left is let go after a while (its pictures, lists and helpers), and right away when Settings is
    // closed; it is made again when you come back. Not while something it started still runs. All the pages you had
    // opened stayed in memory before: 270 MB after a walk through them
    property int keepFor: 6000
    readonly property bool home: idx === 0
    function working() {
        const it = ld.item
        if (!it) return false
        if (it.holdPage === true) return true
        const r = it.resources
        for (let i = 0; i < r.length; i++) if (r[i] && r[i].running === true && r[i].command !== undefined && r[i].background !== true) return true
        return false
    }
    function letGo() {
        if (on && nav && nav.visible) return
        if (home || !ld.want) return
        if (working()) { goT.restart(); return }
        seen = false
        if (nav && nav.freed) nav.freed()
    }
    Timer { id: goT; interval: slot.keepFor; onTriggered: slot.letGo() }
    Connections {
        target: slot.nav
        ignoreUnknownSignals: true
        function onVisibleChanged() { if (slot.nav.visible) { if (slot.on) { goT.stop(); slot.seen = true } } else { goT.interval = 8000; goT.restart() } }
    }

    width: parent ? parent.width : 0
    height: parent ? parent.height : 0
    visible: inner.opacity > 0.01
    enabled: on
    z: on ? 1 : 0

    readonly property var decel: [0.05, 0.7, 0.1, 1, 1, 1]
    readonly property var accel: [0.3, 0, 0.8, 0.15, 1, 1]
    readonly property real dx: nav ? nav.navX * 56 : 0
    readonly property real dy: nav ? nav.navY * 40 : 24

    onOnChanged: {
        outAnim.stop(); inAnim.stop()
        if (on) {
            if (nav) nav.scroller = scroller
            goT.stop(); seen = true
            inner.x = slot.dx; inner.y = slot.dy; inner.opacity = 0; inner.scale = 0.985
            if (!loading) inAnim.start()
        } else {
            outX.to = -slot.dx * 0.5; outY.to = -slot.dy * 0.5
            outAnim.start()
            goT.interval = slot.keepFor; goT.restart()
        }
    }
    Component.onCompleted: { made = true; inner.opacity = on ? 1 : 0; if (on) { seen = true; if (nav) nav.scroller = scroller } }

    ParallelAnimation {
        id: inAnim
        SequentialAnimation {
            PauseAnimation { duration: M3.d(70) }
            NumberAnimation { target: inner; property: "opacity"; to: 1; duration: M3.d(260); easing.type: Easing.BezierSpline; easing.bezierCurve: slot.decel }
        }
        NumberAnimation { target: inner; property: "x"; to: 0; duration: M3.d(480); easing.type: Easing.BezierSpline; easing.bezierCurve: slot.decel }
        NumberAnimation { target: inner; property: "y"; to: 0; duration: M3.d(480); easing.type: Easing.BezierSpline; easing.bezierCurve: slot.decel }
        NumberAnimation { target: inner; property: "scale"; to: 1; duration: M3.d(480); easing.type: Easing.BezierSpline; easing.bezierCurve: slot.decel }
    }
    ParallelAnimation {
        id: outAnim
        NumberAnimation { target: inner; property: "opacity"; to: 0; duration: M3.d(110); easing.type: Easing.BezierSpline; easing.bezierCurve: slot.accel }
        NumberAnimation { id: outX; target: inner; property: "x"; duration: M3.d(160); easing.type: Easing.BezierSpline; easing.bezierCurve: slot.accel }
        NumberAnimation { id: outY; target: inner; property: "y"; duration: M3.d(160); easing.type: Easing.BezierSpline; easing.bezierCurve: slot.accel }
    }

    Item {
        id: inner
        width: parent.width
        height: parent.height
        transformOrigin: Item.Top
        Loader {
            id: ld
            anchors.fill: parent
            asynchronous: true
            onLoaded: if (slot.on && inner.opacity === 0) inAnim.start()
            onStatusChanged: if (status === Loader.Error && slot.on && inner.opacity === 0) inAnim.start()
            readonly property bool want: slot.made && slot.file !== "" && ((slot.on && slot.nav.visible) || slot.seen)
            property bool asked: false
            function get() {
                if (want === asked) return
                asked = want
                if (want) setSource(slot.file, slot.part !== "" ? { ctl: slot.nav, part: slot.part } : { ctl: slot.nav })
                else source = ""
            }
            onWantChanged: get()
            Component.onCompleted: get()
        }
    }
}
