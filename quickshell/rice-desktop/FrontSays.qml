import Quickshell
import QtQuick

// What the front of the shell in Rust (rust-panels.qml) tells the shell about its bar and its dock (FrontFar.qml takes it apart)
QtObject {
    id: fs
    property var front: null
    readonly property var b: front ? front.bar : null
    readonly property var d: front ? front.dock : null
    readonly property string bar: !b ? "" : JSON.stringify({ bc: b.bc, on: b.on, ghostOnly: b.ghostOnly, vertical: b.vertical, hideOn: b.hideOn, atBottom: b.atBottom, flow: b.flow, flowR: b.flowR, barH: b.barH, gap: b.gap, zone: b.exclusiveZone })
    readonly property string dock: !d ? "" : JSON.stringify({ dc: d.dc, on: d.on, smartHide: d.smartHide, reserve: d.reserve, vert: d.vert, edge: d.edge, style: d.style, look: d.look, shape: d.shape, filledColor: String(d.filledColor),
        symbolScale: d.symbolScale, thick: d.thick, off: d.off, icon: d.icon, gap: d.gap, bottomClearance: d.bottomClearance, order: d.order,
        items: front.editing ? d.items.map(function(i) { return { key: i.key, eid: i.eid, icon: i.icon } }) : [] })
    readonly property bool busy: !!front && front.busy
    onBarChanged: if (bar !== "") Rust.say("bar " + bar)
    onDockChanged: if (dock !== "") Rust.say("dock " + dock)
    onBusyChanged: Rust.say("busy " + (busy ? 1 : 0))
}
