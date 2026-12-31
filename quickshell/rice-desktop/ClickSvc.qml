pragma Singleton
import Quickshell
import QtQuick

// V10: what the auto clicker (rice-clicker) does right now.
Singleton {
    id: cs
    property bool on: false
    property int n: 0
    property int of: 0
    property real spot: 0                      // it waits for the place you point at, until then (ms)
    property int spotLeft: 0
    Trigger { name: "clicker-now"; every: 2000; onContent: function(t) { let j = {}; try { j = JSON.parse(t) } catch (e) { } cs.on = j.on === true; cs.n = j.n || 0; cs.of = j.of || 0; cs.spot = j.spot && j.spot > Date.now() - 500 ? j.spot : 0; cs.spotLeft = cs.spot ? 3 : 0 } }
    Timer { interval: 250; repeat: true; running: cs.spot > 0; onTriggered: { cs.spotLeft = Math.max(0, Math.ceil((cs.spot - Date.now()) / 1000)); if (Date.now() > cs.spot + 1500) cs.spot = 0 } }
}
