import QtQuick
import Quickshell.Widgets
import "Skins.js" as Skins

// V10: what a style draws on a surface of the shell, above its color and below what is in it (Settings > Appearance > Styles): the
// fibres of Paper, the scan lines of Terminal, the gel of Frutiger Aero, the gold lines of Luxe, the dots of Manga, the slow
// light of Fluid, the soft rim of Dynamic, and the clear pane of Liquid Glass. Material draws nothing. Put it first into the card: Skin { r: 26 }
Item {
    id: sk
    property real r: 0                  // how round the surface is
    property real k: 1                  // how much of it is there (a widget without a card: 0)
    property bool edge: true            // false: the surface has an outline of its own (it is one piece with the bar)
    property var spot: null             // Liquid Glass on the wallpaper: where it lies, { x, y, w, h } of the screen, 0 .. 1
    property bool live: false           // it may move by itself (Fluid)
    property color tint: "transparent"  // Liquid Glass: its own color
    property string look: Look.skin
    readonly property bool still: Look.covered || Look.calm || Look.eco || Look.locked
    readonly property string wallpaper: Look.wall
    readonly property color own: Look.accentHi
    readonly property bool big: width > 130 && height > 84
    property bool day: Look.light
    // its lines: of the style, or (the style in the colors of the wallpaper) made from the key color
    readonly property var c: pal || ({ line: Qt.alpha(own, 0.5), key: own, fg: day ? "#1a1a1a" : "#f4f4f4", surface: "transparent", card: "transparent" })
    property var pal: Look.sk
    anchors.fill: parent
    visible: look !== "material" && k > 0.02 && width > 4 && height > 4
    opacity: Math.min(1, k)
    Loader { anchors.fill: parent; active: sk.visible; sourceComponent: ({ paper: cPaper, terminal: cTerm, aero: cAero, luxe: cLuxe, manga: cManga, fluid: cFluid, liquid: cGlass, dynamic: cMist })[sk.look] || null }

    component Tile: Image { anchors.fill: parent; fillMode: Image.Tile; horizontalAlignment: Image.AlignLeft; verticalAlignment: Image.AlignTop; smooth: false }

    Component { id: cPaper
        Item {
            Rectangle { z: -1; visible: sk.edge; anchors.fill: parent; anchors.margins: -1; anchors.topMargin: 2; anchors.bottomMargin: -3; color: Qt.rgba(0.16, 0.1, 0.04, 0.16); radius: sk.r }
            Rectangle { z: -1; visible: sk.edge; anchors.fill: parent; color: sk.c.surface; radius: sk.r }
            Tile { source: Qt.resolvedUrl("skins/paper.png"); opacity: sk.day ? 0.9 : 0.5 }
            Rectangle { anchors.fill: parent; color: "transparent"; visible: sk.edge; radius: sk.r; border.width: 1; border.color: sk.c.line }
            Rectangle { anchors.fill: parent; anchors.margins: 5; visible: sk.edge && sk.big; color: "transparent"; border.width: 1; border.color: Qt.alpha(sk.c.fg, 0.16) }
        }
    }
    Component { id: cTerm
        Item {
            Tile { source: Qt.resolvedUrl("skins/scan.png"); opacity: sk.day ? 0.12 : 0.5 }
            Rectangle { anchors.fill: parent; visible: sk.edge; color: "transparent"; border.width: 1; border.color: sk.c.line }
            Repeater { model: sk.edge && sk.height > 30 ? 4 : 0
                delegate: Item { required property int index; readonly property bool rt: index % 2 === 1; readonly property bool lo: index > 1; readonly property int n: sk.big ? 14 : 8
                    x: rt ? sk.width - n : 0; y: lo ? sk.height - n : 0; width: n; height: n
                    Rectangle { width: parent.width; height: 2; y: parent.lo ? parent.height - 2 : 0; color: sk.c.key }
                    Rectangle { width: 2; height: parent.height; x: parent.rt ? parent.width - 2 : 0; color: sk.c.key } } }
        }
    }
    Component { id: cAero
        Item {
            // the light from below, the gel on the upper half, a bright rim
            Rectangle { anchors.fill: parent; radius: sk.r; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, 1, 1, sk.day ? 0.5 : 0.16) } GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, sk.day ? 0.12 : 0.02) } GradientStop { position: 1; color: Qt.alpha(sk.c.key, sk.day ? 0.3 : 0.34) } } }
            Rectangle { x: 2; y: 2; width: parent.width - 4; height: Math.min((parent.height - 4) * 0.48, 90); radius: Math.max(0, Math.min(sk.r - 2, height / 2)); gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, 1, 1, sk.day ? 0.72 : 0.34) } GradientStop { position: 1; color: Qt.rgba(1, 1, 1, sk.day ? 0.16 : 0.05) } } }
            Loader { active: sk.big; anchors.fill: parent; sourceComponent: ClippingRectangle { color: "transparent"; radius: sk.r
                Image { anchors.right: parent.right; anchors.bottom: parent.bottom; width: Math.min(220, sk.width * 0.7); height: width * 150 / 220; source: Qt.resolvedUrl("skins/bubbles.svg"); sourceSize: Qt.size(Math.ceil(width), Math.ceil(height)); opacity: sk.day ? 0.85 : 0.5 } } }
            Rectangle { anchors.fill: parent; visible: sk.edge; radius: sk.r; color: "transparent"; border.width: 1; border.color: Qt.darker(sk.c.line, 1.12) }
            Rectangle { anchors.fill: parent; anchors.margins: 1; visible: sk.edge; radius: Math.max(0, sk.r - 1); color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, sk.day ? 0.85 : 0.42) }
        }
    }
    Component { id: cLuxe
        Item {
            Rectangle { anchors.fill: parent; radius: sk.r; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, 0.93, 0.78, sk.day ? 0.5 : 0.1) } GradientStop { position: 0.38; color: Qt.rgba(1, 0.93, 0.78, 0) } GradientStop { position: 1; color: Qt.rgba(0, 0, 0, sk.day ? 0.04 : 0.34) } } }
            Rectangle { anchors.fill: parent; visible: sk.edge; radius: sk.r; color: "transparent"; border.width: 1; border.color: Qt.alpha(sk.c.key, 0.72) }
            Rectangle { anchors.fill: parent; anchors.margins: 4; visible: sk.edge && sk.big; radius: Math.max(0, sk.r - 4); color: "transparent"; border.width: 1; border.color: Qt.alpha(sk.c.key, 0.22) }
        }
    }
    Component { id: cManga
        Item {
            Rectangle { z: -1; visible: sk.edge; x: sk.big ? 6 : 3; y: x; width: parent.width; height: parent.height; color: sk.day ? "#0b0b0b" : "#8a8a8a" }
            Rectangle { z: -1; visible: sk.edge; anchors.fill: parent; color: sk.c.card }
            // a halftone that thins out from the corner
            Item { visible: sk.big; clip: true; anchors.right: parent.right; anchors.bottom: parent.bottom; width: Math.min(300, sk.width); height: Math.min(220, sk.height)
                Image { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 300; height: 220; source: sk.big ? Qt.resolvedUrl(sk.day ? "skins/tone-black.png" : "skins/tone-white.png") : "" } }
            Rectangle { anchors.fill: parent; visible: sk.edge; color: "transparent"; border.width: sk.big ? 3 : 2; border.color: sk.c.line }
        }
    }
    Component { id: cFluid
        ClippingRectangle {
            id: fl
            radius: sk.r; color: "transparent"
            property real t: 0.6
            Timer { interval: 66; repeat: true; running: sk.live && sk.visible && !sk.still; onTriggered: fl.t += 0.012 }
            readonly property real s: Math.max(60, Math.min(460, Math.max(sk.width, sk.height) * 0.9))
            component Blob_: Image { property real a: 0; property real b: 0; width: fl.s; height: fl.s; sourceSize: Qt.size(200, 200); x: sk.width * (0.5 + 0.46 * Math.sin(fl.t * 0.7 + a)) - width / 2; y: sk.height * (0.5 + 0.5 * Math.cos(fl.t * 0.9 + b)) - height / 2 }
            Blob_ { a: 0.3; b: 1.2; source: Qt.resolvedUrl("skins/blob-violet.svg"); opacity: sk.day ? 0.42 : 0.5 }
            Blob_ { a: 2.9; b: 3.7; source: Qt.resolvedUrl("skins/blob-blue.svg"); opacity: sk.day ? 0.36 : 0.34 }
            Blob_ { a: 4.8; b: 0.2; width: fl.s * 0.66; height: width; source: Qt.resolvedUrl("skins/blob-pink.svg"); opacity: sk.day ? 0.34 : 0.24 }
            Rectangle { anchors.fill: parent; visible: sk.edge; radius: sk.r; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, sk.day ? 0.6 : 0.14) }
        }
    }
    Component { id: cMist
        Item {
            // light from above, and a rim that is brighter at the top, like the edge of a pane
            Rectangle { anchors.fill: parent; radius: sk.r; visible: sk.edge; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(1, 1, 1, sk.day ? 0.2 : 0.055) } GradientStop { position: sk.big ? 0.4 : 1; color: Qt.rgba(1, 1, 1, sk.day ? 0.03 : 0) } } }
            Rectangle { anchors.fill: parent; visible: sk.edge; radius: sk.r; color: "transparent"; border.width: 1; border.color: Qt.rgba(1, 1, 1, sk.day ? 0.36 : 0.09) }
        }
    }
    Component { id: cGlass
        Item {
            Image { id: wall; visible: false; width: 960; height: 540; asynchronous: true; sourceSize.width: 960; source: sk.spot && sk.wallpaper !== "" ? "file://" + sk.wallpaper.split("/").map(encodeURIComponent).join("/") : "" }
            ShaderEffect {
                anchors.fill: parent
                fragmentShader: Qt.resolvedUrl("glass.frag.qsb")
                // the picture fills the screen: what is cut off at its sides
                readonly property real pa: wall.implicitHeight > 0 ? wall.implicitWidth / wall.implicitHeight : 1.78
                readonly property real sa: sk.spot && sk.spot.a ? sk.spot.a : 1.78
                readonly property real cx: pa > sa ? sa / pa : 1
                readonly property real cy: pa > sa ? 1 : pa / sa
                property var source: wall
                property real w: width
                property real h: height
                property real r: sk.r
                property real sx: sk.spot ? 0.5 + (sk.spot.x - 0.5) * cx : 0
                property real sy: sk.spot ? 0.5 + (sk.spot.y - 0.5) * cy : 0
                property real sw: sk.spot ? sk.spot.w * cx : 1
                property real sh: sk.spot ? sk.spot.h * cy : 1
                property real pic: sk.spot && wall.status === Image.Ready ? 1 : 0
                property real lit: sk.edge ? (sk.day ? 1 : 0.8) : 0.35
                property color tint: sk.tint
            }
        }
    }
}
