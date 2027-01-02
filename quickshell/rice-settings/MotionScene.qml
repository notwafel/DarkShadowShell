import QtQuick
import "motion.js" as Mo

// V9.1.4: a small desktop that plays a motion style with the numbers Hyprland really gets (motion.js): a window opens beside
// another one, closes again, then the workspace changes and comes back. One clock (ms) moves everything, and it only runs while
// somebody looks. Standing still it shows a window half way, with the place it goes to.
Item {
    id: sc
    property string style: "material"
    property real pct: 100
    property bool playing: false
    property string wall: ""
    property real pose: 90                    // the moment of the opening that the still picture shows
    readonly property real u: width / 100
    // the acts: when each one starts, and the end
    readonly property var acts: [300, 1700, 2900, 4300, 5500]
    readonly property int act: !playing || ms < acts[0] ? -1 : ms < acts[1] ? 0 : ms < acts[2] ? 1 : 2
    property real ms: acts[0] + pose
    onPlayingChanged: ms = playing ? 0 : acts[0] + pose
    onPoseChanged: if (!playing) ms = acts[0] + pose
    function jump(i) { ms = acts[i] - 120 }
    FrameAnimation { running: sc.playing && sc.visible; onTriggered: { const n = sc.ms + Math.min(50, frameTime * 1000); sc.ms = n > sc.acts[4] ? 0 : n } }

    function clamp(v) { return Math.max(0, Math.min(1, v)) }
    function p(leaf, act) { return Mo.at(style, leaf, ms - acts[act], pct) }
    // the tiled places, with the gaps under the bar
    readonly property real gap: 2.2 * u
    readonly property real under: 6.4 * u
    readonly property real ww: width - 2 * gap
    readonly property real wh: height - under - gap
    readonly property var full: ({ x: gap, y: under, w: ww, h: wh })
    readonly property var spotA: ({ x: gap, y: under, w: (ww - gap) / 2, h: wh })
    readonly property var spotB: ({ x: gap + (ww + gap) / 2, y: under, w: (ww - gap) / 2, h: wh })
    readonly property bool there: ms >= acts[0] && ms < acts[2]                 // the second window: from its opening to the end of its close
    readonly property real mv: ms < acts[1] ? p("windowsMove", 0) : 1 - p("windowsMove", 1)
    readonly property var ra: ({ x: full.x, y: full.y, w: full.w + (spotA.w - full.w) * mv, h: full.h })
    readonly property var rb: ms < acts[1] ? Mo.windowAt(Mo.kind(style, "windowsIn"), p("windowsIn", 0), spotB, width, height)
                                           : Mo.windowAt(Mo.kind(style, "windowsOut"), 1 - p("windowsOut", 1), spotB, width, height)
    readonly property real ab: ms < acts[1] ? clamp(p("fadeIn", 0)) : 1 - clamp(p("fadeOut", 1))
    // the workspaces: there and back
    readonly property bool back: ms >= acts[3]
    readonly property real wk: ms < acts[2] ? 0 : p("workspaces", back ? 3 : 2)
    readonly property string wst: Mo.kind(style, "workspaces")
    readonly property var w1: ms < acts[2] ? ({ x: 0, y: 0, a: 1 }) : back ? Mo.workspaceAt(wst, wk, -1, false, width, height) : Mo.workspaceAt(wst, wk, 1, true, width, height)
    readonly property var w2: ms < acts[2] ? ({ x: width, y: 0, a: 0 }) : back ? Mo.workspaceAt(wst, wk, -1, true, width, height) : Mo.workspaceAt(wst, wk, 1, false, width, height)

    component Win: Item {
        id: win
        property var r: ({ x: 0, y: 0, w: 10, h: 10 })     // where it is now
        property var home: r                                // its real size: it is drawn at that and stretched, as the compositor does it
        property color tone: M3.primary
        property int look: 0
        width: home.w; height: home.h
        transform: [ Scale { xScale: win.r.w / Math.max(1, win.home.w); yScale: win.r.h / Math.max(1, win.home.h) }, Translate { x: win.r.x; y: win.r.y } ]
        Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * 2.6 * sc.u; color: M3.surfaceLow; border.width: Math.max(1, 0.45 * sc.u); border.color: win.tone }
        Row { x: 3 * sc.u; y: 3 * sc.u; spacing: 1.2 * sc.u
            Repeater { model: 3; Rectangle { required property int index; width: 1.9 * sc.u; height: width; radius: width / 2; color: win.tone; opacity: 1 - index * 0.3 } } }
        // a terminal, a page, a player
        Column {
            visible: win.look !== 2
            x: 3 * sc.u; y: 8.5 * sc.u; spacing: 1.9 * sc.u
            Repeater { model: win.look === 0 ? [0.62, 0.4, 0.74, 0.3, 0.52] : [0.86, 0.7, 0.8]
                Rectangle { required property var modelData; required property int index; width: (win.width - 6 * sc.u) * modelData; height: (win.look === 1 && index === 0 ? 8 : 1.7) * sc.u; radius: Math.min(height / 2, 1.6 * sc.u); color: index === 0 ? win.tone : M3.surfaceHighest; opacity: index === 0 ? 0.75 : 1 } }
        }
        Blob { visible: win.look === 2; anchors.centerIn: parent; width: Math.min(win.width, win.height) * 0.46; height: width; kind: "cookie"; color: win.tone; opacity: 0.8 }
    }

    // the screen
    Item {
        anchors.fill: parent; clip: true
        Rectangle { anchors.fill: parent; color: M3.surfaceHighest }
        Blob { visible: sc.wall === ""; x: sc.width * 0.55; y: -sc.height * 0.3; width: sc.width * 0.6; height: width; kind: Prefs.accentShape; color: M3.primaryContainer }
        Image { anchors.fill: parent; source: sc.wall; visible: status === Image.Ready; asynchronous: true; fillMode: Image.PreserveAspectCrop; sourceSize.width: 640 }
        Item {
            width: parent.width; height: parent.height; x: sc.w1.x; y: sc.w1.y; opacity: sc.w1.a; visible: opacity > 0.004
            Win { r: sc.ra; home: ({ w: sc.ra.w, h: sc.ra.h }); look: 0; tone: M3.secondary }
            // where the window goes to
            Rectangle { visible: !sc.playing; x: sc.spotB.x; y: sc.spotB.y; width: sc.spotB.w; height: sc.spotB.h; radius: M3.sq ? 0 : M3.rk * 2.6 * sc.u; color: M3.alpha(M3.primary, 0.12); border.width: 1; border.color: M3.alpha(M3.primary, 0.5) }
            Win { visible: sc.there && sc.ab > 0.004; opacity: sc.ab; r: sc.rb; home: sc.spotB; look: 1; tone: M3.primary }
        }
        Item {
            width: parent.width; height: parent.height; x: sc.w2.x; y: sc.w2.y; opacity: sc.w2.a; visible: sc.ms >= sc.acts[2] && opacity > 0.004
            Win { r: sc.spotA; look: 2; tone: M3.primary }
            Win { r: sc.spotB; look: 1; tone: M3.tertiary }
        }
        // the bar stays where it is
        Rectangle { width: parent.width; height: 4.2 * sc.u; color: M3.surfaceLowest; opacity: 0.94
            Row { x: 3 * sc.u; anchors.verticalCenter: parent.verticalCenter; spacing: 1.1 * sc.u
                Repeater { model: 3; Rectangle { required property int index; readonly property bool on: index === (sc.ms >= sc.acts[2] && !sc.back ? 1 : 0); width: (on ? 5 : 1.8) * sc.u; height: 1.8 * sc.u; radius: height / 2; color: on ? M3.primary : M3.outline; Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } } } } }
            Rectangle { anchors.centerIn: parent; width: 9 * sc.u; height: 1.8 * sc.u; radius: height / 2; color: M3.inkDim; opacity: 0.6 } }
    }
}
