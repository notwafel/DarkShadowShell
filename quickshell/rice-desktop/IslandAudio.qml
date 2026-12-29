import QtQuick

// Collect peaks from the output monitor and publish one small snapshot per visual step.
// A browser, game or system sound can move the island without an MPRIS player.
Item {
    id: audio
    visible: false
    property bool listening: false
    property var levels: [0, 0, 0, 0, 0]
    property var peaks: [0, 0, 0, 0, 0]
    property var envelope: [0, 0, 0, 0, 0]
    property real energy: 0
    property real phase: 0

    CavaUser { active: audio.listening }
    Connections {
        target: CavaFeed
        enabled: audio.listening
        function onFrame() {
            const bands = CavaFeed.bands
            const edges = [0, 8, 18, 30, 45, 64]
            let audible = false
            for (let i = 0; i < 5; i++) {
                let peak = audio.peaks[i]
                for (let j = edges[i]; j < Math.min(edges[i + 1], bands.length); j++)
                    peak = Math.max(peak, (bands[j] || 0) / 100)
                audio.peaks[i] = Math.min(1, peak)
                audible = audible || peak > 0
            }
            if (audible && !paintTick.running) {
                audio.sample()
                paintTick.start()
            }
        }
    }

    function sample() {
        const next = []
        let loud = 0
        for (let i = 0; i < 5; i++) {
            const peak = peaks[i]
            const value = Math.max(peak, envelope[i] * 0.68)
            envelope[i] = value
            next.push(Math.round(value * 100) / 100)
            loud = Math.max(loud, next[i])
            peaks[i] = 0
        }
        if (next.some((value, i) => value !== levels[i])) levels = next
        energy = loud
        if (loud > 0) phase = (phase + 0.18 + loud * 0.28) % (2 * Math.PI)
        else {
            envelope.fill(0)
            paintTick.stop()
        }
    }

    Timer { id: paintTick; interval: 33; repeat: true; onTriggered: audio.sample() }
    onListeningChanged: if (!listening) {
        paintTick.stop()
        levels = [0, 0, 0, 0, 0]
        peaks = [0, 0, 0, 0, 0]
        envelope = [0, 0, 0, 0, 0]
        energy = 0
    }
}
