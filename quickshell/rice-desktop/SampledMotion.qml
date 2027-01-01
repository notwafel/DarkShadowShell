import QtQuick

// Advance on Qt's animation clock, but only publish the values needed for about 90
// visual updates per second. A slower clock publishes every tick. Use deadlines
// so odd refresh rates don't round the animation down to a fixed divisor.
QtObject {
    id: motion

    required property QtObject target
    required property string property
    property real from: NaN
    property real to: 0
    property int duration: 250
    property alias easing: clock.easing
    property alias paused: clock.paused
    readonly property alias running: clock.running
    signal finished()

    property real sample: 0
    property double nextFrame: 0
    property real frameInterval: 1000 / 90 // zero follows every animation tick

    function start() {
        clock.stop()
        clock.from = Number.isNaN(from) ? target[property] : from
        clock.to = to
        clock.duration = Math.max(1, duration)
        const begin = Date.now()
        nextFrame = begin + frameInterval
        clock.start()
    }

    function stop() { clock.stop() }

    onSampleChanged: {
        if (!clock.running) return
        if (frameInterval <= 0) {
            target[property] = sample
            return
        }
        const now = Date.now()
        if (now < nextFrame) return
        nextFrame += (Math.floor((now - nextFrame) / frameInterval) + 1) * frameInterval
        target[property] = sample
    }

    property NumberAnimation driver: NumberAnimation {
        id: clock
        target: motion
        property: "sample"
        onFinished: {
            motion.target[motion.property] = to
            motion.finished()
        }
    }
}
