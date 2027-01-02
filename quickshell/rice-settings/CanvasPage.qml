import Quickshell
import Quickshell.Io
import QtQuick

// Settings > Desktop > Infinite Desktop. Hyprland owns the canvas and its shortcuts.
Item {
    id: page
    property var ctl: Prefs.win
    property var st: ({ ready: false, hypr: false, on: false, settings: {} })
    property bool known: false
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rice-canvas"

    Process {
        id: state
        command: [page.bin, "state"]
        running: page.visible
        stdout: StdioCollector {
            onStreamFinished: {
                try { page.st = JSON.parse(text); page.known = true } catch (e) { }
            }
        }
    }
    Process {
        id: change
        onExited: function(code) {
            state.running = true
            if (page.ctl) page.ctl.status = code === 0 ? I18n.t("Applied") : I18n.t("Could not change Infinite Desktop")
        }
    }
    Timer { interval: 2000; repeat: true; running: page.visible; onTriggered: state.running = true }
    onVisibleChanged: if (visible) state.running = true
    function apply(args) {
        if (change.running) return
        change.command = [page.bin].concat(args)
        change.running = true
    }
    readonly property var keys: [
        ["SUPER + F", I18n.t("Toggle Infinite Desktop")],
        ["SUPER + ALT + " + I18n.t("mouse"), I18n.t("move the canvas")],
        ["SUPER + ALT + " + I18n.t("arrows"), I18n.t("move the canvas")],
        ["CTRL + " + I18n.t("wheel"), I18n.t("zoom in and out")],
        ["SUPER + CTRL + " + I18n.t("arrows"), I18n.t("go to the next window that way")],
        ["SUPER + ALT + 0", I18n.t("back to 100 %")]
    ]

    PageScroll {
        anchors.fill: parent

        Rectangle {
            width: parent.width; height: Math.max(200, hc.implicitHeight + 48); radius: M3.sq ? 0 : M3.rk * (M3.rXL); clip: true
            gradient: Gradient { GradientStop { position: 0; color: M3.stageTop } GradientStop { position: 1; color: M3.stageBottom } }
            Item {
                id: cv
                anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                width: Math.min(340, parent.width * 0.42); clip: true
                // where the view is, and how far away: it stops by one window, then goes on to the next
                property real vx: 0
                property real vy: 0
                property real far: 0.62
                readonly property var stops: [[0, 0, 1], [150, 60, 0.62], [230, 90, 1], [40, 150, 0.5], [0, 0, 1]]
                property int at: 0
                Timer { interval: 2600; repeat: true; running: page.visible; triggeredOnStart: true; onTriggered: { cv.at = (cv.at + 1) % cv.stops.length; const s = cv.stops[cv.at]; cv.vx = s[0]; cv.vy = s[1]; cv.far = s[2] } }
                Behavior on vx { NumberAnimation { duration: M3.d(1500); easing.type: Easing.InOutCubic } }
                Behavior on vy { NumberAnimation { duration: M3.d(1500); easing.type: Easing.InOutCubic } }
                Behavior on far { NumberAnimation { duration: M3.d(1500); easing.type: Easing.InOutCubic } }
                Repeater {
                    model: [[-70, -44, 140, 88, "terminal"], [170, 50, 120, 84, "folder"], [90, -84, 96, 60, "music_note"], [-20, 104, 110, 90, "image"], [130, 170, 150, 80, "public"], [-190, 30, 100, 110, "chat"], [310, -40, 110, 70, "description"]]
                    Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool hot: index === 0
                        opacity: Math.max(0, Math.min(1, x / 46))          // they fade out before the text
                        x: cv.width / 2 + (modelData[0] - cv.vx) * cv.far; y: cv.height / 2 + (modelData[1] - cv.vy) * cv.far
                        width: modelData[2] * cv.far; height: modelData[3] * cv.far; radius: M3.sq ? 0 : M3.rk * 14 * cv.far
                        color: hot ? M3.primaryContainer : M3.surfaceHigh; border.width: 2; border.color: hot ? M3.primary : M3.outlineVariant
                        Icon { anchors.centerIn: parent; name: modelData[4]; glyph: ""; size: 26; scale: cv.far; color: parent.hot ? M3.inkPrimaryC : M3.inkDim }
                    }
                }
            }
            Column {
                id: hc
                x: 26; anchors.verticalCenter: parent.verticalCenter; width: parent.width - cv.width - 44; spacing: 10
                T { kind: "title"; text: I18n.t("Infinite Desktop"); font.pixelSize: 26; font.weight: Font.Medium }
                T { kind: "reading"; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim
                    text: !page.known ? "" : !page.st.hypr ? I18n.t("Infinite Desktop is available in Hyprland.")
                        : !page.st.ready ? I18n.t("Infinite Desktop needs Hyprland 0.56 or later and the shell’s Lua configuration.")
                        : I18n.t("Your windows on an endless canvas: move it, zoom out to see them all, and go back in where you want.")
                }
                Btn {
                    visible: page.st.ready
                    enabled: !change.running
                    primary: !page.st.on
                    sym: "power_settings_new"
                    text: page.st.on ? I18n.t("Turn off") : I18n.t("Turn on")
                    onClicked: page.apply([page.st.on ? "off" : "on"])
                }
            }
        }
        ToggleRow {
            visible: page.st.ready
            enabled: !change.running
            sym: "desktop_windows"
            label: I18n.t("One canvas across all screens")
            desc: I18n.t("Turn off to keep the canvas on the workspace where you activate it.")
            checked: page.st.settings.screens === 0
            onToggled: function(v) { page.apply(["set", "screens", v ? "0" : "1"]) }
        }
        ToggleRow {
            visible: page.st.ready
            enabled: !change.running
            sym: "open_with"
            label: I18n.t("Dragging a window to the edge pushes the others")
            checked: page.st.settings.push === 1
            onToggled: function(v) { page.apply(["set", "push", v ? "1" : "0"]) }
        }
        // ---------- keys ----------
        Column {
            visible: page.st.ready
            width: parent.width; spacing: 10
            SectionTitle { text: I18n.t("Keys") }
            Rectangle {
                width: parent.width; height: kl.implicitHeight + 28; radius: M3.sq ? 0 : M3.rk * (M3.rL); color: M3.card
                Grid {
                    id: kl
                    x: 18; y: 14; width: parent.width - 36; columns: width > 620 ? 2 : 1; columnSpacing: 20; rowSpacing: 6
                    Repeater {
                        model: page.keys
                        Item {
                            required property var modelData
                            width: (kl.width - (kl.columns - 1) * 20) / kl.columns; height: 36
                            Rectangle { id: kc; anchors.verticalCenter: parent.verticalCenter; width: kt.implicitWidth + 22; height: 28; radius: M3.sq ? 0 : M3.rk * 10; color: M3.surfaceHighest
                                T { id: kt; anchors.centerIn: parent; text: modelData[0]; font.pixelSize: 12; font.weight: Font.DemiBold } }
                            T { x: kc.width + 12; width: parent.width - x; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: modelData[1]; font.pixelSize: 13; color: M3.inkDim }
                        }
                    }
                }
            }
        }

    }
}
