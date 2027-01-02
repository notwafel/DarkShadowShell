import Quickshell
import Quickshell.Io
import QtQuick

// V9.1.8: the VPN page of the Wi-Fi card (rice-vpn): the ones NetworkManager knows, one click to go through one, and a button to add a file.
CardPage {
    id: pg
    property bool live: false
    property var list: []
    property bool ok: true
    property string why: ""
    property string msg: ""
    property string busy: ""                  // the id that is on its way, or "add"
    property bool loaded: false
    readonly property var cur: list.filter(function(v) { return v.on })[0] || null
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rice-vpn"
    implicitHeight: 84 + (msg !== "" ? note.implicitHeight + 12 : 0) + 10 + (list.length > 0 ? ls.implicitHeight + 10 : (loaded ? 96 : 60)) + 48; height: implicitHeight
    onLiveChanged: if (live) readP.running = true
    Component.onCompleted: if (live) readP.running = true
    Timer { interval: 6000; repeat: true; running: pg.live && pg.busy === ""; onTriggered: if (!readP.running) readP.running = true }
    Process { id: readP; command: [pg.bin, "list"]
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); const t = JSON.stringify(j.vpns); if (t !== JSON.stringify(pg.list)) pg.list = j.vpns; pg.ok = j.ok; pg.why = j.why || ""; pg.loaded = true } catch (e) { } } } }
    Process { id: doP; stderr: StdioCollector { id: err }
        onExited: function(code) { pg.busy = ""; pg.msg = code === 0 || code === 3 ? "" : (err.text.trim().split("\n").pop() || "The VPN did not connect"); readP.running = true } }
    function run(a, who) { if (doP.running) return; msg = ""; busy = who; doP.command = [bin].concat(a); doP.running = true }

    Rectangle {
        id: hero
        width: parent.width; height: 84; radius: Look.sq ? 0 : Look.rk * 30; color: pg.cur ? pg.bp.cont : pg.bp.chip; Behavior on color { ColorAnimation { duration: 220 } }
        Item { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 58; height: 58
            Blob { anchors.centerIn: parent; width: 54; height: 54; kind: pg.cur ? Look.shape : "circle"; color: pg.cur ? pg.bp.acc : pg.bp.cont; SlowSpin { turn: 360; period: pg.busy !== "" ? 2600 : 30000; running: pg.live && (!!pg.cur || pg.busy !== "") } }
            MIcon { anchors.centerIn: parent; size: 24; name: "vpn_key"; glyph: ""; color: pg.cur ? pg.bp.ink : pg.bp.inkCont } }
        Column { x: 88; width: parent.width - x - 84; anchors.verticalCenter: parent.verticalCenter; spacing: 1
            Text { width: parent.width; elide: Text.ElideRight; text: pg.cur ? pg.cur.name : "VPN"; color: pg.cur ? pg.bp.inkCont : pg.bp.fg; font.family: Fonts.main; font.pixelSize: 17; font.weight: Font.Bold }
            Text { width: parent.width; elide: Text.ElideRight; text: !pg.ok ? Tr.t(pg.why) : (pg.busy !== "" && pg.busy !== "add" ? Tr.t("Connecting…") : (pg.cur ? Tr.t("Connected") + "  ·  " + pg.cur.kind : Tr.t("Off"))); color: pg.cur ? pg.bp.inkCont : pg.bp.dim; opacity: pg.cur ? 0.8 : 1; font.family: Fonts.main; font.pixelSize: 12 } }
        CardSwitch { visible: pg.list.length > 0; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; bp: pg.bp; on: !!pg.cur; onFlipped: pg.run([pg.cur ? "down" : "up"], pg.cur ? "off" : "last") }
    }
    Text { id: note; visible: pg.msg !== ""; x: 8; y: 92; width: parent.width - 16; wrapMode: Text.WordWrap; text: Tr.t(pg.msg); color: Look.bad; font.family: Fonts.main; font.pixelSize: 12 }
    CardList { id: ls; visible: pg.list.length > 0; y: 94 + (pg.msg !== "" ? note.implicitHeight + 12 : 0); width: parent.width; bp: pg.bp; maxH: 186
        Repeater { model: pg.list
            delegate: CardRow { required property var modelData; required property int index
                bp: pg.bp; nth: index; icon: modelData.on ? "check" : "vpn_key"; name: modelData.name; chosen: modelData.on; busy: pg.busy === modelData.id
                sub: busy ? Tr.t("Connecting…") : (modelData.on ? Tr.t("Connected") : modelData.kind)
                acts: sure === modelData.id ? [["delete_forever", "drop", true, true]] : [["delete", "ask", true]]
                property string sure: ""
                Timer { id: calm; interval: 2500; onTriggered: sure = "" }
                onHit: pg.run([modelData.on ? "down" : "up", modelData.id], modelData.id)
                onAct: function(k) { if (k === "ask") { sure = modelData.id; calm.restart() } else pg.run(["remove", modelData.id], "drop") } } } }
    Text { visible: pg.loaded && pg.list.length === 0; y: hero.height + 18 + (pg.msg !== "" ? note.implicitHeight + 12 : 0); x: 12; width: parent.width - 24; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: Tr.t("No VPN yet. Your provider gives you a file: .conf for WireGuard or .ovpn for OpenVPN."); color: pg.bp.dim; font.family: Fonts.main; font.pixelSize: 13; lineHeight: 1.2 }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 44; radius: Look.sq ? 0 : Look.rk * (am.pressed ? 12 : 22); color: am.containsMouse ? pg.bp.cont : pg.bp.chip; opacity: pg.ok ? 1 : 0.4; Behavior on radius { NumberAnimation { duration: 180 } }
        Row { anchors.centerIn: parent; spacing: 8
            MIcon { anchors.verticalCenter: parent.verticalCenter; size: 18; name: "add"; glyph: ""; color: pg.bp.acc }
            Text { anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Add a VPN file"); color: pg.bp.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold } }
        // (the card closes: the file window needs the keyboard)
        MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; enabled: pg.ok; cursorShape: Qt.PointingHandCursor
            onClicked: { Sfx.play("click"); Quickshell.execDetached(["bash", "-c", "e=$(\"$1\" import 2>&1); c=$?; [ $c = 3 ] && exit; notify-send -a 'DarkShadowShell Reimagined' -i network-vpn VPN \"$e\"", "_", pg.bin]); pg.bp.close() } } }
}
