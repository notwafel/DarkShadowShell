pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// CPU, RAM, swap, disk and GPU for every widget from one rice-stats process. Each widget used to start its own,
// so a desktop with resources + gauge + trio + the bar's system monitor sampled the machine four times at once.
Singleton {
    id: stats
    property var st: ({ cpu: 0, ram: 0, gpu: 0, temp: 0, gtemp: 0, ramu: 0, ramt: 0 })
    property bool haveGpu: false
    property var hist: ({ cpu: [], ram: [], gpu: [], temp: [] })
    // how many widgets show the numbers right now (StatsHold.qml): 0 = no rice-stats process at all
    property int users: 0
    property int gpuUsers: 0
    function hold(gpu) {
        if (gpu) gpuUsers++
        users++
    }
    function release(gpu) {
        users = Math.max(0, users - 1)
        if (gpu) gpuUsers = Math.max(0, gpuUsers - 1)
    }
    StatsReader { running: stats.users > 0 && stats.gpuUsers === 0 }
    StatsReader { running: stats.gpuUsers > 0; gpu: true }
    component StatsReader: Process {
        id: reader
        property bool gpu: false
        command: [Quickshell.env("HOME") + "/.local/bin/rice-stats", "2"].concat(gpu ? [] : ["--no-gpu"])
        stdout: SplitParser {
            onRead: function(l) {
                if (!reader.running || reader.gpu !== (stats.gpuUsers > 0)) return
                try {
                    const j = JSON.parse(l)
                    stats.st = j
                    if (!stats.haveGpu && (j.gpu > 0 || j.gtemp > 0)) stats.haveGpu = true
                    // V6.55: the last two minutes (a reading every 2 s), for the graphs of the bar's system card
                    const h = {}
                    for (const k of ["cpu", "ram", "temp", "rx", "tx"])
                        h[k] = (stats.hist[k] || []).concat([Number(j[k]) || 0]).slice(-60)
                    h.gpu = reader.gpu ? (stats.hist.gpu || []).concat([j.gpu]).slice(-60) : []
                    stats.hist = h
                } catch (e) { }
            }
        }
    }
}
