import QtQuick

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
    property bool grows: false                 // the host opens as wide as the card (a notch)
    // how round the host's corners at this card still are (0 while it pours out of its own part of the bar: the bar
    // keeps its own corners then, no neck yet), and how far a notch opens for the card; -1: as the shape gives
    property real outL: -1
    property real outR: -1
    property real reach: -1
    // the edge the card pours out of (its own `at` in the bar), and how wide the opening at that edge is (0..1): the
    // first moment is only a small opening under the host, between the host's own straight corners, that widens into
    // the neck as the card comes out. -1: the whole width of the card from the first frame
    property real from: NaN
    property real throat: -1
    // a pill host that pours as one piece with the card: while the card height H is below the host height, the host's
    // corners into this shape are round (the pill is the top of the card), the neck is not drawn and the card lies
    // over the host. -1: the host keeps its corners (outL/outR)
    property real pillH: -1
    readonly property bool inPill: pillH > 0 && (height < pillH || (height < pillH + 2 * hround && width < host.hw + 2 * r - 2)) && !Look.sq
    readonly property alias shirt: jbg

    // it takes hold while the first bit comes out
    readonly property real k: Look.sq ? 0 : Math.max(0, Math.min(1, height / 26))
    readonly property real neck: neckH * Math.min(1, height / 40)
    readonly property real hl: host ? host.hx - at : 0
    readonly property real hr: host ? host.hx + host.hw - at : width
    readonly property real hround: host && !Look.sq ? host.hr : 0
    // how far the card stands out at each side (below 0: the host does)
    readonly property real sl: grows ? Math.min(0, hl) : hl
    readonly property real sr: grows ? Math.min(0, width - hr) : width - hr
    function ear(s) { return s < 0 ? Math.min(22, height * 0.5, -s * 0.55) : Math.min(neck, s * 0.4) }
    readonly property real el: Look.sq ? 0 : ear(sl) * (1 - wallL)
    readonly property real er: Look.sq ? 0 : ear(sr) * (1 - wallR)
    readonly property real bend: Look.sq ? 0 : Math.min(height / 2, width / 2, r)
    // the card's corners toward the bar, and the ones left to the host
    function mine(s, e) { return s <= 0 ? 0 : Math.max(0, Math.min(bend, s - e)) }
    function rest(s, e) { return hround + ((s >= 0 ? 0 : Math.max(0, Math.min(hround, -s - e))) - hround) * k }
    // what the host reads: how round its corners at this card may still be, and, a notch, how far it opens for the card
    readonly property real ownOutL: rest(sl, el)
    readonly property real ownOutR: rest(sr, er)
    readonly property real ownReach: grows ? k : 0
    readonly property real tl: mine(sl, el)
    readonly property real tr: mine(sr, er)
    readonly property real nl: Math.max(0, hl)
    readonly property real nr: Math.min(width, hr)
    readonly property real bl: bend * (1 - wallL)
    readonly property real br: bend * (1 - wallR)

    // what it is made of (NiriBlur.qml: the blur has the same shape)
    readonly property var skin: [jbg, jneck, jstrip, ear1, ear2, ear3, ear4]
    Rectangle {
        id: jbg
        anchors.fill: parent; color: j.fill
        topLeftRadius: j.down ? j.tl : j.bl; topRightRadius: j.down ? j.tr : j.br
        bottomLeftRadius: j.down ? j.bl : j.tl; bottomRightRadius: j.down ? j.br : j.tr
        Frame { visible: Look.sq && Look.frameIn > 0 }
    }
    // the neck: from the middle of the host (or the card's own middle beside a side bar) out to both sides
    readonly property real neckMid: isNaN(from) ? width / 2 : Math.max(j.nl, Math.min(j.nr, from - at))
    readonly property real wide0: Math.max(0, Math.min(width / 2, (hr - hl) / 2))
    // (in a pill the opening never passes the host's own width: the card widens beside it, not the neck)
    readonly property real mouth: throat < 0 ? 1 : throat
    readonly property real neckHW: Math.min((j.nr - j.nl) / 2, j.mouth * (j.inPill ? j.wide0 : Math.max(j.wide0, (j.nr - j.nl) / 2)))
    Rectangle { id: jneck; visible: !j.inPill && j.neck > 0.01 && j.neckHW > 0.5; color: j.fill; x: j.neckMid - j.neckHW; width: 2 * j.neckHW; height: j.neck; y: j.down ? -height : j.height }
    // the pill's own corners at the host: round at the outside while the card is still the host, straight as it grows wider
    readonly property real stripX: j.inPill ? Math.max(0, j.hl) : 0
    readonly property real stripW: j.inPill ? Math.max(0, Math.min(width - j.stripX, j.hr - Math.max(0, j.hl))) : 0
    Rectangle { id: jstrip; visible: j.inPill && j.stripW > 1; color: j.fill; x: j.stripX; width: j.stripW; height: j.neck; y: j.down ? -height : j.height
        topLeftRadius: !j.down && j.hround > 0 && j.stripX <= 0.5 ? j.hround : 0
        topRightRadius: !j.down && j.stripX + j.stripW >= j.width - 0.5 ? j.hround : 0
        bottomLeftRadius: j.down && j.stripX <= 0.5 ? j.hround : 0
        bottomRightRadius: j.down && j.stripX + j.stripW >= j.width - 0.5 ? j.hround : 0 }
    // where the card is wider: beside the neck, on the card. Where the host is wider: under the host, beside the card
    Ear { id: ear1; visible: j.el > 0.5; r: j.el; fill: j.fill; turn: j.sl > 0 ? (j.down ? 2 : 1) : (j.down ? 1 : 2); x: (j.sl > 0 ? j.nl : 0) - r
        y: j.down ? -j.neck + (j.sl > 0 ? j.neck - r : 0) : j.height + (j.sl > 0 ? 0 : j.neck - r) }
    Ear { id: ear2; visible: j.er > 0.5; r: j.er; fill: j.fill; turn: j.sr > 0 ? (j.down ? 3 : 0) : (j.down ? 0 : 3); x: j.sr > 0 ? j.nr : j.width
        y: j.down ? -j.neck + (j.sr > 0 ? j.neck - r : 0) : j.height + (j.sr > 0 ? 0 : j.neck - r) }
    // on the edge of the screen: the rounding goes on under the card
    Ear { id: ear3; r: j.wallL * 20; fill: j.fill; turn: j.down ? 0 : 3; x: 0; y: j.down ? j.height : -r }
    Ear { id: ear4; r: j.wallR * 20; fill: j.fill; turn: j.down ? 1 : 2; x: j.width - r; y: j.down ? j.height : -r }
}
