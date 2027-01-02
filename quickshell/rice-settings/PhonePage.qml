import Quickshell
import Quickshell.Io
import QtQuick

// V10, Settings > System > Phone: an Android phone beside this computer (rice-phone: KDE Connect and scrcpy).
Item {
    id: page
    property var ctl: Prefs.win
    readonly property string b: Quickshell.env("HOME") + "/.local/bin/rice-phone"
    property var s: null
    Process { id: g; command: [page.b, "state"]; running: true; property bool background: true; stdout: StdioCollector { onStreamFinished: { try { page.s = JSON.parse(text) } catch (e) { } } } }
    Timer { interval: 6000; repeat: true; running: page.visible && page.ctl.visible; onTriggered: if (!g.running) g.running = true }
    function tell(a, msg) { Quickshell.execDetached([b].concat(a)); if (msg) page.ctl.status = msg }
    PageScroll {
        anchors.fill: parent
        // not there yet
        Rectangle {
            visible: page.s !== null && !page.s.kdeconnect
            width: parent.width; height: nc.implicitHeight + 48; radius: M3.sq ? 0 : M3.rk * M3.rXL; color: M3.primaryContainer
            Column { id: nc; x: 26; y: 24; width: parent.width - 52; spacing: 12
                T { kind: "title"; text: I18n.t("Your phone, right here"); font.pixelSize: 24; font.weight: Font.Bold; color: M3.inkPrimaryC }
                T { kind: "reading"; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkPrimaryC; text: I18n.t("Its notifications, its battery, files both ways and its clipboard. It needs KDE Connect here and the app of the same name on the phone, both in the same Wi-Fi.") }
                T { visible: !!page.s && page.s.how !== ""; text: page.s ? page.s.how : ""; font.family: Fonts.mono; font.pixelSize: 12; color: M3.inkPrimaryC }
                Btn { text: I18n.t("Install"); sym: "download"; primary: true; onClicked: page.tell(["install"]) } }
        }
        Repeater {
            model: page.s ? page.s.phones : []
            delegate: Rectangle {
                id: ph
                required property var modelData
                width: parent.width; height: pc.implicitHeight + 44; radius: M3.sq ? 0 : M3.rk * M3.rXL; color: M3.card
                Column { id: pc; x: 22; y: 22; width: parent.width - 44; spacing: 16
                    Item { width: parent.width; height: 64
                        Item { width: 64; height: 64; Blob { anchors.fill: parent; kind: Prefs.accentShape; color: ph.modelData.here ? M3.primary : M3.surfaceHighest } Icon { anchors.centerIn: parent; name: "smartphone"; glyph: "\uf10b"; size: 28; color: ph.modelData.here ? M3.inkPrimary : M3.inkDim } }
                        Column { x: 82; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                            T { text: ph.modelData.name; font.pixelSize: 20; font.weight: Font.DemiBold }
                            T { font.pixelSize: 13; color: M3.inkDim; text: !ph.modelData.here ? I18n.t("Not in reach") : !ph.modelData.paired ? I18n.t("Found, not paired yet") : ph.modelData.battery >= 0 ? I18n.t("Connected") + "  ·  " + ph.modelData.battery + "%" + (ph.modelData.charging ? "  ·  " + I18n.t("charging") : "") : I18n.t("Connected") } }
                        Rectangle { visible: ph.modelData.battery >= 0; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 120; height: 14; radius: 7; color: M3.surfaceHighest; Rectangle { height: 14; radius: 7; width: Math.max(14, parent.width * ph.modelData.battery / 100); color: ph.modelData.battery < 20 && !ph.modelData.charging ? M3.error : M3.primary } } }
                    Flow { width: parent.width; spacing: 8
                        Btn { visible: !ph.modelData.paired && ph.modelData.here; text: I18n.t("Pair"); sym: "link"; primary: true; onClicked: page.tell(["pair", ph.modelData.id], I18n.t("Say yes on the phone")) }
                        Btn { visible: ph.modelData.paired && ph.modelData.here; text: I18n.t("Send files"); sym: "upload_file"; primary: true; onClicked: page.tell(["pick", ph.modelData.id]) }
                        Btn { visible: ph.modelData.paired && ph.modelData.here; text: I18n.t("Send what you copied"); sym: "content_paste_go"; onClicked: page.tell(["clip", ph.modelData.id], I18n.t("It is on the phone's clipboard")) }
                        Btn { visible: ph.modelData.paired && ph.modelData.here; text: I18n.t("Make it ring"); sym: "notifications_active"; onClicked: page.tell(["ring", ph.modelData.id]) }
                        Btn { visible: ph.modelData.paired; text: I18n.t("Forget it"); sym: "link_off"; onClicked: page.tell(["unpair", ph.modelData.id]) } } }
            }
        }
        T { kind: "reading"; visible: !!page.s && page.s.kdeconnect && page.s.phones.length === 0; width: parent.width; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; topPadding: 30; bottomPadding: 20; color: M3.inkDim; font.pixelSize: 14; text: I18n.t("No phone yet. Open KDE Connect on it, in the same Wi-Fi: it shows up here within a few seconds.") }
        SectionTitle { text: I18n.t("Its screen"); sub: I18n.t("See and use the phone in a window, with a cable or over Wi-Fi (USB debugging has to be on).") }
        SettingRow { sym: "screen_share"; label: "scrcpy"; desc: page.s && page.s.scrcpy ? I18n.t("Ready") : I18n.t("Not installed"); reserved: 150
            Btn { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: page.s && page.s.scrcpy ? I18n.t("Show it") : I18n.t("Install"); sym: page.s && page.s.scrcpy ? "open_in_new" : "download"; onClicked: page.tell([page.s && page.s.scrcpy ? "screen" : "install"]) } }
        T { kind: "reading"; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 12; color: M3.inkDim; text: I18n.t("The phone's notifications come like any other: who may pop up is set in Notifications and in Modes. An iPhone can send files and its clipboard, not its notifications.") }
    }
}
