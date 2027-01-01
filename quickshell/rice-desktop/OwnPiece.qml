import Quickshell
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import QtQuick
import "Own.js" as Own

// V10: one piece of a widget of your own (Own.js says what there is). Its middle stands at x, y of its design.
Item {
    id: p
    property var e: ({})
    property var pal: null
    property bool live: false
    property var now: new Date()
    readonly property string kind: e.t || "text"
    readonly property real s: Math.max(6, e.s || 40)
    readonly property real wide: e.k || 1
    readonly property color ink: shade(e.c || (kind === "emoji" ? "fg" : "fg"))
    function shade(c) {
        if (c.charAt(0) === "#") return c
        const q = pal
        if (!q) return "#ffffff"
        return ({ fg: q.fg, dim: q.fg3, acc: q.primary, ink: q.inkOn, acc2: q.tertiary, ink2: q.inkTertiary, soft: q.shapeFill, white: "#ffffff", black: "#101114" })[c] || q.fg
    }
    // 0 .. 1, for a ring or a bar
    function level(v) {
        if (v === "battery") return UPower.displayDevice ? UPower.displayDevice.percentage : 0
        if (v === "cpu" || v === "ram" || v === "gpu") return (Stats.st[v] || 0) / 100
        if (v === "volume") return Vol.of(Pipewire.defaultAudioSink)
        if (v === "day") return (now.getHours() * 60 + now.getMinutes()) / 1440
        if (v === "song") return Player.has ? Player.frac : 0
        return 0
    }
    function word(v) {
        const wx = BarSvc.wx
        if (v === "heat") return Math.round(Stats.st.temp || 0) + "°"
        if (v === "temp") return wx && wx.temp !== undefined ? Math.round(Number(wx.temp)) + "°" : "--°"
        if (v === "sky") return wx && wx.cond ? Tr.t(wx.cond) : "..."
        if (v === "song") return Player.has ? Player.title : Tr.t("Nothing plays")
        if (v === "artist") return Player.has ? Player.artist : ""
        if (v === "up") return String(Stats.st.up || "")
        return Math.round(level(v) * 100) + "%"
    }
    readonly property string says: kind === "time" ? now.toLocaleTimeString(Tr.loc, e.v || "HH:mm") : kind === "date" ? now.toLocaleDateString(Tr.loc, e.v || "dddd") : kind === "data" ? word(e.v) : String(e.v || "")
    readonly property bool letters: ["text", "time", "date", "data", "emoji"].indexOf(kind) >= 0
    width: letters ? tx.width : kind === "bar" ? s * 4 * wide : kind === "icon" ? s : kind === "shape" && wide > 1 ? s * wide : s
    height: letters ? Math.max(tx.implicitHeight, s * 0.8) : kind === "bar" ? Math.max(10, s * 0.5) : kind === "shape" && wide < 1 ? s / wide : s
    x: (e.x || 0) - width / 2
    y: (e.y || 0) - height / 2
    rotation: e.r || 0
    opacity: e.a === undefined ? 1 : e.a
    PwObjectTracker { objects: p.e.v === "volume" && Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : [] }
    transform: Scale { origin.x: p.width / 2; origin.y: p.height / 2; xScale: p.e.m ? -1 : 1 }
    Text { id: tx
        visible: p.letters; text: p.letters ? p.says : ""; textFormat: Text.PlainText; color: p.ink; horizontalAlignment: Text.AlignHCenter; anchors.centerIn: parent
        font.family: p.kind === "emoji" ? "Noto Color Emoji" : p.e.f || (p.kind === "time" ? Fonts.numbers : Fonts.main); font.pixelSize: p.s; font.weight: p.kind === "emoji" ? Font.Normal : p.e.b ? Font.Black : Font.Medium
        width: p.kind === "data" && p.wide > 1 ? Math.min(p.wide, implicitWidth) : implicitWidth; elide: Text.ElideRight }
    Loader { anchors.fill: parent; active: !p.letters; sourceComponent: ({ icon: cIcon, shape: cShape, photo: cPhoto, ring: cRing, bar: cBar })[p.kind] || null }
    Component { id: cIcon; Item { MIcon { anchors.centerIn: parent; name: p.e.v || "star"; glyph: ""; size: p.s; color: p.ink } } }
    Component { id: cShape; Item {
        readonly property bool plain: ["circle", "square", "pill"].indexOf(p.e.v) >= 0
        Rectangle { visible: parent.plain; anchors.fill: parent; color: p.ink; radius: p.e.v === "square" ? Math.min(width, height) * 0.16 : Math.min(width, height) / 2 }
        Blob { visible: !parent.plain; anchors.centerIn: parent; width: p.s; height: p.s; keepShape: true; kind: parent.plain ? "circle" : p.e.v || "cookie"; color: p.ink; SlowSpin { turn: 360; period: 60000; running: p.live && p.e.n === true } } } }
    Component { id: cPhoto; ShapeImage { source: p.e.v ? "file://" + p.e.v.split("/").map(encodeURIComponent).join("/") : ""; kind: p.e.f || "cookie"; fallbackIcon: "image" } }
    Component { id: cRing; WavyArc { thick: Math.max(4, p.s * 0.085); waves: Math.round(8 + p.s / 14); moving: false; value: Math.max(0.01, p.level(p.e.v)); color: p.ink; track: p.pal ? p.pal.track : "#33ffffff" } }
    Component { id: cBar; WavyLine { thick: Math.max(4, p.s * 0.2); handle: false; moving: false; value: Math.max(0.01, p.level(p.e.v)); color: p.ink; track: p.pal ? p.pal.track : "#33ffffff" } }
}
