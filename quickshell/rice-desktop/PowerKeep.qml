import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick

// V10.02: the power mode you picked stays. On some laptops the firmware (and on any computer another program) puts it back to Balanced
// a few seconds after you turned on full power; power-profiles-daemon then says so too. The shell remembers what you picked
// (rice-services writes power.json) and puts it back. Not while an app holds a mode of its own, not when the charger went in or
// out (something for that may be at work), and not for ever: when it is fought, it stops and tells you who it may be.
Scope {
    id: pk
    readonly property var names: ["power-saver", "balanced", "performance"]
    readonly property string now: names[PowerProfiles.profile] || ""
    property var c: ({ keep: true, want: "", at: 0 })
    property bool armed: false
    property double lastBack: 0
    property double plugAt: 0
    property var backs: []
    property int quick: 0
    Trigger { path: Quickshell.env("HOME") + "/.config/rice/power.json"; every: 5000
        onContent: function(t) {
            let j = {}
            try { j = JSON.parse(t) } catch (e) { return }
            const first = pk.c.at === 0, n = { keep: j.keep !== false, want: String(j.want || ""), at: Number(j.at) || 1 }
            if (first || n.at !== pk.c.at) { pk.armed = !first || Date.now() - n.at < 15000 || n.want === pk.now; pk.quick = 0; pk.backs = []; pk.lastBack = 0 }
            pk.c = n
            look.restart()
        } }
    Connections { target: UPower; function onOnBatteryChanged() { pk.plugAt = Date.now() } }
    readonly property double born: Date.now()
    onNowChanged: { if (!armed && c.at > 0 && now === c.want && Date.now() - born < 20000) armed = true; look.restart() }
    Timer { id: look; interval: 1500; onTriggered: pk.check() }
    // (Quickshell sees the daemon only under its new name: with an older one, or tuned, it is asked now and then instead)
    property bool blind: false
    Timer { interval: 15000; repeat: true; running: pk.blind && pk.armed && pk.c.keep && pk.c.want !== "" && pk.c.want !== "balanced"; onTriggered: pk.ask() }
    function check() {
        // (Balanced is where it falls back to: nothing to keep)
        if (!armed || !c.keep || c.want === "" || c.want === "balanced" || now === c.want) return
        if (Date.now() - plugAt < 12000) { armed = false; return }
        ask()
    }
    function ask() { if (!backP.running) { backP.command = [Quickshell.env("HOME") + "/.local/bin/rice-services", "profile-back", c.want]; backP.running = true } }
    Process { id: backP
        stdout: StdioCollector { onStreamFinished: {
            const r = text.trim()
            if (r === "same") { pk.blind = pk.now !== pk.c.want; return }
            if (r !== "set") return
            const t = Date.now()
            pk.quick = pk.lastBack > 0 && t - pk.lastBack < 6500 ? pk.quick + 1 : 0; pk.lastBack = t
            pk.backs = pk.backs.filter(function(x) { return t - x < 180000 }).concat([t])
            if (pk.quick >= 2 || pk.backs.length >= 8) { pk.armed = false; Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-services", "profile-lost", pk.c.want]) }
            else again.restart()
        } } }
    // (it did not take: nothing changed, so nobody calls)
    Timer { id: again; interval: 3000; onTriggered: pk.check() }
}
