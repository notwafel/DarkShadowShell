pragma Singleton
import Quickshell
import QtQuick

// V7.50: one clock for the desktop. Every widget that shows the date or the time of day used to keep its own Timer
// (some every second for an HH:mm that changes once a minute). They read Clock.now instead, and this keeps a single
// timer that wakes exactly when the minute turns. A consumer that really needs seconds (an analog clock, a bar with
// seconds) sets wantSeconds.
Singleton {
    id: c
    property date now: new Date()
    property bool wantSeconds: false

    function arm() {
        if (c.wantSeconds) return
        minuteT.interval = Math.max(250, 60050 - c.now.getSeconds() * 1000 - c.now.getMilliseconds())
    }
    onNowChanged: arm()
    onWantSecondsChanged: arm()
    Component.onCompleted: arm()

    // minute-aligned: it wakes once, right when the shown HH:mm changes
    Timer { id: minuteT; running: !c.wantSeconds; repeat: true; onTriggered: c.now = new Date() }
    // only while someone needs seconds
    Timer { interval: 1000; running: c.wantSeconds; repeat: true; onTriggered: c.now = new Date() }
}
