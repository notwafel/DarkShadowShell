import Quickshell
import Quickshell.Io
import QtQuick

// V10, Settings > System > Changes: what you changed lately, one click back, and whole days (rice-changes).
Item {
    id: page
    property var ctl: Prefs.win
    readonly property string b: Quickshell.env("HOME") + "/.local/bin/rice-changes"
    property var s: null
    property string sure: ""
    Process { id: g; command: [page.b, "list"]; running: true; property bool background: true; stdout: StdioCollector { onStreamFinished: { try { page.s = JSON.parse(text) } catch (e) { } } } }
    Process { id: p; onExited: g.running = true }
    Timer { interval: 5000; repeat: true; running: page.visible && page.ctl.visible; onTriggered: if (!g.running && !p.running) g.running = true }
    function ago(t) { const m = Math.floor((Date.now() / 1000 - t) / 60); return m < 1 ? I18n.t("just now") : m < 60 ? m + " min" : m < 1440 ? Math.floor(m / 60) + " h" : Math.floor(m / 1440) + " d" }
    PageScroll {
        anchors.fill: parent
        SectionTitle { text: I18n.t("Changed lately"); topPadding: 4; sub: I18n.t("Undo puts only that one back.") }
        T { visible: page.s !== null && page.s.changes.length === 0; kind: "reading"; width: parent.width; topPadding: 24; bottomPadding: 24; horizontalAlignment: Text.AlignHCenter; color: M3.inkDim; font.pixelSize: 14; text: I18n.t("Nothing yet. What you change from now on shows up here.") }
        Repeater {
            model: page.s ? page.s.changes : []
            delegate: SettingRow { id: ch; required property var modelData; sym: "history"
                label: I18n.t(modelData.area) + ": " + (modelData.n > 3 ? I18n.t("%1 things").replace("%1", modelData.n) : modelData.name)
                desc: (modelData.n > 3 ? "" : I18n.t(modelData.was) + "  →  " + I18n.t(modelData.now) + "  ·  ") + page.ago(modelData.at); reserved: 130
                Btn { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("Undo"); sym: "undo"; onClicked: { if (p.running) return; const n = JSON.parse(JSON.stringify(page.s)); n.changes = n.changes.filter(function(x) { return x.id !== ch.modelData.id }); p.command = [page.b, "undo", ch.modelData.id]; p.running = true; page.s = n; page.ctl.status = I18n.t("It is how it was") } } }
        }
        SectionTitle { text: I18n.t("A whole day back"); sub: I18n.t("Every setting as it was at the start of that day. What you have now is kept too.") }
        Flow { width: parent.width; spacing: 8
            Repeater { model: page.s ? page.s.days : []
                delegate: Btn { required property var modelData; primary: page.sure === modelData; text: page.sure === modelData ? I18n.t("Sure? Click again") : modelData; sym: "event"; onClicked: { if (page.sure !== modelData) { page.sure = modelData; sureT.restart(); return } page.sure = ""; if (!p.running) { p.command = [page.b, "day", modelData]; p.running = true; page.ctl.status = I18n.t("Settings of %1").replace("%1", modelData) } } } } }
        Timer { id: sureT; interval: 4000; onTriggered: page.sure = "" }
    }
}
