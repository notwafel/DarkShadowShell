import Quickshell
import Quickshell.Io
import QtQuick

// Settings > Widgets > Terminal: what runs in one of the terminals on the desktop. The programs you have, your own commands, your shell.
Column {
    id: tp
    property var page: null
    property string wid: "term"
    property string name: ""
    readonly property string cmd: page ? page.wv(wid, "cmd", "fastfetch") : ""
    readonly property var favs: page && page.ctl.dst.termFavs ? page.ctl.dst.termFavs : []
    property var known: []
    spacing: 8
    Process { command: [Quickshell.env("HOME") + "/.local/bin/rice-termw", "list"]; running: tp.visible; stdout: StdioCollector { onStreamFinished: { try { tp.known = JSON.parse(text) } catch (e) { } } } }
    function use(c) { page.ctl.dwset(wid, "cmd", c) }
    component Pick: Rectangle {
        id: pk
        property string c: ""
        property string label: ""
        property bool own: false
        property bool have: true
        readonly property bool on: tp.cmd === c
        width: pt.implicitWidth + (own ? 56 : 32); height: 38; radius: M3.sq ? 0 : M3.rk * (on ? 12 : 19); color: on ? M3.primary : (pm.containsMouse ? M3.surfaceHighest : M3.surfaceHigh); opacity: have ? 1 : 0.45
        Behavior on radius { NumberAnimation { duration: 240; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
        T { id: pt; x: 16; anchors.verticalCenter: parent.verticalCenter; text: pk.label; font.pixelSize: 13; color: pk.on ? M3.inkPrimary : M3.ink }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: { if (!pk.have) { tp.page.ctl.status = I18n.t("Install %1 first", pk.label); return } Sfx.play("select"); tp.use(pk.c) } }
        Item { visible: pk.own; anchors.right: parent.right; width: 34; height: parent.height
            Icon { anchors.centerIn: parent; name: "close"; glyph: "\uf00d"; size: 15; color: pk.on ? M3.inkPrimary : M3.inkDim }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tp.page.ctl.termFav(false, pk.c) } }
    }
    SectionTitle { sym: "terminal"; text: tp.name; sub: I18n.t("What runs in it. Click it on the desktop to type in it") }
    Flow {
        width: parent.width; spacing: 8
        Pick { c: ""; label: I18n.t("Your shell") }
        Repeater { model: tp.known.filter(function(k) { return k.have }).concat(tp.known.filter(function(k) { return !k.have })); Pick { required property var modelData; c: modelData.cmd; label: modelData.n; have: modelData.have } }
        Repeater { model: tp.favs; Pick { required property string modelData; c: modelData; label: modelData; own: true } }
    }
    Row {
        width: parent.width; spacing: 10
        Field { id: own; width: parent.width - add.width - 10; placeholder: I18n.t("A command of your own, for example: watch -n1 sensors"); onAccepted: add.go() }
        Pill { id: add; anchors.verticalCenter: parent.verticalCenter; label: I18n.t("Add"); onClicked: go()
            function go() { const c = own.text.trim(); if (c === "") return; tp.page.ctl.termFav(true, c); tp.use(c); own.text = "" } }
    }
    SegRow { label: I18n.t("Window"); options: [{ label: I18n.t("Title bar"), value: "window" }, { label: I18n.t("Tab"), value: "tab" }, { label: I18n.t("Plain"), value: "plain" }, { label: I18n.t("Old screen"), value: "retro" }]; current: tp.page ? tp.page.wv(tp.wid, "frame", "window") : "window"; onChosen: function(v) { tp.page.ctl.dwset(tp.wid, "frame", v) } }
    SegRow { label: I18n.t("Colors"); options: [{ label: I18n.t("Of your terminal"), value: "kitty" }, { label: I18n.t("Of the shell"), value: "shell" }]; current: tp.page ? tp.page.wv(tp.wid, "tint", "kitty") : "kitty"; onChosen: function(v) { tp.page.ctl.dwset(tp.wid, "tint", v) } }
    SliderRow { label: I18n.t("Text size"); from: 8; to: 24; step: 1; unit: " px"; dflt: 13; value: tp.page ? tp.page.wv(tp.wid, "px", 13) : 13; onCommitted: function(v) { tp.page.ctl.dwset(tp.wid, "px", Math.round(v)) } }
}
