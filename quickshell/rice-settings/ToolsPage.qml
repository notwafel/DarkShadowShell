import Quickshell
import Quickshell.Io
import QtQuick

// V10, Settings > Tools: what comes out at the edge of the screen (rice-tools), the board and the auto clicker.
Item {
    id: page
    property var ctl: Prefs.win
    readonly property string b: Quickshell.env("HOME") + "/.local/bin/"
    property var c: ({ edge: true, side: "right", wait: 220, order: [], all: [], paper: "glass", grid: "off" })
    Process { id: g; command: [page.b + "rice-tools", "state"]; running: true; stdout: StdioCollector { onStreamFinished: { try { page.c = JSON.parse(text) } catch (e) { } } } }
    function put(k, v) { const n = Object.assign({}, c); n[k] = v; c = n; Quickshell.execDetached([b + "rice-tools", "set", k, v === true ? "on" : v === false ? "off" : Array.isArray(v) ? v.join(",") : String(v)]) }
    readonly property var defs: ({ calc: ["calculate", "Calculator", "Type or click; percent, powers, sin and cos"], convert: ["swap_vert", "Converter", "Length, weight, temperature, data and more"], notes: ["sticky_note_2", "Notes", "Kept by themselves while you type"],
        timer: ["timer", "Timer", "A timer that rings, and a stopwatch"], draw: ["draw", "Sketch", "A small sheet for a quick drawing"], system: ["monitoring", "System", "Processor, memory, graphics card, network"], clicker: ["ads_click", "Auto clicker", "Clicks for you, as fast and as often as you say"] })
    PageScroll {
        anchors.fill: parent
        Rectangle {
            width: parent.width; height: 150; radius: M3.sq ? 0 : M3.rk * M3.rXL; color: M3.primaryContainer; clip: true
            Row { anchors.right: parent.right; anchors.rightMargin: 26; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Repeater { model: page.c.order.slice(0, 5)
                    Item { required property var modelData; required property int index; width: 64; height: 64; visible: page.width > 700; Blob { anchors.fill: parent; kind: ["cookie", "sun", "clover", "flower", "circle"][parent.index]; color: M3.primary } Icon { anchors.centerIn: parent; name: page.defs[parent.modelData][0]; glyph: "\uf0ad"; size: 26; color: M3.inkPrimary }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Quickshell.execDetached([page.b + "rice-tools", "open", parent.modelData]) } } } }
            Column { x: 26; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                T { kind: "title"; text: I18n.t("Tools at the edge"); font.pixelSize: 24; font.weight: Font.Bold; color: M3.inkPrimaryC }
                Row { spacing: 8
                    Btn { text: I18n.t("Open"); sym: "open_in_new"; primary: true; onClicked: Quickshell.execDetached([page.b + "rice-tools", "open"]) }
                    Btn { text: I18n.t("Draw on the screen"); sym: "ink_pen"; onClicked: Quickshell.execDetached([page.b + "rice-tools", "board"]) } } }
        }
        SectionTitle { text: I18n.t("How they come"); sub: I18n.t("Super + Shift + A opens them too.") }
        ToggleRow { sym: "swipe_left"; label: I18n.t("Touching the edge"); desc: I18n.t("Rest the pointer on the edge of the screen (not over a game in full screen)"); checked: page.c.edge; onToggled: function(v) { page.put("edge", v) } }
        SegRow { sym: "dock_to_left"; label: I18n.t("Which edge"); options: [{ label: I18n.t("Left"), value: "left" }, { label: I18n.t("Right"), value: "right" }]; current: page.c.side; onChosen: function(v) { page.put("side", v) } }
        SliderRow { label: I18n.t("How long you rest there"); from: 0; to: 1000; step: 20; unit: " ms"; value: page.c.wait; onCommitted: function(v) { page.put("wait", Math.round(v)) } }
        SectionTitle { text: I18n.t("Which ones"); sub: I18n.t("The arrows change the order.") }
        Repeater {
            model: page.c.order.concat((page.c.all || []).filter(function(t) { return page.c.order.indexOf(t) < 0 }))
            delegate: SettingRow {
                id: tr
                required property var modelData
                readonly property int at: page.c.order.indexOf(modelData)
                readonly property bool on: at >= 0
                sym: page.defs[modelData] ? page.defs[modelData][0] : "build"; lit: on; label: I18n.t(page.defs[modelData] ? page.defs[modelData][1] : modelData); desc: I18n.t(page.defs[modelData] ? page.defs[modelData][2] : ""); reserved: 170
                function shift(d) { const l = page.c.order.slice(), j = at + d; if (j < 0 || j >= l.length) return; const x = l[at]; l[at] = l[j]; l[j] = x; page.put("order", l) }
                Row { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    Repeater { model: [["keyboard_arrow_up", -1], ["keyboard_arrow_down", 1]]
                        Rectangle { required property var modelData; visible: tr.on; width: 36; height: 36; radius: M3.sq ? 0 : M3.rk * 18; color: am.containsMouse ? M3.surfaceHighest : "transparent"; Icon { anchors.centerIn: parent; name: parent.modelData[0]; glyph: "\uf078"; size: 20; color: M3.inkDim } MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tr.shift(parent.modelData[1]) } } }
                    Tog { anchors.verticalCenter: parent.verticalCenter; checked: tr.on; onToggled: function(v) { const l = v ? page.c.order.concat([tr.modelData]) : page.c.order.filter(function(x) { return x !== tr.modelData }); if (l.length) page.put("order", l) } } }
            }
        }
        SectionTitle { text: I18n.t("The board"); sub: I18n.t("Super + Shift + D: draw over everything you have open.") }
        SegRow { sym: "layers"; label: I18n.t("You draw on"); options: [{ label: I18n.t("Your apps"), value: "glass" }, { label: I18n.t("Dark paper"), value: "dark" }, { label: I18n.t("White paper"), value: "light" }]; current: page.c.paper; onChosen: function(v) { page.put("paper", v) } }
        SegRow { sym: "grid_4x4"; label: I18n.t("Grid"); desc: I18n.t("Lines and shapes catch on it; it is not in the saved picture of your apps"); options: [{ label: I18n.t("None"), value: "off" }, { label: I18n.t("Dots"), value: "dots" }, { label: I18n.t("Lines"), value: "lines" }]; current: page.c.grid; onChosen: function(v) { page.put("grid", v) } }
        SectionTitle { text: I18n.t("Auto clicker"); sub: I18n.t("Super + Shift + K starts and stops it. Online games often ban accounts for it.") }
        SettingRow { sym: "ads_click"; label: I18n.t("Speed, button, how often, where"); desc: I18n.t("All of it is in the tool itself"); reserved: 130
            Btn { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("Open"); sym: "open_in_new"; onClicked: Quickshell.execDetached([page.b + "rice-tools", "open", "clicker"]) } }
    }
}
