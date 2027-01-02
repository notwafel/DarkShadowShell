import Quickshell
import Quickshell.Io
import QtQuick

Column {
    id: page
    property var ctl: Prefs.win
    property var custom: []
    property var active: []
    property var off: []
    readonly property bool niri: !!Quickshell.env("NIRI_SOCKET")
    property bool showActive: true
    spacing: 10

    Process {
        id: bindsProc
        command: ["bash", "-c", "\"$HOME/.local/bin/hypr-set\" binds"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    page.custom = j.custom
                    page.active = j.active
                    page.off = j.off || []
                } catch (e) { }
            }
        }
    }

    Timer { id: refresh; interval: 700; onTriggered: bindsProc.running = true }

    T { text: I18n.t("Your own keybinds"); font.pixelSize: 15; font.bold: true }
    T {
        width: parent.width
        text: Wmk.told ? I18n.t("Run any command with a key combination. %1 takes changes at once.", Wmk.name) : I18n.t("Run any command with a key combination. Removing one takes effect after Reload Hyprland.")
        color: M3.inkDim
        font.pixelSize: 12
        wrapMode: Text.WordWrap
    }

    Repeater {
        model: page.custom
        delegate: Rectangle {
            width: page.width
            height: 44
            radius: M3.sq ? 0 : M3.rk * (10)
            color: M3.card
            T { x: 16; anchors.verticalCenter: parent.verticalCenter; text: modelData.keys; font.bold: true; font.pixelSize: 13 }
            T {
                x: 190
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 190 - 56
                text: modelData.cmd
                elide: Text.ElideRight
                color: M3.inkDim
                font.pixelSize: 12
            }
            Rectangle {
                width: 28
                height: 28
                radius: M3.sq ? 0 : M3.rk * (14)
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                color: delMouse.containsMouse ? M3.errorContainer : "transparent"
                T { anchors.centerIn: parent; text: "\u00d7"; font.pixelSize: 18 }
                MouseArea {
                    id: delMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { page.ctl.hrun(["bind-del", index], I18n.t("Removed")); refresh.restart() }
                }
            }
        }
    }

    T {
        visible: page.custom.length === 0
        text: I18n.t("No custom keybinds yet.")
        color: M3.inkDim
        font.pixelSize: 13
    }

    Row {
        width: parent.width
        spacing: 8
        Field { id: keysField; width: 170; placeholder: I18n.t("SUPER + X") }
        Field {
            id: cmdField
            width: parent.width - 170 - addPill.width - 16
            placeholder: I18n.t("Command, e.g. kitty  (or pick one below)")
            onAccepted: addPill.clicked()
        }
        Pill {
            id: addPill
            label: I18n.t("Add")
            onClicked: {
                const k = keysField.text.trim()
                const c = cmdField.text.trim()
                if (k.length === 0 || c.length === 0) { page.ctl.status = I18n.t("Type keys and a command"); return }
                page.ctl.hrun(["bind-add", k, c], I18n.t("Added: ") + k)
                keysField.text = ""
                cmdField.text = ""
                refresh.restart()
            }
        }
    }

    // what a key can do, without knowing the command: one click fills it in
    Flow {
        width: parent.width; spacing: 6
        Repeater {
            model: page.niri ? [] : Wmk.sway ? [
                { n: "Minimize the window", c: "~/.local/bin/rice-win minimize" }, { n: "Bring back a minimized window", c: "~/.local/bin/rice-win restore" }, { n: "Fullscreen", c: "swaymsg fullscreen toggle" },
                { n: "Web browser", c: "~/.local/bin/rice-browser open" }, { n: "Close the window", c: "swaymsg kill" }, { n: "Float / tile", c: "swaymsg floating toggle" }, { n: "Pin on every workspace", c: "swaymsg sticky toggle" },
                { n: "Screenshot tool", c: "~/.local/bin/rice-hotcorner shot region" }, { n: "Files", c: "xdg-open ~" } ] : Wmk.drift ? [
                { n: "Fullscreen", c: "driftwm msg action toggle-fullscreen" }, { n: "Maximize (keep the bar)", c: "driftwm msg action maximize-window-snapped" }, { n: "Web browser", c: "~/.local/bin/rice-browser open" },
                { n: "Close the window", c: "driftwm msg action close-window" }, { n: "Every window at once", c: "driftwm msg action zoom-to-fit" },
                { n: "Screenshot tool", c: "~/.local/bin/rice-hotcorner shot region" }, { n: "Files", c: "xdg-open ~" } ] : Wmk.mango ? [
                { n: "Minimize the window", c: "~/.local/bin/rice-win minimize" }, { n: "Bring back a minimized window", c: "~/.local/bin/rice-win restore" },
                { n: "Fullscreen", c: "mmsg dispatch togglefullscreen" }, { n: "Maximize (keep the bar)", c: "mmsg dispatch togglemaximizescreen" },
                { n: "Web browser", c: "~/.local/bin/rice-browser open" }, { n: "Close the window", c: "mmsg dispatch killclient" },
                { n: "Float / tile", c: "mmsg dispatch togglefloating" }, { n: "Pin on every workspace", c: "mmsg dispatch toggleglobal" },
                { n: "Windows in a row that scrolls", c: "mmsg dispatch setlayout,scroller" }, { n: "Windows as a grid", c: "mmsg dispatch setlayout,grid" },
                { n: "Screenshot tool", c: "~/.local/bin/rice-hotcorner shot region" }, { n: "Files", c: "xdg-open ~" } ] : [
                { n: "Minimize the window", c: "~/.local/bin/rice-win minimize" }, { n: "Bring back a minimized window", c: "~/.local/bin/rice-win restore" },
                { n: "Stack windows (tabs)", c: "~/.local/bin/rice-win stack" }, { n: "Fullscreen", c: "hyprctl dispatch fullscreen 0" }, { n: "Maximize (keep the bar)", c: "hyprctl dispatch fullscreen 1" },
                { n: "Web browser", c: "~/.local/bin/rice-browser open" },
                { n: "Close the window", c: "hyprctl dispatch 'hl.dsp.window.close()'" }, { n: "Float / tile", c: "hyprctl dispatch 'hl.dsp.window.float({ action = \"toggle\" })'" },
                { n: "Pin on every workspace", c: "hyprctl dispatch 'hl.dsp.window.pin()'" }, { n: "Screenshot tool", c: "~/.local/bin/rice-hotcorner shot region" },
                { n: "Files", c: "xdg-open ~" } ]
            delegate: Pill { required property var modelData; label: I18n.t(modelData.n); onClicked: { cmdField.text = modelData.c; keysField.forceActiveFocus() } }
        }
    }

    // ---------- keys you turned off ----------
    T { visible: !page.niri; text: I18n.t("Turn a key off"); font.pixelSize: 15; font.bold: true; topPadding: 12 }
    T {
        visible: !page.niri
        width: parent.width; wrapMode: Text.WordWrap; color: M3.inkDim; font.pixelSize: 12
        text: I18n.t("Any key of the window manager (Super + J, Super + P, a workspace key ...) does nothing after this; then you can give it something of your own above. For the shell's own keys use the pencil in the list.")
    }
    Repeater {
        model: page.niri ? [] : page.off
        delegate: Rectangle {
            required property string modelData
            required property int index
            width: page.width; height: 40; radius: M3.sq ? 0 : M3.rk * (10); color: M3.card
            T { x: 16; anchors.verticalCenter: parent.verticalCenter; text: modelData + "   ·   " + I18n.t("off"); font.pixelSize: 13; font.bold: true }
            Pill { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; label: I18n.t("Turn back on")
                onClicked: { page.ctl.hrun(["bind-on", String(index)], I18n.t("On again")); refresh.restart() } }
        }
    }
    Row {
        visible: !page.niri
        spacing: 8
        Field { id: offField; width: 200; placeholder: I18n.t("SUPER + J"); onAccepted: offPill.clicked() }
        Pill {
            id: offPill
            label: I18n.t("Turn off")
            onClicked: {
                const k = offField.text.trim()
                if (k === "") { page.ctl.status = I18n.t("Type the keys first"); return }
                page.ctl.hrun(["bind-off", k], I18n.t("Turned off: ") + k)
                offField.text = ""; refresh.restart()
            }
        }
    }

    T { visible: page.showActive; text: I18n.t("Active keybinds"); font.pixelSize: 15; font.bold: true; topPadding: 12 }
    Column {
        visible: page.showActive
        width: parent.width
        spacing: 3
        Repeater {
            model: page.active
            delegate: T { width: parent.width; text: modelData; font.pixelSize: 11; color: M3.inkDim; elide: Text.ElideRight }
        }
    }
}
