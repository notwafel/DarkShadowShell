import Quickshell
import Quickshell.Io
import QtQuick

// Settings > System > Other desktops (V9.2.6; rice-sessions): the desktops on this computer as cards, which one comes at the next
// login, and the shell on the other window manager it knows.
Item {
    id: page
    property var ctl: Prefs.win
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rice-sessions"
    property var data_: ({ items: [], dm: "", can: false, get: [] })
    property string sure: ""
    property bool loaded: false
    Process { id: listP; command: [page.bin, "json"]; running: true
        stdout: StdioCollector { onStreamFinished: { try { page.data_ = JSON.parse(text) } catch (e) { } page.loaded = true } } }
    Timer { interval: 6000; repeat: true; running: page.visible; onTriggered: if (!setP.running) listP.running = true }
    Process { id: setP; property string what: ""; stderr: StdioCollector { id: setE }
        onExited: function(code) { page.ctl.status = code === 0 ? I18n.t("%1 comes at the next login", what) : I18n.t("This could not be applied: %1", setE.text.trim().slice(0, 90)); listP.running = true } }
    function next(s) { if (setP.running) return; setP.what = s.name; setP.command = [bin, "next", s.id]; setP.running = true }
    Timer { id: calm; interval: 4000; onTriggered: page.sure = "" }
    function go(s) { if (sure !== s.id) { sure = s.id; calm.restart(); return } sure = ""; Quickshell.execDetached([bin, "go", s.id]) }

    readonly property var says: ({ hyprland: I18n.t("Windows share the screen, with animations of every kind"), niri: I18n.t("Windows stand in a row that goes on to the side"),
        mango: I18n.t("Small and quick, with a layout of its own for every workspace"), sway: I18n.t("The calm classic: windows share the screen, nothing moves by itself"),
        drift: I18n.t("One endless canvas: drag it, zoom it, and fly between places") })
    readonly property var names: ({ hyprland: "Hyprland", niri: "niri", mango: "MangoWM", sway: "sway", drift: "DriftWM" })

    PageScroll {
        anchors.fill: parent
        SectionTitle { text: I18n.t("On this computer"); sym: "desktop_windows"; topPadding: 6
            sub: I18n.t("Your files stay the same in every one of them. The shell runs on Hyprland, niri, MangoWM, sway and DriftWM; in the others it stays off.") }
        Grid {
            id: grid
            width: parent.width; spacing: 12
            columns: width > 640 ? 2 : 1
            Repeater {
                model: page.data_.items
                Rectangle {
                    id: c
                    required property var modelData
                    readonly property bool now: modelData.now
                    width: (grid.width - (grid.columns - 1) * 12) / grid.columns; height: 196
                    radius: M3.sq ? 0 : M3.rk * M3.rXL; color: now ? M3.primaryContainer : M3.card; clip: true
                    readonly property color ink: now ? M3.inkPrimaryC : M3.ink
                    // a little picture of how its windows lie: side by side, a strip that goes on, one layout and another, or loose ones
                    Item {
                        x: 20; y: 20; width: 128; height: 80
                        Rectangle { anchors.fill: parent; radius: M3.sq ? 0 : M3.rk * 16; color: c.now ? Qt.rgba(c.ink.r, c.ink.g, c.ink.b, 0.12) : M3.surfaceHighest }
                        Item { anchors.fill: parent; anchors.margins: 8; clip: true
                            property color w: c.now ? c.ink : M3.primary
                            id: pic
                            Repeater {
                                model: c.modelData.wm === "mango" ? (cm.hovered ? [[0, 0, 36, 30], [38, 0, 36, 30], [0, 34, 74, 30], [78, 0, 34, 64]] : [[0, 0, 54, 64], [58, 0, 54, 20], [58, 22, 54, 20], [58, 44, 54, 20]])
                                     : c.modelData.wm === "hyprland" ? [[0, 0, 62, 64], [66, 0, 46, 30], [66, 34, 46, 30]] : c.modelData.wm === "niri" ? [[-14, 0, 40, 64], [30, 0, 52, 64], [86, 0, 52, 64]]
                                     : c.modelData.wm === "sway" ? [[0, 0, 54, 64], [58, 0, 54, 64]] : c.modelData.wm === "drift" ? [[2, 8, 34, 26], [44, 22, 40, 30], [90, 4, 26, 22], [20, 44, 20, 16]] : [[0, 6, 58, 42], [34, 20, 62, 44]]
                                Rectangle { required property var modelData; required property int index; x: modelData[0] + pic.slide; y: modelData[1]; width: modelData[2]; height: modelData[3]; radius: M3.sq ? 0 : M3.rk * 7
                                    Behavior on width { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                                    Behavior on height { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                                    color: pic.w; opacity: index === 1 ? 0.95 : 0.45 } }
                            // the strip moves while you point at it
                            property real slide: cm.hovered ? (c.modelData.wm === "niri" ? -26 : c.modelData.wm === "drift" ? -14 : 0) : 0
                            Behavior on slide { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
                        }
                    }
                    HoverHandler { id: cm }
                    Column { x: 164; y: 24; width: parent.width - x - 16; spacing: 5
                        T { kind: "title"; width: parent.width; elide: Text.ElideRight; text: c.modelData.name; font.pixelSize: 18; font.weight: Font.DemiBold; color: c.ink }
                        T { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight; font.pixelSize: 12; color: c.now ? c.ink : M3.inkDim; opacity: c.now ? 0.8 : 1
                            text: page.says[c.modelData.wm] || (c.modelData.comment || I18n.t("A desktop of its own")) } }
                    Row {
                        x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 18; spacing: 8
                        Rectangle { visible: c.now; height: 36; width: nt.implicitWidth + 44; radius: M3.sq ? 0 : M3.rk * 18; color: Qt.rgba(c.ink.r, c.ink.g, c.ink.b, 0.14)
                            Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; radius: 4; color: c.ink }
                            T { id: nt; x: 30; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("You are here"); font.pixelSize: 13; font.weight: Font.Medium; color: c.ink } }
                        Btn { visible: !c.now && page.data_.can; primary: true; sym: "logout"; icon: "\uf08b"; text: page.sure === c.modelData.id ? I18n.t("Log out now?") : I18n.t("Go there"); onClicked: page.go(c.modelData) }
                        Btn { visible: page.data_.can && !c.modelData.next; sym: "event_repeat"; icon: "\uf017"; text: I18n.t("Next time"); onClicked: page.next(c.modelData) }
                        T { visible: c.modelData.next && page.data_.can; height: 40; verticalAlignment: Text.AlignVCenter; text: I18n.t("Comes at the next login"); font.pixelSize: 12; color: c.now ? c.ink : M3.inkDim }
                    }
                }
            }
        }
        T { visible: page.loaded && !page.data_.can; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim
            text: page.data_.dm === "" ? I18n.t("There is no login screen here that can be told. Log out and start the other one from the console.") : I18n.t("Your login screen (%1) does not say which one comes next. Log out and choose it there.", page.data_.dm) }

        SectionTitle { visible: page.data_.get.length > 0; text: I18n.t("One more"); sym: "add_circle"; sub: I18n.t("The shell with the same bar, colors, keys and settings, on the other window manager") }
        Repeater {
            model: page.data_.get
            SettingRow {
                id: gr
                required property string modelData
                label: page.names[modelData] || modelData; sym: ({ niri: "view_column", mango: "dashboard", sway: "splitscreen_right", drift: "pan_zoom" })[modelData] || "grid_view"; icon: "\uf0db"; reserved: 190
                desc: page.says[modelData] || ""
                Btn { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("Set it up"); sym: "download"; icon: "\uf019"
                    onClicked: { Quickshell.execDetached([page.bin, "get", gr.modelData]); page.ctl.status = I18n.t("It goes on in a terminal. What you have stays") } }
            }
        }
    }
}
