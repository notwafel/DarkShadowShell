import Quickshell
import Quickshell.Io
import QtQuick

// V10, Settings > System > Apps and startup: which app opens what, what starts with the desktop, what the launcher leaves out
// (rice-startup), and the rows of the desktop's right-click menu.
Item {
    id: page
    property var ctl: Prefs.win
    readonly property string b: Quickshell.env("HOME") + "/.local/bin/rice-startup"
    property var s: ({ apps: [], kinds: [], starts: [], hidden: [] })
    Process { id: g; command: [page.b, "state"]; running: true; stdout: StdioCollector { onStreamFinished: { try { page.s = JSON.parse(text) } catch (e) { } } } }
    Process { id: p; onExited: g.running = true }
    function tell(a) { if (p.running) { Quickshell.execDetached([b].concat(a)); again.restart(); return } p.command = [b].concat(a); p.running = true }
    Timer { id: again; interval: 700; onTriggered: g.running = true }
    function appOf(id) { return s.apps.find(function(a) { return a.id === id }) || { id: id, name: id, icon: "" } }
    property var off: []
    FileView { id: mf; path: Quickshell.env("HOME") + "/.config/rice/desk-menu.json"; printErrors: false; atomicWrites: true; onLoaded: { try { const l = JSON.parse(text()); if (Array.isArray(l)) page.off = l } catch (e) { } } }
    property string open: ""
    PageScroll {
        anchors.fill: parent
        SectionTitle { text: I18n.t("What opens your files"); sub: I18n.t("Click one to choose another app.") }
        Repeater {
            model: page.s.kinds
            delegate: Column {
                id: k
                required property var modelData
                readonly property var cur: modelData.apps.find(function(a) { return a.id === k.modelData.now }) || page.appOf(modelData.now)
                width: parent.width; spacing: 6
                SettingRow { host: k; sym: k.modelData.icon; label: I18n.t(k.modelData.name); desc: k.modelData.now === "" ? I18n.t("Nothing yet") : k.cur.name; reserved: 60
                    Image { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; sourceSize.width: 64; sourceSize.height: 64; source: k.cur.icon !== "" ? Icons.get(k.cur.icon, true) : "" }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.open = page.open === k.modelData.key ? "" : k.modelData.key } }
                Flow { visible: page.open === k.modelData.key; width: parent.width; spacing: 6; bottomPadding: 8; topPadding: 4
                    T { visible: k.modelData.apps.length === 0; text: I18n.t("No app on this computer opens it"); color: M3.inkDim; font.pixelSize: 13 }
                    Repeater { model: page.open === k.modelData.key ? k.modelData.apps : []
                        delegate: Rectangle { id: o; required property var modelData; readonly property bool on: modelData.id === k.modelData.now
                            width: or.implicitWidth + 26; height: 42; radius: M3.sq ? 0 : M3.rk * (on ? 14 : 21); color: on ? M3.primary : om.containsMouse ? M3.surfaceHighest : M3.surfaceHigh
                            Row { id: or; anchors.centerIn: parent; spacing: 8; Image { anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24; sourceSize.width: 48; sourceSize.height: 48; source: Icons.get(o.modelData.icon || "application-x-executable", true) } T { anchors.verticalCenter: parent.verticalCenter; text: o.modelData.name; font.pixelSize: 13; color: o.on ? M3.inkPrimary : M3.ink } }
                            MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { page.tell(["default", k.modelData.key, o.modelData.id]); page.ctl.status = I18n.t(k.modelData.name) + ": " + o.modelData.name } } } } }
            }
        }
        SectionTitle { text: I18n.t("Starts with your desktop"); sub: I18n.t("Once, after you log in.") }
        Repeater {
            model: page.s.starts
            delegate: SettingRow { id: st; required property var modelData; sym: "rocket_launch"; label: modelData.name; desc: modelData.wait > 0 ? I18n.t("After %1 seconds").replace("%1", modelData.wait) : I18n.t("Right away"); reserved: 270
                Row { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Seg { anchors.verticalCenter: parent.verticalCenter; options: [{ label: "0 s", value: "0" }, { label: "5 s", value: "5" }, { label: "20 s", value: "20" }]; current: String(st.modelData.wait); onChosen: function(v) { page.tell(["wait", st.modelData.id, v]) } }
                    Rectangle { width: 38; height: 38; anchors.verticalCenter: parent.verticalCenter; radius: M3.sq ? 0 : M3.rk * 19; color: xm.containsMouse ? M3.errorContainer : "transparent"; Icon { anchors.centerIn: parent; name: "close"; glyph: "\uf00d"; size: 18; color: M3.inkDim } MouseArea { id: xm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.tell(["remove", st.modelData.id]) } } } }
        }
        AppPick { width: parent.width; list: page.s.apps.filter(function(a) { return !page.s.starts.some(function(x) { return x.id === a.id }) }); hint: I18n.t("Find an app to add"); onPicked: function(id) { page.tell(["add", id]) } }
        SectionTitle { text: I18n.t("Hidden in the launcher"); sub: I18n.t("They stay installed. In the launcher: Tab on an app, Hide it.") }
        Flow {
            width: parent.width; spacing: 6; visible: page.s.hidden.length > 0
            Repeater { model: page.s.hidden
                delegate: Rectangle { id: hd; required property var modelData; width: hr.implicitWidth + 26; height: 40; radius: M3.sq ? 0 : M3.rk * 20; color: hm.containsMouse ? M3.surfaceHighest : M3.surfaceHigh
                    Row { id: hr; anchors.centerIn: parent; spacing: 8; Icon { anchors.verticalCenter: parent.verticalCenter; name: "visibility"; glyph: "\uf06e"; size: 17; color: M3.primary } T { anchors.verticalCenter: parent.verticalCenter; text: page.appOf(hd.modelData).name; font.pixelSize: 13 } }
                    MouseArea { id: hm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.tell(["show", hd.modelData]) } } }
        }
        AppPick { width: parent.width; list: page.s.apps.filter(function(a) { return page.s.hidden.indexOf(a.id) < 0 }); hint: I18n.t("Find an app to hide"); onPicked: function(id) { page.tell(["hide", id]) } }
        SectionTitle { text: I18n.t("Right-click menu"); sub: I18n.t("What a right click on the desktop offers.") }
        Repeater {
            model: [["edit", "Edit the desktop"], ["wallpaper", "Change the wallpaper"], ["shuffle", "Next wallpaper"], ["ink_pen", "Draw on the screen"], ["folder", "Files"], ["terminal", "Terminal"], ["settings", "Settings"], ["lock", "Lock"]]
            delegate: ToggleRow { required property var modelData; sym: modelData[0]; label: I18n.t(modelData[1]); checked: page.off.indexOf(modelData[0]) < 0
                onToggled: function(v) { page.off = v ? page.off.filter(function(x) { return x !== modelData[0] }) : page.off.concat([modelData[0]]); mf.setText(JSON.stringify(page.off) + "\n") } }
        }
    }
}
