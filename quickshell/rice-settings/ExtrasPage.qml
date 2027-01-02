import Quickshell
import Quickshell.Io
import QtQuick

// Settings > System > Extras (V9.1.8): what is there when you want it.
Item {
    id: page
    property var ctl: Prefs.win
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/"
    property bool askpass: false
    property var soft: ({ on: false, level: 50, ok: true })
    property var face: ({ ok: false, why: "", step: "" })
    property bool faceOn: false
    property var srcs: []
    property var vpn: ({ ok: true, why: "", vpns: [] })
    property bool tess: true
    function status(s) { if (ctl) ctl.status = s }
    function sh(a) { Quickshell.execDetached(a) }
    component Ask: Process { id: ak; property var got: null; running: true; stdout: StdioCollector { onStreamFinished: { try { ak.got(JSON.parse(text)) } catch (e) { } } } }
    Ask { command: [page.bin + "rice-extras", "state"]; got: function(j) { page.askpass = j.askpass === true } }
    Ask { command: [page.bin + "hypr-set", "soft", "state"]; got: function(j) { page.soft = j } }
    Ask { command: [page.bin + "rice-lock", "state"]; got: function(j) { page.faceOn = j.face === true } }
    Ask { id: srcP; command: [page.bin + "rice-wallnet", "sources"]; got: function(j) { page.srcs = j } }
    Ask { id: vpnP; command: [page.bin + "rice-vpn", "list"]; got: function(j) { page.vpn = j } }
    Ask { id: faceP; command: [page.bin + "rice-lock", "face"]; got: function(j) { page.face = j } }
    Ask { command: ["bash", "-c", "command -v tesseract >/dev/null && echo true || echo false"]; got: function(j) { page.tess = j } }
    // the setup and the file window are other programs: look again while the page is open
    Timer { interval: 4000; repeat: true; running: page.visible; onTriggered: { faceP.running = true; vpnP.running = true } }

    PageScroll {
        anchors.fill: parent

        SectionTitle { text: I18n.t("Extras"); sym: "extension"; sub: I18n.t("Turn on what you want. Nothing here is on by itself.") }

        SectionTitle { text: I18n.t("Password window"); sym: "admin_panel_settings"; sub: I18n.t("When a program wants to do something only the administrator may") }
        ToggleRow { label: I18n.t("In the look of the shell"); desc: I18n.t("Off: the window of hyprpolkitagent, like before"); dflt: false; checked: page.askpass
            onToggled: function(v) { page.askpass = v; page.sh([page.bin + "rice-extras", "askpass", v ? "on" : "off"]); page.status(I18n.t("Applied")) } }
        Btn { visible: page.askpass; sym: "play_arrow"; icon: ""; text: I18n.t("Try it"); onClicked: page.sh(["pkexec", "true"]) }

        SectionTitle { text: I18n.t("Soft white"); sym: "brightness_5"; sub: I18n.t("White pages and sudden bright windows do not blind you any more. Dark things stay as they are.") }
        ToggleRow { label: I18n.t("Soften bright places"); desc: page.soft.ok ? I18n.t("In a photo editor turn it off: it changes what you see") : I18n.t("Only on Hyprland"); enabled: page.soft.ok; opacity: enabled ? 1 : 0.5; dflt: false; checked: page.soft.on
            onToggled: function(v) { page.soft = Object.assign({}, page.soft, { on: v }); page.sh([page.bin + "hypr-set", "soft", v ? "on" : "off"]); page.status(I18n.t("Applied")) } }
        SliderRow { visible: page.soft.ok && page.soft.on; label: I18n.t("How much"); from: 10; to: 100; step: 5; unit: " %"; dflt: 50; value: page.soft.level
            onCommitted: function(x) { page.soft = Object.assign({}, page.soft, { level: Math.round(x) }); page.sh([page.bin + "hypr-set", "soft", String(Math.round(x))]) } }

        SectionTitle { text: I18n.t("Translate the screen"); sym: "translate"; sub: I18n.t("Super + Shift + T: everything written on the screen turns into your language, where it stands") }
        SettingRow { label: I18n.t("Try it now"); desc: page.tess ? I18n.t("The picture stays here; the text goes to the translator") : I18n.t("Install tesseract first (Arch: tesseract tesseract-data-eng tesseract-data-pol)"); reserved: 170
            Btn { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; enabled: page.tess; opacity: enabled ? 1 : 0.5; sym: "translate"; icon: ""; text: I18n.t("Translate"); onClicked: page.sh([page.bin + "rice-lens"]) } }

        SectionTitle { text: "VPN"; sym: "vpn_key"; sub: I18n.t("Click Wi-Fi on the bar, last tab. In the control center there is a tile for it (the pencil adds it).") }
        SettingRow { label: page.vpn.vpns && page.vpn.vpns.length > 0 ? page.vpn.vpns.map(function(v) { return v.name + (v.on ? " ✓" : "") }).join(",  ") : I18n.t("No VPN yet"); desc: page.vpn.ok === false ? I18n.t(page.vpn.why || "") : I18n.t("A .conf file for WireGuard or .ovpn for OpenVPN"); reserved: 170
            Btn { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; enabled: page.vpn.ok !== false; opacity: enabled ? 1 : 0.5; sym: "add"; icon: ""; text: I18n.t("Add a file")
                onClicked: page.sh(["bash", "-c", "e=$(\"$1\" import 2>&1); c=$?; [ $c = 3 ] && exit; notify-send -a 'DarkShadowShell Reimagined' -i network-vpn VPN \"$e\"", "_", page.bin + "rice-vpn"]) } }

        SectionTitle { text: I18n.t("Wallpapers from the internet"); sym: "travel_explore"; sub: I18n.t("Super + W, the tab Internet. Wallhaven works at once; Pexels and Unsplash want a free key of your own.") }
        Repeater {
            model: page.srcs.filter(function(s) { return s.needs })
            delegate: SettingRow {
                id: kr
                required property var modelData
                property bool edit: false
                label: modelData.name; reserved: edit ? 460 : 190
                desc: modelData.key ? I18n.t("Your key is saved on this computer") : (modelData.id === "pexels" ? "pexels.com/api" : "unsplash.com/developers")
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                    Rectangle { visible: kr.edit; width: 270; height: 40; radius: M3.sq ? 0 : M3.rk * 20; color: M3.surfaceHighest; border.width: ki.activeFocus ? 2 : 0; border.color: M3.primary
                        TextInput { id: ki; anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; verticalAlignment: TextInput.AlignVCenter; clip: true; color: M3.ink; font.family: Fonts.main; font.pixelSize: 13; echoMode: TextInput.Password; onAccepted: kr.keep() } }
                    Btn { text: kr.edit ? I18n.t("Save") : (kr.modelData.key ? I18n.t("Forget") : I18n.t("Add the key")); primary: kr.edit
                        onClicked: { if (kr.edit) kr.keep(); else if (kr.modelData.key) { page.sh([page.bin + "rice-wallnet", "key", kr.modelData.id, ""]); again.restart() } else { kr.edit = true; ki.forceActiveFocus() } } }
                }
                // (through a pipe: an argument could be read by other programs)
                Process { id: kp; command: ["bash", "-c", "\"$1\" key \"$2\"", "_", page.bin + "rice-wallnet", kr.modelData.id]; stdinEnabled: true
                    onStarted: { write(ki.text.trim() + "\n"); ki.text = "" }
                    onExited: function(c) { if (c === 0) { kr.edit = false; page.status(I18n.t("Saved")); srcP.running = true } else page.status(I18n.t("That does not look like a key")) } }
                function keep() { if (ki.text.trim() === "") { edit = false; return } kp.running = true }
            }
        }
        Timer { id: again; interval: 500; onTriggered: srcP.running = true }

        SectionTitle { text: I18n.t("Unlock with your face"); sym: "face"; sub: I18n.t("The lock screen looks at you after a key or a click (Howdy). The password always works.") }
        ToggleRow { label: I18n.t("Face"); desc: page.face.ok ? I18n.t("Ready") : I18n.t(page.face.why || "Looking ..."); enabled: page.face.ok || page.faceOn; opacity: enabled ? 1 : 0.5; dflt: false; checked: page.faceOn
            onToggled: function(v) { page.faceOn = v; page.sh([page.bin + "rice-lock", "set", "face", v ? "on" : "off"]); page.status(I18n.t("Applied")) } }
        Btn { visible: !page.face.ok && page.face.step !== ""; sym: "terminal"; icon: ""; text: I18n.t("Set it up in a terminal"); onClicked: page.sh([page.bin + "rice-lock", "face-setup"]) }
        T { width: parent.width; wrapMode: Text.WordWrap; kind: "reading"; color: M3.inkDim; font.pixelSize: 12; text: I18n.t("Only an infrared camera (Windows Hello) is safe. An ordinary webcam can be fooled with a photo of you.") }
    }
}
