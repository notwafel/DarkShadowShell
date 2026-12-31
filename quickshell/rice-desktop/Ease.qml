pragma Singleton
import Quickshell
import QtQuick

// V10: Settings > System > Ease of use (rice-ease, ease.json), read by the parts it changes.
Singleton {
    id: es
    property bool contrast: false              // solid panels, stronger letters and lines
    property bool calm: false                  // less motion
    property bool present: false               // pop-ups say who, not what
    property string keysound: "off"
    property int keyvolume: 50
    property var muted: []
    function isMuted(app) { const a = String(app || "").toLowerCase(); return a !== "" && muted.indexOf(a) >= 0 }
    Trigger {
        path: Quickshell.env("HOME") + "/.config/rice/ease.json"; every: 6000
        onContent: function(t) {
            let j = {}
            try { j = JSON.parse(t) } catch (e) { if (t !== "") return }
            es.contrast = j.contrast === true; es.calm = j.calm === true; es.present = j.present === true
            es.keysound = j.keysound || "off"; es.keyvolume = j.keyvolume === undefined ? 50 : j.keyvolume
            es.muted = (j.muted || []).map(function(x) { return String(x).toLowerCase() })
        }
    }
}
