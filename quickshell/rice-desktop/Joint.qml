import QtQuick
import QtQuick.Shapes

// V9.1.7: the skin of a card that is one piece with the part of the bar it comes out of, in every style of the bar: the card
// itself, a short neck up to its host (a pill, a notch, the whole bar) and soft inward corners wherever one is wider than the
// other. It lies in the card's shape (same size). The host reads `outL`, `outR` (how round its corners on this side may still
// be). A fixed host paints the bar independently, so the join only paints the card side of the seam.
Item {
    id: j
    property Item paintRoot: null
    property real hostHeight: 0
    property bool fixedHost: false
    readonly property bool shapedJoin: visible && !!paintRoot && !!host && roundedJoin && !Look.sq
        && hostHeight > 0 && height > 0.5 && hr > 0 && hl < width
    readonly property bool merged: shapedJoin && !fixedHost
    property color fill: "#141414"
    property bool down: true
    property var host: null                    // { hx, hw, hr }: where it is in the bar, how wide, how round
    property real at: 0                        // where this card's left side is in the bar
    property real neckH: 0                     // the room between the host and the card
    property real wallL: 0                     // 1: this side lies on the edge of the screen
    property real wallR: 0
    property real r: 28
    property bool roundedJoin: false
    property real revealRounding: 0
    property bool stitchShoulders: false
    property real shoulderProgress: -1

    // it takes hold while the first bit comes out
    property real progress: Math.max(0, Math.min(1, height / 26))
    readonly property real k: progress * progress * (3 - 2 * progress)
    readonly property real neck: neckH * Math.min(1, height / 40)
    readonly property real hl: host ? host.hx - at : 0
    readonly property real hr: host ? host.hx + host.hw - at : width
    readonly property real hround: host && !Look.sq ? host.hr : 0
    // how far the card stands out at each side (below 0: the host does)
    readonly property real sl: hl
    readonly property real sr: width - hr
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
    function mine(s, e) {
        const joinedRadius = s <= 0 ? 0 : Math.max(0, Math.min(bend, s - e))
        return Math.max(joinedRadius, bend * revealRounding - e)
    }
    function rest(s, e) {
        const free = Math.min(hround, Math.max(0, -s - e - (roundedJoin ? 1 : 0)))
        const covered = Math.max(0, Math.min(1, s / Math.max(1, hround)))
        return roundedJoin ? Math.max(corner * (1 - covered), free) : corner + free * k
    }
    readonly property real outL: rest(sl, el)
    readonly property real outR: rest(sr, er)
    readonly property real tl: merged ? panelCorner(sl) : mine(sl, el)
    readonly property real tr: merged ? panelCorner(sr) : mine(sr, er)
    readonly property real nl: Math.max(0, hl)
    readonly property real nr: Math.min(width, hr)
    readonly property real bl: bend * (1 - wallL)
    readonly property real br: bend * (1 - wallR)

    readonly property string mergedPath: merged ? joinedPath() : ""
    readonly property string cardPath: shapedJoin ? joinedPath(true) : contour(bg)
    readonly property var skin: [bg, neckRect, leftEar, rightEar, leftWall, rightWall]
    readonly property string paintPath: merged ? mergedPath : shapedJoin ? cardPath : skinPath(skin)
    readonly property string lightsPath: merged ? joinedPath(false, true) : paintPath

    function skinPath(pieces) {
        return pieces.filter(p => p.visible && p.width > 0.01 && p.height > 0.01).map(contour).join("")
    }

    component Outline: Item {
        property real topLeftRadius: 0
        property real topRightRadius: 0
        property real bottomLeftRadius: 0
        property real bottomRightRadius: 0
    }
    component Shoulder: Item {
        property real r: 0
        property int turn: 0
        property int stitch: 0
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
    Shoulder { id: leftEar; stitch: j.stitchShoulders && j.roundedJoin && j.sl > 0 ? (j.down ? 1 : -1) : 0; r: j.el; turn: j.sl > 0 ? (j.down ? 2 : 1) : (j.down ? 1 : 2); x: (j.sl > 0 ? j.nl : 0) - r
        y: j.down ? (j.sl > 0 ? -r : -j.neck) : j.height + (j.sl > 0 ? 0 : j.neck - r) }
    Shoulder { id: rightEar; stitch: j.stitchShoulders && j.roundedJoin && j.sr > 0 ? (j.down ? 1 : -1) : 0; r: j.er; turn: j.sr > 0 ? (j.down ? 3 : 0) : (j.down ? 0 : 3); x: j.sr > 0 ? j.nr : j.width
        y: j.down ? (j.sr > 0 ? -r : -j.neck) : j.height + (j.sr > 0 ? 0 : j.neck - r) }
    Shoulder { id: leftWall; r: Look.sq ? 0 : j.wallL * 20; turn: j.down ? 0 : 3; x: 0; y: j.down ? j.height : -r }
    Shoulder { id: rightWall; r: Look.sq ? 0 : j.wallR * 20; turn: j.down ? 1 : 2; x: j.width - r; y: j.down ? j.height : -r }

    function contour(piece) {
        const x = piece.x, y = piece.y, r = x + piece.width, b = y + piece.height
        if (piece.ball !== undefined) {
            const corners = [[x, y], [r, y], [r, b], [x, b]]
            const i = piece.turn
            const start = corners[i], edge = corners[(i + 1) % 4], end = corners[(i + 3) % 4]
            // Overlap the straight edge so the winding fill has no antialiased seam.
            const stitch = piece.stitch || 0
            const inside = point => [point[0], point[1] + stitch]
            const first = stitch && edge[1] === start[1] ? " L" + inside(edge) : ""
            const last = stitch && end[1] === start[1] ? " L" + inside(end) : ""
            return "M" + inside(start) + first + " L" + edge + " A"
                + piece.r + "," + piece.r + " 0 0 0 " + end + last + " Z "
        }
        const tl = piece.topLeftRadius, tr = piece.topRightRadius
        const bl = piece.bottomLeftRadius, br = piece.bottomRightRadius
        return `M${x + tl},${y} H${r - tr} Q${r},${y} ${r},${y + tr}
            V${b - br} Q${r},${b} ${r - br},${b} H${x + bl}
            Q${x},${b} ${x},${b - bl} V${y + tl} Q${x},${y} ${x + tl},${y} Z `
    }

    function sweep(d) { return Math.min(22, Math.abs(d) * 0.55, height / 2, hostHeight / 2) }
    function panelCorner(d) { return d > 0 ? Math.min(bend, d - sweep(d)) : 0 }

    readonly property real seamRise: 16
    property real panelShoulder: seamRise

    function edge(hostX, panelX, out, farRadius, cardOnly) {
        const d = (panelX - hostX) * out
        const base = Math.min(hround, hostHeight / 2, (hr - hl) / 2)
        // A wide card must turn below the corners of a stationary notch.
        const kappa = 4 * (Math.sqrt(2) - 1) / 3
        if (fixedHost && cardOnly) {
            const hostRadius = (out < 0 ? host.oL : host.oR) ?? base
            const contact = hostX - out * Math.min(base, hostRadius)
            const radius = Math.min(12, (panelX - contact) * out / 2, (height - farRadius) / 2)
            if (radius > 0) {
                const inner = contact + out * radius
                const outer = panelX - out * radius
                return [
                    [contact, 0],
                    [contact + out * radius * kappa, 0, inner - out * radius * kappa, radius, inner, radius],
                    [outer, radius],
                    [outer + out * radius * kappa, radius, panelX, radius * (2 - kappa), panelX, 2 * radius],
                    [panelX, height - farRadius],
                    [panelX, height, panelX - out * farRadius, height]
                ]
            }
        }
        const hostBlend = base > 0 ? Math.max(0, Math.min(1, 1 + d / base)) : 1
        const rise = Math.min(seamRise * hostBlend, Math.abs(d) / 2, hostHeight - base)
        const smoothShoulder = panelShoulder > seamRise && d > 0
        const shoulder = panelShoulder > seamRise ? Math.min(Math.abs(d) / 2, panelShoulder)
            : d < 0 ? Math.min(seamRise, -d / 2) : rise
        const panelRise = Math.min(shoulder, height - farRadius)
        const restCorner = base * (1 - hostBlend)
        const hostRise = smoothShoulder ? Math.min(9, rise) : rise
        const hostRun = Math.min(d / 2, hostRise)
        const panelRun = Math.min(d - hostRun, panelRise)
        const mid = d < 0 ? hostX - out * Math.min(base, -d / 2)
            : smoothShoulder ? hostX + out * hostRun : (hostX + panelX) / 2
        const cornerStart = panelX - out * panelRun
        const upper = smoothShoulder
            ? [hostX, -hostRise * (1 - kappa), mid - out * hostRun * kappa, 0, mid, 0]
            : [hostX, 0, mid, 0]
        const lower = smoothShoulder
            ? [cornerStart + out * panelRun * kappa, 0, panelX, panelRise * (1 - kappa), panelX, panelRise]
            : [panelX, 0, panelX, panelRise]
        let points
        if (cardOnly) {
            points = d > 0 ? [[mid, 0]] : [[panelX, 0]]
        } else {
            points = [
                [hostX - out * base, -hostHeight],
                [hostX, -hostHeight, hostX, -hostHeight + base],
                [hostX, -Math.max(hostRise, restCorner)],
                upper
            ]
            if (d < 0 && out * (mid - panelX) > panelRise)
                points.push([panelX + out * panelRise, 0])
        }
        if (smoothShoulder && d > hostRun + panelRun) points.push([cornerStart, 0])
        if (!cardOnly || d > 0) points.push(lower)
        points.push([panelX, height - farRadius],
                    [panelX, height, panelX - out * farRadius, height])
        return points
    }

    // One closed contour for both pieces of glass. Trace the left edge in reverse.
    function joinedPath(cardOnly = false, omitHost = false) {
        function side(hostX, panelX, out, farRadius) {
            const points = edge(hostX, panelX, out, farRadius, cardOnly)
            if (!omitHost) return points
            // Keep the curved shoulder outside the host and close the mask at the seam.
            return (panelX - hostX) * out > 0 ? [[hostX, 0]].concat(points.slice(2)) : points.slice(3)
        }
        const right = side(hr, width, 1, br)
        const left = side(hl, 0, -1, bl)
        function point(x, y) { return x + "," + (down ? y : height - y) }
        function end(p) { return point(p[p.length - 2], p[p.length - 1]) }
        function control(p, reverse = false) {
            if (p.length === 6)
                return "C" + (reverse ? point(p[2], p[3]) + " " + point(p[0], p[1])
                    : point(p[0], p[1]) + " " + point(p[2], p[3])) + " "
            return p.length === 4 ? "Q" + point(p[0], p[1]) + " " : "L"
        }
        let path = "M" + end(left[0]) + " L" + end(right[0])
        for (let i = 1; i < right.length; i++) path += " " + control(right[i]) + end(right[i])
        path += " L" + end(left[left.length - 1])
        for (let i = left.length - 1; i > 0; i--) path += " " + control(left[i], true) + end(left[i - 1])
        return path + " Z"
    }

    // Paint the card and its shoulders together, using the same fill as the bar.
    Shape {
        parent: j.merged ? j.paintRoot : j
        x: j.merged ? j.at : 0
        y: j.merged ? (j.down ? j.hostHeight : -j.height) : 0
        visible: j.visible && j.height > 0.01
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: j.fill
            fillRule: ShapePath.WindingFill
            strokeWidth: -1
            PathSvg { path: j.paintPath }
        }
    }
}
