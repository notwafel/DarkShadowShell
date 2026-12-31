import Quickshell
import Quickshell.Io
import QtMultimedia
import QtQuick

// what KeySound.qml loads while it is on (a file of its own: without QtMultimedia only this is missing, not the shell)
Item {
    id: kp
    property string pack: "soft"
    property int turn: 0
    readonly property var codes: { const l = []; for (let i = 1; i < 128; i++) l.push(String(i)); return l }
    Instantiator { id: voices; model: 5
        delegate: SoundEffect { source: "file://" + Quickshell.env("HOME") + "/.local/share/rice/sounds/sfx/" + kp.pack + "/type.wav"; volume: Ease.keyvolume / 100 } }
    Process {
        running: true
        command: [Quickshell.env("HOME") + "/.local/bin/rice-hud", "keys"].concat(kp.codes)
        stdout: SplitParser { onRead: function(l) { if (l.indexOf(" ") < 0 || l.charAt(l.length - 1) !== "1") return; const v = voices.objectAt(kp.turn); kp.turn = (kp.turn + 1) % 5; if (v) v.play() } }
    }
}
