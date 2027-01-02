import Quickshell
import Quickshell.Io
import QtQuick

// V9.2.4: the Hotspot page of the Wi-Fi card (rice-hotspot): this computer as a Wi-Fi hotspot, or the network you are on for a guest.
// A phone's camera joins with the code; the password can be hidden, and a click copies it.
CardPage {
    id: pg
    property bool live: false
    property var st: ({ ok: true, on: false, ssid: "", password: "", devices: 0, qr: null, share: null })
    property bool loaded: false
    property bool busy: false
    property bool wants: false                 // on its way: on or off
    property string msg: ""
    property bool guest: false                 // the network you are on
    property bool open: false                  // the fields for the name and the password
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rice-hotspot"
    readonly property bool on_: busy ? wants : st.on === true
    readonly property var show_: guest && st.share && !st.on ? st.share : st.on ? st : null
    readonly property var code: show_ && show_.qr ? show_.qr : null
    implicitHeight: 84 + 10 + (msg !== "" ? note.implicitHeight + 10 : 0) + body.implicitHeight; height: implicitHeight
    onLiveChanged: if (live) readP.running = true
    Component.onCompleted: if (live) readP.running = true
    Timer { interval: 5000; repeat: true; running: pg.live && !pg.busy; onTriggered: if (!readP.running) readP.running = true }
    Process { id: readP; command: [pg.bin, "state"]
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); if (JSON.stringify(j) !== JSON.stringify(pg.st)) pg.st = j; pg.loaded = true } catch (e) { } } } }
    Process { id: doP; stderr: StdioCollector { id: err }
        onExited: function(code) { pg.busy = false; pg.msg = code === 0 ? "" : (err.text.trim().split("\n").pop() || "The hotspot did not start"); readP.running = true } }
    function flip() {
        if (doP.running || !st.ok) return
        msg = ""; wants = !st.on; busy = true; guest = false
        doP.command = wants ? [bin, "on", nameF.text.trim() || st.ssid, passF.text.trim() || st.password] : [bin, "off"]; doP.running = true; open = false
    }
    component In: Rectangle {
        id: fi
        property alias text: ti.text
        property string hint: ""
        property string sym: ""
        signal go()
        width: parent ? parent.width : 300; height: 46; radius: Look.sq ? 0 : Look.rk * 23; color: pg.bp.chip; border.width: ti.activeFocus ? 2 : 0; border.color: pg.bp.acc
        MIcon { x: 15; anchors.verticalCenter: parent.verticalCenter; size: 18; name: fi.sym; glyph: ""; color: pg.bp.dim }
        TextInput { id: ti; x: 44; width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter; color: pg.bp.fg; font.family: Fonts.main; font.pixelSize: 14; clip: true; selectByMouse: true; maximumLength: 63; onAccepted: fi.go() }
        Text { x: 44; anchors.verticalCenter: parent.verticalCenter; visible: ti.text === ""; text: fi.hint; color: pg.bp.dim; font.family: Fonts.main; font.pixelSize: 14 }
        MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.IBeamCursor; onClicked: ti.forceActiveFocus() }
    }
    component Pill: Rectangle {
        id: pl
        property string text: ""
        property string sym: ""
        property bool strong: false
        signal hit()
        height: 38; width: pr.implicitWidth + 30; radius: Look.sq ? 0 : Look.rk * (pm.pressed ? 12 : 19); color: strong ? pg.bp.acc : pm.containsMouse ? pg.bp.cont : pg.bp.chip
        Behavior on radius { NumberAnimation { duration: 160 } } Behavior on color { ColorAnimation { duration: 140 } }
        Row { id: pr; anchors.centerIn: parent; spacing: 7
            MIcon { anchors.verticalCenter: parent.verticalCenter; size: 17; name: pl.sym; glyph: ""; color: pl.strong ? pg.bp.ink : pg.bp.fg }
            Text { anchors.verticalCenter: parent.verticalCenter; text: pl.text; color: pl.strong ? pg.bp.ink : pg.bp.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium } }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); pl.hit() } }
    }

    Rectangle {
        id: hero
        width: parent.width; height: 84; radius: Look.sq ? 0 : Look.rk * 30; color: pg.on_ ? pg.bp.cont : pg.bp.chip; Behavior on color { ColorAnimation { duration: 220 } }
        Item { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 58; height: 58
            // the air around it, while it is on
            Repeater { model: 2
                delegate: Rectangle { id: ring; required property int index; anchors.centerIn: parent; width: 54; height: 54; radius: 27; color: "transparent"; border.width: 2; border.color: pg.bp.acc; opacity: 0
                    SequentialAnimation { running: pg.on_ && pg.live && !Look.eco; loops: Animation.Infinite; onRunningChanged: if (!running) ring.opacity = 0
                        PauseAnimation { duration: ring.index * 1100 }
                        ParallelAnimation { NumberAnimation { target: ring; property: "scale"; from: 0.9; to: 1.45; duration: 1900; easing.type: Easing.OutCubic } NumberAnimation { target: ring; property: "opacity"; from: 0.7; to: 0; duration: 1900 } }
                        PauseAnimation { duration: 300 + (1 - ring.index) * 1100 } } } }
            Blob { anchors.centerIn: parent; width: 54; height: 54; kind: pg.on_ ? Look.shape : "circle"; color: pg.on_ ? pg.bp.acc : pg.bp.cont; SlowSpin { turn: 360; period: pg.busy ? 2600 : 40000; running: pg.on_ && pg.live } }
            MIcon { anchors.centerIn: parent; size: 24; name: pg.on_ ? "wifi_tethering" : "wifi_tethering_off"; glyph: ""; color: pg.on_ ? pg.bp.ink : pg.bp.inkCont } }
        Column { x: 88; width: parent.width - x - 84; anchors.verticalCenter: parent.verticalCenter; spacing: 1
            Text { width: parent.width; elide: Text.ElideRight; text: Tr.t("Hotspot"); color: pg.on_ ? pg.bp.inkCont : pg.bp.fg; font.family: Fonts.main; font.pixelSize: 17; font.weight: Font.Bold }
            Text { width: parent.width; elide: Text.ElideRight; color: pg.on_ ? pg.bp.inkCont : pg.bp.dim; font.family: Fonts.main; font.pixelSize: 12
                text: !pg.loaded ? "" : !pg.st.ok ? Tr.t(pg.st.why) : pg.busy ? (pg.wants ? Tr.t("Starting…") : Tr.t("Stopping…")) : pg.st.on ? (pg.st.devices === 0 ? Tr.t("Nobody has joined yet") : Tr.t("Devices: %1").replace("%1", pg.st.devices)) : Tr.t("Share your internet over Wi-Fi") } }
        CardSwitch { visible: pg.st.ok === true; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; bp: pg.bp; on: pg.on_; onFlipped: pg.flip() }
    }
    Text { id: note; visible: pg.msg !== ""; x: 8; y: 92; width: parent.width - 16; wrapMode: Text.WordWrap; text: Tr.t(pg.msg); color: Look.bad; font.family: Fonts.main; font.pixelSize: 12 }
    Column {
        id: body
        y: 94 + (pg.msg !== "" ? note.implicitHeight + 10 : 0); width: parent.width; spacing: 10
        // ---------- the code ----------
        Rectangle {
            visible: pg.code !== null
            width: parent.width; height: 212; radius: Look.sq ? 0 : Look.rk * 30; color: pg.bp.chip
            Rectangle {
                x: 14; anchors.verticalCenter: parent.verticalCenter; width: 186; height: 186; radius: Look.sq ? 0 : Look.rk * 24; color: "white"
                Canvas {
                    id: qc
                    anchors.fill: parent; anchors.margins: 18
                    readonly property var rows: pg.code || []
                    onRowsChanged: requestPaint(); onVisibleChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"), n = rows.length; c.reset(); if (!n) return
                        const k = width / n; c.fillStyle = "#111318"
                        const eye = (r, x) => (r < 7 && (x < 7 || x >= n - 7)) || (r >= n - 7 && x < 7)
                        // soft dots; the three corners as whole rounded squares, which cameras find best
                        for (let r = 0; r < n; r++) for (let x = 0; x < n; x++) if (rows[r][x] === "1" && !eye(r, x)) { c.beginPath(); c.roundedRect(x * k - 0.2, r * k - 0.2, k + 0.4, k + 0.4, k * 0.28, k * 0.28); c.fill() }
                        for (const e of [[0, 0], [n - 7, 0], [0, n - 7]]) {
                            const x = e[0] * k, y = e[1] * k
                            c.fillStyle = "#111318"; c.beginPath(); c.roundedRect(x, y, 7 * k, 7 * k, 1.6 * k, 1.6 * k); c.fill()
                            c.fillStyle = "#ffffff"; c.beginPath(); c.roundedRect(x + k, y + k, 5 * k, 5 * k, 0.9 * k, 0.9 * k); c.fill()
                            c.fillStyle = "#111318"; c.beginPath(); c.roundedRect(x + 2 * k, y + 2 * k, 3 * k, 3 * k, 0.8 * k, 0.8 * k); c.fill()
                        }
                    }
                }
            }
            Column { x: 216; width: parent.width - x - 14; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Text { text: Tr.t("Network"); color: pg.bp.dim; font.family: Fonts.main; font.pixelSize: 11 }
                Text { width: parent.width; text: pg.show_ ? pg.show_.ssid : ""; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WrapAnywhere; color: pg.bp.fg; font.family: Fonts.main; font.pixelSize: 15; font.weight: Font.Bold }
                Item { width: 1; height: 4 }
                Text { visible: pw.text !== ""; text: Tr.t("Password"); color: pg.bp.dim; font.family: Fonts.main; font.pixelSize: 11 }
                Text { id: pw; property bool seen: false; width: parent.width; text: pg.show_ && pg.show_.password ? (seen ? pg.show_.password : "\u2022".repeat(10)) : ""; wrapMode: Text.WrapAnywhere; maximumLineCount: 3; color: pg.bp.fg; font.family: Fonts.numbers; font.pixelSize: 15; font.weight: Font.DemiBold }
                Item { width: 1; height: 4 }
                Row { visible: pw.text !== ""; spacing: 6
                    Pill { width: 44; sym: pw.seen ? "visibility_off" : "visibility"; onHit: pw.seen = !pw.seen }
                    Pill { id: cp; property bool done: false; width: 44; sym: done ? "check" : "content_copy"; onHit: { Quickshell.execDetached(["wl-copy", "--", pg.show_.password]); done = true; cpT.restart() } Timer { id: cpT; interval: 1500; onTriggered: cp.done = false } } }
                Text { width: parent.width; wrapMode: Text.WordWrap; topPadding: 4; text: Tr.t("Point a phone's camera at it"); color: pg.bp.dim; font.family: Fonts.main; font.pixelSize: 11 } }
        }
        // ---------- off: what it is called, or the network you are on ----------
        Row { visible: !pg.st.on && !pg.busy && pg.loaded; spacing: 8
            Pill { visible: !!pg.st.share; strong: pg.guest; sym: "qr_code_2"; text: Tr.t("Code of this Wi-Fi"); onHit: { pg.guest = !pg.guest; pg.open = false } }
            Pill { visible: pg.st.ok === true; strong: pg.open; sym: "edit"; text: Tr.t("Name and password"); onHit: { pg.open = !pg.open; pg.guest = false } } }
        Column { visible: pg.open && !pg.st.on; width: parent.width; spacing: 8
            In { id: nameF; sym: "wifi"; hint: pg.st.ssid || Tr.t("Name of the network"); onGo: pg.flip() }
            In { id: passF; sym: "key"; hint: pg.st.password || Tr.t("Password (made up when empty)"); onGo: pg.flip() } }
        Text { visible: pg.st.ok === true && !pg.st.on && !!pg.st.share && pg.code === null && !pg.open; x: 8; width: parent.width - 16; wrapMode: Text.WordWrap; text: Tr.t("With one Wi-Fi card your own Wi-Fi pauses while the hotspot is on: the internet comes over a cable then"); color: pg.bp.dim; font.family: Fonts.main; font.pixelSize: 11 }
    }
}
