import Quickshell
import Quickshell.Io
import QtQuick

// DarkShadow's own apps: Files, Photos, Music and Videos (rice-app files|photos|music|videos).
// One window per run; it quits when the window closes, so nothing stays in memory.
// V7.24: one window for every app, the Calculator too (it used to be a layer surface of its own: on some setups the
// screen showed nothing and the keyboard stayed with it, so no other app took a key).
ShellRoot {
    id: root
    readonly property string app: ["files", "photos", "player", "calc"].indexOf(Quickshell.env("RICE_APP")) >= 0 ? Quickshell.env("RICE_APP") : "files"
    readonly property var args: String(Quickshell.env("RICE_ARGS") || "").split("\n").filter(function(x) { return x !== "" })

    FloatingWindow {
        id: win
        // Hyprland and niri find the windows by these titles ("^(Files|Photos|Music|Videos)( — |$)")
        title: loader.item && loader.item.shownTitle ? loader.item.shownTitle : ({ files: "Files", photos: "Photos", player: "Music", calc: "Calculator" })[root.app] || "Calculator"
        readonly property var scr0: Quickshell.screens && Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
        // the Calculator opens small (rice-calc-size gives it 360x560 from the compositor); the size below only says
        // what a window without one gets. minimumSize keeps a resize from squashing the pad out of the window
        implicitWidth: Math.min(scr0 ? scr0.width - 80 : 1280, root.app === "player" ? 1120 : (root.app === "calc" ? 360 : 1200))
        implicitHeight: Math.min(scr0 ? scr0.height - 100 : 800, root.app === "calc" ? 560 : 760)
        minimumSize: Qt.size(root.app === "player" ? 400 : (root.app === "calc" ? 280 : 560), root.app === "calc" ? 400 : 420)
        // V7.32: Files draws its own glass card; the window itself is clear so the card is the only dark layer (it
        // used to stack its colour under the card: darker than it should be, and the blur behind barely showed).
        // Photos and the Player stay solid
        color: root.app === "files" || root.app === "calc" ? "transparent" : Theme.surface
        visible: true
        onVisibleChanged: if (!visible) Qt.quit()
        // the Player's "fill the window" also makes the window fullscreen (newer Quickshell has this)
        Connections {
            target: loader.item
            ignoreUnknownSignals: true
            function onTheaterChanged() { if (win.fullscreen !== undefined) win.fullscreen = loader.item.theater }
        }

        Item {
            id: content
            anchors.fill: parent
            Loader {
                id: loader
                anchors.fill: parent
                focus: true
                source: root.app === "photos" ? "PhotosApp.qml" : (root.app === "player" ? "PlayerApp.qml" : (root.app === "calc" ? "CalcApp.qml" : "FilesApp.qml"))
                onLoaded: { item.start(root.args); item.forceActiveFocus() }
            }
            // it could not be loaded (the Player needs QtMultimedia: qt6-multimedia)
            Column {
                anchors.centerIn: parent
                spacing: 10
                visible: loader.status === Loader.Error
                Ic { anchors.horizontalCenter: parent.horizontalCenter; name: "error"; size: 48; color: Theme.error }
                T { anchors.horizontalCenter: parent.horizontalCenter; role: "title"; text: "This app could not start" }
                T { anchors.horizontalCenter: parent.horizontalCenter; color: Theme.inkVar
                    text: root.app === "player" ? "The Player needs Qt Multimedia: sudo pacman -S qt6-multimedia" : "Run rice-update, then open it again" }
            }
            // the Calculator's menus frost like Files' (its history, the mode switch): the same overlay, its own glass
            Overlay { id: overlay
                glass: loader.item && loader.item.alpha !== undefined ? loader.item.alpha : 1
                blurMenu: loader.item && loader.item.menuBlur !== undefined ? loader.item.menuBlur !== false : false
                blurAmount: loader.item && loader.item.menuBlurAmount !== undefined ? loader.item.menuBlurAmount : 0.85
                shot: loader.item
                winTitle: win.title
                layerMenu: layerMenu }
            // the Calculator's history frosts from the window itself (its own Frosted, not a menu): it needs the still
            Binding { target: loader.item; property: "shot"; value: overlay; restoreMode: Binding.RestoreNone
                when: root.app === "calc" && loader.item !== null }
        }
    }

    // V7.48: the Files menu as a popup of this window, so Hyprland's popup blur puts the real backdrop behind it
    MenuSurface { id: layerMenu; holder: win }
}
