import QtQuick

// Little dancing bars (the "it is playing" signs) without an endless animation: an animation of this kind redraws
// its part of the screen on every frame of the screen. This moves the bars 15 times a second instead, which looks
// the same at that size. lv(i): the level of bar i, 0..1.
Item {
    id: pu
    property bool running: false
    property int interval: 66
    property bool covered: Look.covered
    property real t: 0
    visible: false
    width: 0; height: 0
    Timer {
        interval: pu.interval; repeat: true
        running: pu.running && !pu.covered && !Look.calm
        onTriggered: pu.t += interval / 1000
    }
    function lv(i) { return 0.5 + 0.5 * Math.sin(pu.t * (4.2 - i * 0.35) + i * 1.7) }
}
