import QtQuick
import "Looks.js" as Looks

// V9.1.7: what is in a desktop widget, by its name, for the lock screen (LockWidget.qml). natW, natH: its natural size, the same
// as on the desktop (shell.qml).
Item {
    id: wb
    property string wid: ""
    property var pal: null
    property real bg: 1
    property string sty: ""
    property var conf: ({})
    property bool running: true
    property string color: ""
    property bool flip: false
    readonly property bool free: wid === "visualizer"
    readonly property bool mine: wid.indexOf("own") === 0          // a widget of your own (OwnMaker.qml)
    readonly property var sizes: ({ media: [400, 120], resources: [160, 380], battery: [280, 110], focus: [260, 300], week: [440, 122], month: [330, 310], count: [210, 210], photo: [260, 260],
        world: [360, 182], net: [330, 150], words: [760, 280], date: [190, 190], sky: [260, 340], player: [320, 420], storage: [330, 76], trio: [330, 104],
        forecast: [360, 240], solar: [320, 372], cradle: [380, 236], music: [420, 250], datepill: [220, 52], visualizer: [600, 160] })
    readonly property var size: sizes[wid] || [300, 200]
    readonly property int natW: ld.item && ld.item.wantW ? Math.max(wid === "datepill" ? 160 : 0, Math.ceil(ld.item.wantW)) : size[0]
    readonly property int natH: ld.item && ld.item.wantH ? Math.ceil(ld.item.wantH) : size[1]
    readonly property string shape: { const s = sty !== "" ? sty : (conf.style || ""); return s === "auto" ? "" : s }
    // V10: one of the new looks, or a new widget
    readonly property bool fresh: Looks.has(wid, shape)
    Component { id: cFresh; WidgetLook { wid: wb.wid; look: wb.shape; pal: wb.pal; bg: wb.bg; running: wb.running; conf: wb.conf } }
    Loader {
        id: ld
        anchors.fill: parent
        sourceComponent: wb.mine ? cOwn : wb.fresh ? cFresh : ({ media: cMedia, resources: cRes, battery: cBat, focus: cFocus, week: cWeek, month: cMonth, count: cCount, photo: cPhoto, world: cWorld, net: cNet, words: cWords, solar: cSolar, cradle: cCradle,
            date: cDate, sky: cSky, player: cPlayer, storage: cStorage, trio: cTrio, forecast: cForecast, music: cMusic, datepill: cPill, visualizer: cViz })[wb.wid] || null
    }
    Component { id: cOwn; OwnWidget { readonly property int wantW: natW; readonly property int wantH: natH; make: wb.conf.make || null; pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cMedia; MediaWidget { pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cRes; ResourcesWidget { pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cBat; BatteryWidget { pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cFocus; FocusWidget { pal: wb.pal; bg: wb.bg; guest: true; focusMin: wb.conf.focus !== undefined ? wb.conf.focus : 25 } }
    Component { id: cMonth; MonthWidget { pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cWeek; WeekWidget { pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cCount; CountWidget { pal: wb.pal; bg: wb.bg; running: wb.running; shape: wb.shape; day: wb.conf.day || ""; title: wb.conf.title || "" } }
    Component { id: cPhoto; PhotoWidget { pal: wb.pal; bg: wb.bg; running: wb.running; shape: wb.shape; photo: wb.conf.photo || ""; every: wb.conf.every !== undefined ? wb.conf.every : 10 } }
    Component { id: cWorld; WorldWidget { pal: wb.pal; bg: wb.bg; running: wb.running; cities: wb.conf.cities || "london,newyork,tokyo" } }
    Component { id: cNet; NetWidget { pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cWords; WordsWidget { pal: wb.pal; bg: wb.bg; running: wb.running; middle: wb.shape === "middle" } }
    Component { id: cSolar; SolarWidget { pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cCradle; CradleWidget { pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cDate; DateWidget { pal: wb.pal; bg: wb.bg; running: wb.running; shape: wb.shape !== "" ? wb.shape : "flower" } }
    Component { id: cSky; SkyWidget { pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cPlayer; PlayerWidget { pal: wb.pal; bg: wb.bg; running: wb.running; words: wb.conf.words !== false } }
    Component { id: cStorage; StorageWidget { pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cTrio; TrioWidget { pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cForecast; ForecastWidget { pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cMusic; MusicCardWidget { pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cPill; DatePillWidget { pal: wb.pal; bg: wb.bg; running: wb.running } }
    Component { id: cViz
        Item {
            id: vh
            readonly property string edge: wb.conf.edge || (wb.flip ? "top" : "bottom")
            readonly property string style: wb.sty !== "" ? wb.sty : (wb.conf.style || "rounded")
            readonly property bool side: (edge === "left" || edge === "right")
            VizWidget { anchors.centerIn: parent
                width: vh.side ? parent.height : parent.width; height: vh.side ? parent.width : parent.height; rotation: !vh.side ? 0 : (vh.edge === "left" ? 90 : -90)
                running: wb.running; style: vh.style; flip: vh.edge === "top"; pal: wb.pal; colorMode: wb.color !== "" ? wb.color : "accent"
                nBars: Number(wb.conf.bars || 64); shape: wb.conf.shape || "square"; spacing: wb.conf.gap || "normal"; gain: Number(wb.conf.gain || 1.4) }
        }
    }
}
