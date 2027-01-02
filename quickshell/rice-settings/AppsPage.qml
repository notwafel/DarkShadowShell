import Quickshell
import Quickshell.Io
import QtQuick

// V9.2.3 Settings > Bar & launcher > Apps (rice-entries): websites and commands as apps of your own, and another icon for any app.
// The launcher, the dock and every other menu show them. An app you open here grows into a card with the pictures that fit it.
Item {
    id: page
    property var ctl: Prefs.win
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rice-entries"
    property var apps: []
    property bool loaded: false
    property string query: ""
    property var pick: null                        // the app whose icon you change
    property var pics: []
    property string kind: "web"                    // what you add: web | cmd
    property bool inTab: false
    property bool inTerm: false
    readonly property bool holdPage: jobP.running
    readonly property var shown: { const q = query.trim().toLowerCase(); return q === "" ? apps : apps.filter(a => a.name.toLowerCase().indexOf(q) >= 0 || a.id.toLowerCase().indexOf(q) >= 0) }

    Process { id: listP; running: true; command: [page.bin, "list"]
        stdout: StdioCollector { onStreamFinished: { try { page.apps = JSON.parse(text); page.loaded = true; if (page.pick) { const p = page.apps.find(a => a.id === page.pick.id); page.pick = p || null } } catch (e) { } } } }
    Process { id: picsP; stdout: StdioCollector { onStreamFinished: { try { page.pics = JSON.parse(text) } catch (e) { page.pics = [] } } } }
    property string wantPics: ""
    function find(q) { wantPics = q; picT.restart() }
    Timer { id: picT; interval: 220; onTriggered: { picsP.running = false; picsP.command = [page.bin, "icons", page.wantPics]; picsP.running = true } }
    Process { id: jobP; property string done: ""
        stderr: StdioCollector { id: jobE }
        onExited: function(code) { page.ctl.status = code === 0 ? done : I18n.t("This could not be applied: %1", jobE.text.trim().replace("rice-entries: ", "").slice(0, 90)); listP.running = true } }
    function job(args, done) { if (jobP.running) return false; jobP.done = done; jobP.command = [bin].concat(args); jobP.running = true; return true }
    function open(a) { pick = a; pics = []; ask.text = ""; find(a.name + " " + a.id.split(".").pop() + " " + (a.icon.indexOf("/") < 0 ? a.icon : "")); ps.body.contentY = 0 }

    component Chip2: Rectangle {
        id: c2
        property string text: ""
        property bool on: false
        signal hit()
        height: 36; width: c2t.implicitWidth + (on ? 50 : 32); radius: M3.sq ? 0 : M3.rk * (on ? 12 : 18)
        color: on ? M3.secondaryContainer : c2m.containsMouse ? M3.surfaceHighest : "transparent"; border.width: on ? 0 : 1; border.color: M3.outlineVariant
        Behavior on radius { NumberAnimation { duration: 180 } } Behavior on width { NumberAnimation { duration: 160 } }
        Row { anchors.centerIn: parent; spacing: 6
            Icon { visible: c2.on; name: "check"; glyph: "\uf00c"; size: 15; color: M3.inkSecondaryC; anchors.verticalCenter: parent.verticalCenter }
            T { id: c2t; text: c2.text; font.pixelSize: 13; font.weight: Font.Medium; color: c2.on ? M3.inkSecondaryC : M3.ink; anchors.verticalCenter: parent.verticalCenter } }
        MouseArea { id: c2m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: c2.hit() }
    }

    PageScroll {
        id: ps
        anchors.fill: parent

        // ---------- one app: its icon ----------
        Rectangle {
            visible: page.pick !== null
            width: parent.width; height: visible ? 500 : 0
            radius: M3.sq ? 0 : M3.rk * M3.rXL; color: M3.card; clip: true
            Item { x: 22; y: 20; width: 72; height: 72
                Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * 24; color: M3.surfaceHighest }
                Image { anchors.centerIn: parent; width: 48; height: 48; sourceSize: Qt.size(96, 96); source: page.pick ? Icons.get(page.pick.icon, "application-x-executable") : ""; asynchronous: true } }
            Column { x: 112; y: 26; width: parent.width - 112 - 340; spacing: 4
                T { kind: "title"; text: page.pick ? page.pick.name : ""; font.pixelSize: 22; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideRight }
                T { text: I18n.t("Click a picture and it is its icon, everywhere"); font.pixelSize: 12; color: M3.inkDim; width: parent.width; elide: Text.ElideRight } }
            Row { anchors.right: parent.right; anchors.rightMargin: 18; y: 34; spacing: 6
                Btn { text: I18n.t("A picture of yours"); sym: "image"; icon: "\uf03e"; onClicked: page.fromFile() }
                Btn { visible: !!page.pick && page.pick.changed; variant: "text"; width: 44; text: ""; sym: "restart_alt"; icon: "\uf0e2"; onClicked: page.job(["icon-reset", page.pick.id], I18n.t("Its own icon again")) }
                Btn { variant: "text"; width: 44; text: ""; sym: "close"; icon: "\u00d7"; onClicked: page.pick = null } }
            Field { id: ask; x: 22; y: 108; width: parent.width - 44; placeholder: I18n.t("Search the icons: music, game, heart ..."); onTextChanged: if (page.pick) page.find(text.trim() !== "" ? text : page.pick.name + " " + page.pick.icon) }
            GridView {
                id: pg
                x: 16; y: 164; width: parent.width - 32; height: parent.height - y - 12; clip: true
                cellWidth: Math.floor(width / Math.floor(width / 84)); cellHeight: 84
                model: page.pics; boundsBehavior: Flickable.StopAtBounds; cacheBuffer: 84
                WheelScroll { flick: pg; outer: ps.wheel }
                delegate: Item {
                    id: pc
                    required property var modelData
                    readonly property bool on: !!page.pick && page.pick.icon === modelData.name
                    width: pg.cellWidth; height: 84
                    Rectangle { anchors.fill: parent; anchors.margins: 4; radius: M3.sq ? 0 : M3.rk * (pcm.pressed ? 14 : 20); color: pc.on ? M3.secondaryContainer : pcm.containsMouse ? M3.surfaceHighest : "transparent"; border.width: pc.on ? 2 : 0; border.color: M3.primary
                        Behavior on color { ColorAnimation { duration: 120 } } Behavior on radius { NumberAnimation { duration: 140 } } }
                    Image { anchors.centerIn: parent; width: 48; height: 48; sourceSize: Qt.size(96, 96); source: "file://" + pc.modelData.path; asynchronous: true
                        scale: pcm.containsMouse ? 1.12 : 1; Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } } }
                    MouseArea { id: pcm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.job(["icon", page.pick.id, pc.modelData.name], I18n.t("%1 has a new icon", page.pick.name)) }
                }
            }
            T { visible: !picsP.running && page.pics.length === 0; anchors.horizontalCenter: parent.horizontalCenter; y: 290; text: I18n.t("No picture fits these words. Try others, in English."); color: M3.inkDim; font.pixelSize: 13 }
        }

        // ---------- add one ----------
        SectionTitle { text: I18n.t("Make one"); sym: "add_circle"; sub: I18n.t("A website or a command becomes an app: in the launcher, the dock and every menu"); topPadding: page.pick ? 22 : 6 }
        Rectangle {
            width: parent.width; height: mk.implicitHeight + 36; radius: M3.sq ? 0 : M3.rk * M3.rXL; color: M3.card
            Column {
                id: mk
                x: 18; y: 18; width: parent.width - 36; spacing: 12
                Row { spacing: 10
                    Seg { options: [{ label: I18n.t("Website"), value: "web" }, { label: I18n.t("Command"), value: "cmd" }]; current: page.kind; onChosen: function(v) { page.kind = v } }
                    Chip2 { anchors.verticalCenter: parent.verticalCenter; visible: page.kind === "web"; text: I18n.t("In the browser, as a tab"); on: page.inTab; onHit: page.inTab = !page.inTab }
                    Chip2 { anchors.verticalCenter: parent.verticalCenter; visible: page.kind === "cmd"; text: I18n.t("In a terminal"); on: page.inTerm; onHit: page.inTerm = !page.inTerm } }
                Row { width: parent.width; spacing: 10
                    Field { id: what; width: (parent.width - 20 - addB.width) * 0.6; placeholder: page.kind === "web" ? "example.com" : I18n.t("e.g. btop, or mpv ~/Music"); onAccepted: page.add() }
                    Field { id: called; width: (parent.width - 20 - addB.width) * 0.4; placeholder: page.kind === "web" ? I18n.t("Its name (or nothing)") : I18n.t("Its name"); onAccepted: page.add() }
                    Btn { id: addB; anchors.verticalCenter: parent.verticalCenter; primary: true; text: jobP.running && jobP.command[1] !== "icon" ? I18n.t("One moment") : I18n.t("Add"); sym: "add"; icon: "+"; onClicked: page.add() } }
                T { width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 12; color: M3.inkDim; text: page.kind === "web" ? I18n.t("With Chromium, Chrome, Brave, Vivaldi or Edge it opens in a window of its own, without tabs. Its icon comes from the website.") : I18n.t("What you would type in a terminal.") }
            }
        }

        // ---------- all of them ----------
        SectionTitle { text: I18n.t("Your apps"); sym: "apps"; sub: I18n.t("Click one to give it another icon. The ones you made come first.") }
        Field { width: parent.width; placeholder: I18n.t("Search your apps"); onTextChanged: page.query = text }
        Flow {
            id: grid
            width: parent.width; spacing: 8
            readonly property int cols: Math.max(4, Math.floor(width / 128))
            Repeater {
                model: page.shown
                delegate: Rectangle {
                    id: ac
                    required property var modelData
                    readonly property bool on: !!page.pick && page.pick.id === modelData.id
                    width: Math.floor((grid.width - (grid.cols - 1) * 8) / grid.cols); height: 112
                    radius: M3.sq ? 0 : M3.rk * (acm.pressed ? 18 : M3.rL); color: on ? M3.secondaryContainer : acm.containsMouse ? M3.cardHi : M3.card
                    Behavior on color { ColorAnimation { duration: 130 } } Behavior on radius { NumberAnimation { duration: 160 } }
                    Image { anchors.horizontalCenter: parent.horizontalCenter; y: 16; width: 46; height: 46; sourceSize: Qt.size(92, 92); source: Icons.get(ac.modelData.icon, "application-x-executable"); asynchronous: true
                        scale: acm.containsMouse ? 1.1 : 1; Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } } }
                    T { x: 8; y: 74; width: parent.width - 16; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap; lineHeight: 0.95; text: ac.modelData.name; font.pixelSize: 12; font.weight: Font.Medium }
                    Rectangle { visible: ac.modelData.changed && !ac.modelData.own; x: 10; y: 10; width: 8; height: 8; radius: 4; color: M3.primary }
                    MouseArea { id: acm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.open(ac.modelData) }
                    // one you made can go again: two clicks
                    Rectangle {
                        id: rmB
                        property bool sure: false
                        visible: ac.modelData.own && (acm.containsMouse || rmm.containsMouse || sure)
                        anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 6; width: 28; height: 28; radius: M3.sq ? 0 : M3.rk * 14; color: sure ? M3.errorContainer : M3.surfaceHighest
                        Icon { anchors.centerIn: parent; size: 15; name: rmB.sure ? "check" : "delete"; glyph: "\uf1f8"; color: rmB.sure ? M3.inkErrorC : M3.ink }
                        Timer { interval: 2500; running: rmB.sure; onTriggered: rmB.sure = false }
                        MouseArea { id: rmm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: if (!rmB.sure) rmB.sure = true; else { rmB.sure = false; page.job(["remove", ac.modelData.id], I18n.t("%1 is gone", ac.modelData.name)) } }
                    }
                }
            }
        }
        T { visible: page.loaded && page.shown.length === 0; text: I18n.t("No app with that name"); color: M3.inkDim; font.pixelSize: 13 }
        Item { width: 1; height: 12 }
    }
    function add() {
        const w = what.text.trim(), n = called.text.trim()
        if (w === "" || (kind === "cmd" && n === "")) { page.ctl.status = kind === "cmd" ? I18n.t("A command and a name, please") : I18n.t("Type an address first"); return }
        const a = kind === "web" ? ["web", w, n].concat(inTab ? ["--tab"] : []) : ["cmd", w, n].concat(inTerm ? ["--term"] : [])
        if (job(a, I18n.t("%1 is in your apps now", n || w))) { what.text = ""; called.text = "" }
    }
    // the file dialog of the desktop (zenity or kdialog), as everywhere in Settings
    Process { id: fileP; property string forId: ""
        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p !== "" && fileP.forId !== "") page.job(["icon", fileP.forId, p], I18n.t("Applied")) } } }
    function fromFile() { if (fileP.running || !pick) return; fileP.forId = pick.id
        fileP.command = ["bash", "-c", "if command -v zenity >/dev/null; then zenity --file-selection --title='Icon' --file-filter='Pictures | *.png *.svg *.jpg *.jpeg *.webp *.ico' 2>/dev/null; elif command -v kdialog >/dev/null; then kdialog --getopenfilename \"$HOME\" 'Pictures (*.png *.svg *.jpg *.jpeg *.webp *.ico)' 2>/dev/null; else notify-send Settings 'zenity is missing'; fi"]; fileP.running = true }
}
