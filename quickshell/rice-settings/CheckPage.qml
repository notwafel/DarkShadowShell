import Quickshell
import Quickshell.Io
import QtQuick

// Settings > System > System check (V9.2.6; rice-check): it looks at the desktop and the computer, one after another, says what it
// found in plain words, and puts right what it can. It only looks until you press a button.
Item {
    id: page
    property var ctl: Prefs.win
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rice-check"
    property var items: []
    property int upTo: 0                      // how many of them show already: they come in one by one
    property bool busy: lookP.running || upTo < items.length
    readonly property var bad: items.filter(i => i.state === "bad")
    readonly property var warn: items.filter(i => i.state === "warn")
    readonly property var need: bad.concat(warn)
    function look() { if (lookP.running) return; items = []; upTo = 0; lookP.running = true }
    Component.onCompleted: look()
    Process { id: lookP; command: [page.bin, "json"]
        stdout: StdioCollector { onStreamFinished: { try { page.items = JSON.parse(text).items } catch (e) { page.items = [] } } } }
    Timer { interval: 70; repeat: true; running: page.visible && page.upTo < page.items.length; onTriggered: page.upTo++ }
    Process { id: fixP; onExited: { page.ctl.status = I18n.t("Done. Looking again in a moment"); again.restart() } }
    Timer { id: again; interval: 3500; onTriggered: page.look() }
    function fix(i) { if (fixP.running) return; fixP.command = [bin, "fix", i.fix]; fixP.running = true }
    function tone(s) { return s === "bad" ? M3.error : s === "warn" ? M3.tertiary : M3.primary }
    // the texts come in English; the parts that change (a name, a number) stay as they are
    function say(t) {
        const d = I18n.t(t)
        if (d !== t) return d
        const m = String(t).match(/-?\d+(?:[.,:]\d+)*\.?/g) || []
        if (m.length === 0) return t
        let i = 0
        const k = String(t).replace(/-?\d+(?:[.,:]\d+)*\.?/g, "#"), v = I18n.t(k)
        return v === k ? t : v.replace(/#/g, function() { return m[i++] || "" })
    }

    PageScroll {
        anchors.fill: parent

        // ---------- how it stands ----------
        Rectangle {
            width: parent.width; height: 176; radius: M3.sq ? 0 : M3.rk * M3.rXL; color: M3.card; clip: true
            Item {
                id: dial
                x: 28; anchors.verticalCenter: parent.verticalCenter; width: 120; height: 120
                readonly property real part: page.items.length > 0 ? page.upTo / page.items.length : 0
                Blob { anchors.fill: parent; kind: page.busy ? "cookie" : page.bad.length ? "burst" : page.warn.length ? "clover8" : "flower"
                    color: page.busy ? M3.secondaryContainer : page.tone(page.bad.length ? "bad" : page.warn.length ? "warn" : "ok")
                    Behavior on color { ColorAnimation { duration: 400 } }
                    RotationAnimation on rotation { from: 0; to: 360; duration: page.busy ? 5000 : 60000; loops: Animation.Infinite; running: page.visible && (page.busy || Prefs.moves) } }
                T { visible: page.busy; anchors.centerIn: parent; text: Math.round(dial.part * 100) + "%"; font.pixelSize: 26; font.weight: Font.Bold; color: M3.inkSecondaryC }
                Icon { visible: !page.busy; anchors.centerIn: parent; name: page.bad.length ? "healing" : page.warn.length ? "priority_high" : "check"; glyph: "\uf00c"; size: 50; color: M3.surface }
                scale: page.busy ? 0.92 : 1; Behavior on scale { NumberAnimation { duration: 500; easing.type: Easing.OutBack } }
            }
            Column {
                x: 176; width: parent.width - x - 24; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                T { kind: "title"; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 24; font.weight: Font.DemiBold
                    text: page.busy ? I18n.t("Looking ...") : page.need.length === 0 ? I18n.t("Everything is all right") : page.bad.length > 0 ? I18n.t("Something needs you") : I18n.t("Nearly everything is all right") }
                T { width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim
                    text: page.busy ? (page.items[page.upTo] ? I18n.t(page.items[page.upTo].name) : I18n.t("The desktop and the computer")) : I18n.t("%1 things looked at, %2 to put right. Nothing leaves this computer.", page.items.length, page.need.length) }
                Item { width: 1; height: 4 }
                Btn { text: I18n.t("Look again"); sym: "refresh"; icon: "\uf021"; enabled: !page.busy; opacity: enabled ? 1 : 0.5; onClicked: page.look() }
            }
        }

        component Line: SettingRow {
            id: li
            required property var modelData
            required property int index
            readonly property bool here: page.items.indexOf(modelData) < page.upTo
            visible: here
            label: I18n.t(modelData.name); desc: page.say(modelData.text)
            sym: ({ ok: "check_circle", warn: "error", bad: "cancel" })[modelData.state]; icon: "\uf05a"; lit: modelData.state !== "ok"
            reserved: modelData.fix !== "" ? 200 : 0
            property real go: 0
            onHereChanged: if (here) inA.restart()
            Component.onCompleted: if (here) go = 1
            NumberAnimation { id: inA; target: li; property: "go"; from: 0; to: 1; duration: M3.d(380); easing.type: Easing.OutCubic }
            opacity: go; transform: Translate { x: (1 - li.go) * 24 }
            Rectangle { x: 0; width: 4; height: parent.height - 24; anchors.verticalCenter: parent.verticalCenter; radius: 2; color: page.tone(li.modelData.state); visible: li.modelData.state !== "ok" }
            Btn { visible: li.modelData.fix !== ""; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; primary: li.modelData.state === "bad"
                text: I18n.t(li.modelData.label); sym: "build"; icon: "\uf0ad"; onClicked: page.fix(li.modelData) }
        }

        SectionTitle { visible: !page.busy && page.need.length > 0; text: I18n.t("To put right"); sym: "build"; sub: I18n.t("What needs your password opens in a terminal and shows every command") }
        Repeater { model: page.busy ? [] : page.need; Line { } }

        SectionTitle { visible: page.items.some(i => i.group === "desk"); text: I18n.t("The desktop"); sym: "desktop_windows"; sub: I18n.t("The shell and what it needs") }
        Repeater { model: page.items.filter(i => i.group === "desk" && (page.busy || i.state === "ok")); Line { } }
        SectionTitle { visible: page.items.some(i => i.group === "pc"); text: I18n.t("The computer"); sym: "computer"; sub: I18n.t("Under the shell") }
        Repeater { model: page.items.filter(i => i.group === "pc" && (page.busy || i.state === "ok")); Line { } }
    }
}
