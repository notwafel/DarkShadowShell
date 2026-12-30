import QtQuick
import QtQuick.Shapes

// V9.1.7: the skin of a card that is one piece with the part of the bar it comes out of, in every style of the bar: the card
// itself, a short neck up to its host (a pill, a notch, the whole bar) and soft inward corners wherever one is wider than the
// other. It lies in the card's shape (same size). The host reads `outL`, `outR` (how round its corners on this side may still
// be) and, a notch, `reach` (how far it opens for the card). BarPop.qml and DynIsland.qml use it.
Item {
    id: j
    property color fill: "#141414"
    property bool down: true
    property var host: null                    // { hx, hw, hr }: where it is in the bar, how wide, how round
    property real at: 0                        // where this card's left side is in the bar
    property real neckH: 0                     // the room between the host and the card
    property real wallL: 0                     // 1: this side lies on the edge of the screen
    property real wallR: 0
    property real r: 28
    property bool roundedJoin: false
    property real shoulderProgress: -1
    property bool grows: false                 // the host opens as wide as the card (a notch)

    // it takes hold while the first bit comes out
    property real progress: Math.max(0, Math.min(1, height / 26))
    readonly property real k: progress * progress * (3 - 2 * progress)
    // how far a host that opens as wide as the card (a notch) has opened: the bar sets it while a card pours out
    // (BarPop.qml, DynIsland.qml); a card that does not passes it, and the host then opens with the card's height (k)
    property real reach: -1
    readonly property real neck: neckH * Math.min(1, height / 40)
    readonly property real hl: host ? host.hx - at : 0
    readonly property real hr: host ? host.hx + host.hw - at : width
    readonly property real hround: host && !Look.sq ? host.hr : 0
    // how far the card stands out at each side (below 0: the host does)
    readonly property real sl: grows ? Math.min(0, hl) : hl
    readonly property real sr: grows ? Math.min(0, width - hr) : width - hr
    function ear(s) {
        if (s < 0) return Math.min(22, height * 0.5, -s * 0.55)
        // When the card is wider, the concave shoulder sits above its top edge.
        // Leave a little of the panel's own rounding visible beyond the shoulder.
        return roundedJoin && host ? Math.min(24, hround + 4, height * 0.5, s) : Math.min(neck, s * 0.4)
    }
    // The host rounds into the card as it grows. Parts of the host beyond the card keep their corners.
    readonly property real corner: hround * (1 - k)
    readonly property real shoulder: shoulderProgress >= 0 ? shoulderProgress
        : roundedJoin ? Math.max(0, Math.min(1, height / 26)) : k
    readonly property real el: Look.sq ? 0 : ear(sl) * shoulder * (1 - wallL)
    readonly property real er: Look.sq ? 0 : ear(sr) * shoulder * (1 - wallR)
    readonly property real bend: Look.sq ? 0 : Math.min(height / 2, width / 2, r)
    // the card's corners toward the bar, and the ones left to the host
    function mine(s, e) { return s <= 0 ? 0 : Math.max(0, Math.min(bend, s - e)) }
    function rest(s, e) {
        const free = Math.min(hround, Math.max(0, -s - e - (roundedJoin ? 1 : 0)))
        const covered = Math.max(0, Math.min(1, s / Math.max(1, hround)))
        return roundedJoin ? Math.max(corner * (1 - covered), free) : corner + free * k
    }
    readonly property real outL: rest(sl, el)
    readonly property real outR: rest(sr, er)
    readonly property real open: grows ? (reach < 0 ? k : Math.max(0, Math.min(1, reach))) : 0
    readonly property real tl: mine(sl, el)
    readonly property real tr: mine(sr, er)
    readonly property real nl: Math.max(0, hl)
    readonly property real nr: Math.min(width, hr)
    readonly property real bl: bend * (1 - wallL)
    readonly property real br: bend * (1 - wallR)

    property Item paintParent: null
    property real hostHeight: 0
    property bool includeHost: false
    readonly property var skin: [bg, neckRect, leftEar, rightEar, leftWall, rightWall, hostBg]

    component Outline: Item {
        property real topLeftRadius: 0
        property real topRightRadius: 0
        property real bottomLeftRadius: 0
        property real bottomRightRadius: 0
    }
    component Shoulder: Item {
        property real r: 0
        property int turn: 0
        width: r; height: r
        visible: r > 0.5
        readonly property Item ball: Item {
            parent: parentShoulder
            width: parentShoulder.r * 2; height: width
            x: parentShoulder.turn === 0 || parentShoulder.turn === 3 ? 0 : -parentShoulder.r
            y: parentShoulder.turn < 2 ? 0 : -parentShoulder.r
        }
        id: parentShoulder
    }
    Outline {
        id: bg
        anchors.fill: parent
        topLeftRadius: j.down ? j.tl : j.bl; topRightRadius: j.down ? j.tr : j.br
        bottomLeftRadius: j.down ? j.bl : j.tl; bottomRightRadius: j.down ? j.br : j.tr
        Frame { visible: Look.sq && Look.frameIn > 0 }
    }
    Outline { id: neckRect; visible: j.neck > 0.01 && width > 0; x: j.nl; width: Math.max(0, j.nr - j.nl); height: j.neck; y: j.down ? -height : j.height }
    Shoulder { id: leftEar; r: j.el; turn: j.sl > 0 ? (j.down ? 2 : 1) : (j.down ? 1 : 2); x: (j.sl > 0 ? j.nl : 0) - r
        y: j.down ? (j.sl > 0 ? -r : -j.neck) : j.height + (j.sl > 0 ? 0 : j.neck - r) }
    Shoulder { id: rightEar; r: j.er; turn: j.sr > 0 ? (j.down ? 3 : 0) : (j.down ? 0 : 3); x: j.sr > 0 ? j.nr : j.width
        y: j.down ? (j.sr > 0 ? -r : -j.neck) : j.height + (j.sr > 0 ? 0 : j.neck - r) }
    Shoulder { id: leftWall; r: Look.sq ? 0 : j.wallL * 20; turn: j.down ? 0 : 3; x: 0; y: j.down ? j.height : -r }
    Shoulder { id: rightWall; r: Look.sq ? 0 : j.wallR * 20; turn: j.down ? 1 : 2; x: j.width - r; y: j.down ? j.height : -r }
    Outline {
        id: hostBg
        visible: j.includeHost
        x: j.hl; y: j.down ? -height - j.neck : j.height + j.neck
        width: j.hr - j.hl; height: j.hostHeight
        topLeftRadius: j.down ? j.hround : j.outL; topRightRadius: j.down ? j.hround : j.outR
        bottomLeftRadius: j.down ? j.outL : j.hround; bottomRightRadius: j.down ? j.outR : j.hround
    }

    function contour(piece) {
        const x = piece.x, y = piece.y, r = x + piece.width, b = y + piece.height
        if (piece.ball !== undefined) {
            const corners = [[x, y], [r, y], [r, b], [x, b]]
            const i = piece.turn
            return "M" + corners[i] + " L" + corners[(i + 1) % 4] + " A"
                + piece.r + "," + piece.r + " 0 0 0 " + corners[(i + 3) % 4] + " Z "
        }
        const tl = piece.topLeftRadius, tr = piece.topRightRadius
        const bl = piece.bottomLeftRadius, br = piece.bottomRightRadius
        return `M${x + tl},${y} H${r - tr} Q${r},${y} ${r},${y + tr}
            V${b - br} Q${r},${b} ${r - br},${b} H${x + bl}
            Q${x},${b} ${x},${b - bl} V${y + tl} Q${x},${y} ${x + tl},${y} Z `
    }

    // One winding fill keeps translucent shoulders from blending over the host or card a second time.
    Shape {
        parent: j.paintParent || j
        x: j.paintParent ? j.at : 0
        y: j.paintParent ? (j.down ? j.hostHeight : -j.height) : 0
        z: j.paintParent ? -1 : 0
        visible: j.visible && j.height > 0.01
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: j.fill
            fillRule: ShapePath.WindingFill
            strokeWidth: -1
            PathSvg {
                path: j.skin.filter(p => (p === hostBg ? j.includeHost : p.visible) && p.width > 0.01 && p.height > 0.01)
                    .map(p => j.contour(p)).join("")
            }
        }
    }
}
