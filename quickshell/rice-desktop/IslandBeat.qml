pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: beat
    property int users: 0
    property var levels: []
    property bool ready: false
    readonly property string service: users > 0 && Player.playing && Player.p ? Player.p.dbusName : ""
    onServiceChanged: {
        levels = []
        ready = false
        reader.running = false
        if (service !== "") retry.restart()
        else retry.stop()
    }
    Timer { id: retry; interval: 180; onTriggered: if (beat.service !== "" && !reader.running) reader.running = true }
    Timer {
        interval: 2500; repeat: true
        running: beat.service !== "" && !reader.running
        onTriggered: reader.running = true
    }
    Process {
        id: reader
        command: [Quickshell.env("HOME") + "/.local/bin/rice-island-beat", beat.service]
        onRunningChanged: if (!running) { beat.levels = []; beat.ready = false }
        stdout: SplitParser {
            onRead: function(line) {
                if (beat.service === "" || !reader.running || retry.running) return
                const levels = line.split(" ").map(Number)
                if (levels.length === 4 && levels.every(v => Number.isInteger(v) && v >= 0 && v <= 10)) {
                    beat.levels = levels
                    beat.ready = true
                }
            }
        }
    }
}
