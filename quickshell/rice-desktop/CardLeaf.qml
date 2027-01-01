import QtQuick

// V8.40: what stands in a card of the bar (BarPop.qml): its row of tabs and its page, for one kind of card. The card has two of
// these, so when you click another module the one that goes and the one that comes slide past each other, both whole; before,
// the new one flashed up, went out and faded in again. It hands the card's colors on to its page (bp) and keeps its own tab.
Item {
    id: lf
    property var pop: null
    property string kind: ""
    property bool islandPanel: false
    readonly property real narrowWidth: pop.cardW(kind)
    readonly property bool wide: islandPanel && pop.widePanels && pop.cardW(kind, true) - narrowWidth >= 196
        && ["calendar", "weather", "system", "music"].includes(kind)
    readonly property bool trayExpanded: kind === "traylist" && !!ld.item && ld.item.expanded
    property var trayItem: null
    onKindChanged: if (kind !== "tray") trayItem = null
    property real off: 0                     // where it is: 0 in place, -1 and 1 beside the card
    readonly property bool front: !!pop && pop.leaf === lf
    // what the pages read
    readonly property var pal: pop.pal
    readonly property color fg: pop.fg
    readonly property color dim: pop.dim
    readonly property color acc: pop.acc
    readonly property color ink: pop.ink
    readonly property color chip: pop.chip
    readonly property color cont: pop.cont
    readonly property color inkCont: pop.inkCont
    readonly property color hugFill: pop.hugFill
    readonly property bool hug: pop.hug
    readonly property bool clippedReveal: pop.joinSpan > 0 || pop.rooted
    readonly property bool settled: pop.t >= 0.99
    readonly property bool ready: ld.sourceComponent === null || ld.status === Loader.Ready || ld.status === Loader.Error
    readonly property real t: clippedReveal ? 1 : pop.t
    readonly property var wx: pop.wx
    readonly property var st: pop.st
    readonly property var sink: pop.sink
    readonly property bool open: pop.open && front
    enabled: open
    readonly property int tab: pop.tabs[kind] || 0
    readonly property var memo: pop.memo
    function setTab(i) { pop.setTab(kind, i) }
    function close() { pop.close() }
    function grab() { pop.grab() }
    function gb(v) { return pop.gb(v) }

    readonly property var mine: {
        const tabs = pop.pages[kind] || []
        return wide && kind === "calendar" ? [["calendar_month", Tr.t("Today")]].concat(tabs.slice(1)) : tabs
    }
    readonly property int tabH: mine.length > 1 ? 38 : 0
    readonly property int headH: tabH > 0 ? tabH + 14 : 0
    width: kind === "traylist" && front ? pop.width : pop.cardW(kind, wide || trayExpanded)
    readonly property real pagePad: kind === "tray" ? 8 : pop.pad
    readonly property real want: kind === "tray" ? (ld.item ? ld.item.implicitHeight : 100) + 2 * pagePad
        : kind === "control" && pop.controlPage ? pop.controlPage.panelH : Math.min(436, Math.max(wide ? 198 : 0, ld.item ? ld.item.implicitHeight : 240) + pop.pad * 2 + headH)
    height: pop.height
    visible: kind !== "" && Math.abs(off) < 0.999
    x: (pop.width - width) / 2 + off * (pop.width + 10)
    opacity: Math.min(1, 1.45 - Math.abs(off) * 1.45)          // (it does not end hard at the card's side)
    NumberAnimation { id: go; target: lf; property: "off"; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph; onFinished: if (!lf.front) lf.kind = "" }
    function put(v) { go.stop(); off = v }
    function slide(v) { go.stop(); go.to = v; go.duration = pop.glide; go.start() }

    Tabs { visible: lf.tabH > 0; x: (parent.width - width) / 2; y: lf.pop.pad
        width: (lf.wide ? lf.narrowWidth + 48 : parent.width) - 2 * lf.pop.pad; height: lf.tabH; tabs: lf.mine; at: lf.tab
        acc: lf.acc; ink: lf.ink; chip: lf.chip; dim: lf.dim; onPicked: function(i) { lf.setTab(i) } }
    Loader {
        active: lf.wide && (lf.open || lf.pop.visible)
        x: lf.pagePad
        y: lf.pagePad + lf.headH
        width: Math.max(0, page.x - x - 18)
        height: Math.max(0, lf.height - y - lf.pagePad)
        sourceComponent: IslandSummary { bp: lf; shownPage: ld.item }
    }
    Item {
        id: page
        width: (lf.wide ? lf.narrowWidth : lf.width) - 2 * lf.pagePad
        x: lf.width - lf.pagePad - width
        y: lf.pagePad + lf.headH
        height: Math.max(0, lf.height - y)
        clip: lf.wide
        Loader {
            id: ld
            width: parent.width
            // Kept while the card folds away.
            active: (lf.pop.visible || (lf.open && (lf.clippedReveal || lf.pop.embeddedInto || lf.kind === "traylist")))
                && lf.kind !== "" && lf.kind !== "control"
            asynchronous: lf.clippedReveal && lf.kind !== "tray" && lf.kind !== "traylist"
            sourceComponent: ({ music: cMusic, system: cSystem, weather: cWeather, calendar: cCal, sound: cSound, bluetooth: cBt, wifi: cWifi, battery: cBatt, power: cPower, tray: cTray, traylist: cTrayList })[lf.kind] || null
        }
    }
    Component { id: cMusic; CardMusic { bp: lf } }
    Component { id: cSystem; CardSystem { bp: lf } }
    Component { id: cWeather; CardWeather { bp: lf } }
    Component { id: cCal; CardCalendar { bp: lf } }
    Component { id: cSound; CardSound { bp: lf } }
    Component { id: cBt; CardBluetooth { bp: lf } }
    Component { id: cWifi; CardWifi { bp: lf } }
    Component { id: cBatt; CardBattery { bp: lf } }
    Component { id: cPower; CardPower { bp: lf } }
    Component {
        id: cTrayList
        TrayList {
            pal: lf.pal; filter: lf.pop.trayFilter; opened: lf.open
            split: lf.pop.areaW >= 596
            listWidth: lf.narrowWidth - 2 * lf.pagePad
            onClose: lf.close()
        }
    }
    Component {
        id: cTray
        TrayMenu { pal: lf.pal; item: lf.trayItem; enabled: lf.open; onClose: lf.close() }
    }
}
