import Quickshell
import Quickshell.Io
import QtQuick

// V10, Settings > System > Ease of use (rice-ease): easier to see, to hear and to reach; muted apps, presenting, camera.
Item {
    id: page
    property var ctl: Prefs.win
    readonly property string b: Quickshell.env("HOME") + "/.local/bin/rice-ease"
    property var c: ({ contrast: false, calm: false, present: false, keysound: "off", keyvolume: 50, rgb: false, muted: [], mouse4: "", mouse5: "", hypr: true, openrgb: false, camera: false, viewer: false })
    Process { id: g; command: [page.b, "state"]; running: true; stdout: StdioCollector { onStreamFinished: { try { page.c = JSON.parse(text) } catch (e) { } } } }
    function run(a) { Quickshell.execDetached([b].concat(a)) }
    function put(k, v) { const n = Object.assign({}, c); n[k] = v; c = n; run(["set", k, v === true ? "on" : v === false ? "off" : String(v)]) }
    function mute(a, on) { const n = Object.assign({}, c); n.muted = n.muted.filter(function(x) { return x !== a }).concat(on ? [a] : []); c = n; run([on ? "mute" : "unmute", a]) }
    // keys: is this account allowed to read them
    property bool canKeys: true
    Process { command: [Quickshell.env("HOME") + "/.local/bin/rice-hud", "state"]; running: true; stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); page.canKeys = j.keys_ok !== false } catch (e) { } } } }
    readonly property var acts: [["", "Nothing"], ["launcher", "Launcher"], ["cc", "Control center"], ["taskview", "Task view"], ["tools", "Tools"], ["board", "Draw on the screen"], ["shot", "Screenshot"], ["clipboard", "Clipboard"], ["terminal", "Terminal"], ["close", "Close the window"], ["zoom", "Magnifier"], ["clicker", "Auto clicker"]]
    component Pick: Rectangle { id: pk; property string text: ""; property bool on: false; signal clicked()
        width: pt.implicitWidth + 26; height: 34; radius: M3.sq ? 0 : M3.rk * (on ? 12 : 17); color: on ? M3.primary : pm.containsMouse ? M3.surfaceHighest : M3.surfaceHigh; Behavior on radius { NumberAnimation { duration: 180 } }
        T { id: pt; anchors.centerIn: parent; text: pk.text; font.pixelSize: 13; color: pk.on ? M3.inkPrimary : M3.ink } MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pk.clicked() } }
    PageScroll {
        anchors.fill: parent
        SectionTitle { text: I18n.t("Seeing"); topPadding: 4 }
        ToggleRow { sym: "contrast"; label: I18n.t("More contrast"); desc: I18n.t("Solid panels and stronger letters in the whole shell"); checked: page.c.contrast; onToggled: function(v) { page.put("contrast", v) } }
        ToggleRow { sym: "motion_photos_off"; label: I18n.t("Less motion"); desc: I18n.t("Things fade quickly instead of flying and bouncing; the visualizer rests"); checked: page.c.calm; onToggled: function(v) { page.put("calm", v) } }
        SettingRow { sym: "zoom_in"; label: I18n.t("Magnifier"); desc: page.c.hypr ? I18n.t("Super + Shift + Z, bigger and smaller with Super + Alt + = and -") : I18n.t("Hyprland has it, this window manager does not"); reserved: 200
            Row { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 6; enabled: page.c.hypr; opacity: enabled ? 1 : 0.4
                Btn { text: "−"; onClicked: page.run(["zoom", "out"]) } Btn { text: "+"; onClicked: page.run(["zoom", "in"]) } Btn { text: "1×"; onClicked: page.run(["zoom", "off"]) } } }
        SectionTitle { text: I18n.t("Keys") }
        SettingRow { sym: "keyboard_alt"; label: I18n.t("Keyboard on the screen"); desc: I18n.t("Super + Alt + K. Hold a letter for ą, ę, ó and others"); reserved: 130
            Btn { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("Show it"); sym: "keyboard"; onClicked: page.run(["keyboard"]) } }
        SegRow { sym: "music_note"; label: I18n.t("A sound with every key"); desc: I18n.t("In every app; silent on the lock screen"); options: [{ label: I18n.t("Off"), value: "off" }, { label: I18n.t("Soft"), value: "soft" }, { label: I18n.t("Click"), value: "click" }, { label: I18n.t("Keys"), value: "type" }, { label: I18n.t("Bubble"), value: "bubble" }]; current: page.c.keysound; onChosen: function(v) { page.put("keysound", v) } }
        SliderRow { visible: page.c.keysound !== "off"; label: I18n.t("How loud"); from: 0; to: 100; step: 5; unit: "%"; value: page.c.keyvolume; onCommitted: function(v) { page.put("keyvolume", Math.round(v)) } }
        SettingRow { visible: page.c.keysound !== "off" && !page.canKeys; sym: "lock_open"; label: I18n.t("Your account may not read the keys yet"); desc: I18n.t("One click and your password; it only looks that a key went down, never which one"); reserved: 130
            Btn { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("Allow"); primary: true; onClicked: { Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/rice-hud", "allow"]); page.canKeys = true } } }
        Repeater { model: page.c.hypr ? [["4", "Side button of the mouse, back"], ["5", "Side button of the mouse, forward"]] : []
            delegate: Rectangle { id: mb; required property var modelData; width: parent.width; height: mc.implicitHeight + 32; radius: M3.sq ? 0 : M3.rk * M3.rRowOut; color: M3.card
                Column { id: mc; x: 18; y: 16; width: parent.width - 36; spacing: 10
                    T { text: I18n.t(mb.modelData[1]); font.pixelSize: 14; font.weight: Font.Medium }
                    Flow { width: parent.width; spacing: 6; Repeater { model: page.acts; Pick { required property var modelData; text: I18n.t(modelData[1]); on: page.c["mouse" + mb.modelData[0]] === modelData[0]; onClicked: { const n = Object.assign({}, page.c); n["mouse" + mb.modelData[0]] = modelData[0]; page.c = n; page.run(["mouse", mb.modelData[0], modelData[0]]) } } } } } } }
        SectionTitle { text: I18n.t("Being left alone") }
        ToggleRow { sym: "co_present"; label: I18n.t("Presenting"); desc: I18n.t("Pop-ups say which app it is, not what it says"); checked: page.c.present; onToggled: function(v) { page.put("present", v) } }
        Rectangle { width: parent.width; height: mu.implicitHeight + 32; radius: M3.sq ? 0 : M3.rk * M3.rRowOut; color: M3.card
            Column { id: mu; x: 18; y: 16; width: parent.width - 36; spacing: 10
                T { text: I18n.t("Apps that may not pop up"); font.pixelSize: 14; font.weight: Font.Medium }
                T { kind: "reading"; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 12; color: M3.inkDim; text: I18n.t("They only write into the control center; what is urgent still comes") }
                Flow { width: parent.width; spacing: 6; Repeater { model: page.c.muted; Pick { required property var modelData; on: true; text: modelData + "  ×"; onClicked: page.mute(modelData, false) } } Repeater { model: ["Discord", "Spotify", "Steam", "Telegram", "Slack"].filter(function(a) { return page.c.muted.indexOf(a) < 0 }); Pick { required property var modelData; text: "+ " + modelData; onClicked: page.mute(modelData, true) } } }
                Field { id: mf; width: Math.min(380, parent.width); placeholder: I18n.t("Another app, by the name on its notifications"); onAccepted: { if (text.trim() !== "") { page.mute(text.trim(), true); text = "" } } } } }
        SectionTitle { text: I18n.t("Lights, camera") }
        ToggleRow { sym: "light_group"; label: I18n.t("Lights in your color"); desc: page.c.openrgb ? I18n.t("Keyboard, mouse and case follow the wallpaper, with OpenRGB") : I18n.t("It needs the program OpenRGB"); checked: page.c.rgb; onToggled: function(v) { page.put("rgb", v) } }
        SettingRow { visible: page.c.camera; sym: "photo_camera"; label: I18n.t("Look through the camera"); desc: page.c.viewer ? I18n.t("Before a call: how do I look") : I18n.t("It needs mpv"); reserved: 130
            Btn { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("Show it"); sym: "videocam"; onClicked: page.run(["camera"]) } }
    }
}
