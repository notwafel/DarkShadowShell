import QtQuick
import QtMultimedia

// V10: the recording plays right in its card (RecCard.qml). A file of its own: without Qt's multimedia only this is missing,
// and the card opens the Videos app instead.
Item {
    id: rp
    property url source: ""
    property color tone: "white"
    readonly property bool playing: mp.playbackState === MediaPlayer.PlayingState
    readonly property real k: mp.duration > 0 ? Math.min(1, mp.position / mp.duration) : 0
    signal ended()
    signal failed()
    function toggle() { if (playing) mp.pause(); else mp.play() }
    function stop() { mp.stop() }
    onSourceChanged: if (String(source) !== "") Qt.callLater(mp.play)
    Component.onDestruction: mp.stop()
    MediaPlayer {
        id: mp
        source: rp.source
        videoOutput: vo
        audioOutput: AudioOutput { volume: 0.8 }
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.EndOfMedia) rp.ended()
        onErrorOccurred: rp.failed()
    }
    Rectangle { anchors.fill: parent; color: "black" }
    VideoOutput { id: vo; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectFit }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: rp.toggle() }
    // where it is: a click goes there
    Item { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 18
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: sm.containsMouse ? 7 : 4; color: Qt.rgba(1, 1, 1, 0.25); Behavior on height { NumberAnimation { duration: 140 } }
            Rectangle { width: parent.width * rp.k; height: parent.height; color: rp.tone } }
        MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            function to(x) { if (mp.duration > 0) mp.position = Math.max(0, Math.min(0.995, x / width)) * mp.duration }
            onPressed: function(m) { to(m.x) }
            onPositionChanged: function(m) { if (pressed) to(m.x) } } }
}
