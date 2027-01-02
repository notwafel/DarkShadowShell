import Quickshell
import Quickshell.Io
import QtQuick

FocusScope {
    id: choice
    anchors.fill: parent
    z: 110
    visible: opened
    property bool opened: false
    property Item previousFocus: null
    function open() {
        if (opened) return
        previousFocus = Window.window ? Window.window.activeFocusItem : null
        opened = true
        forceActiveFocus()
    }
    function close() {
        opened = false
        previewTimeout.stop()
        checking = false
        preview.running = false
        if (previousFocus) previousFocus.forceActiveFocus()
        previousFocus = null
    }
    Keys.onEscapePressed: if (!save.running) close()
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: function(event) { event.accepted = true } }
    Rectangle { anchors.fill: parent; color: "#66000000" }
    readonly property string tool: Quickshell.env("HOME") + "/.local/bin/rice-region"
    property string code: ""
    property var plan: ({ moves: [], blocked: [] })
    property string error: ""
    property bool checking: false
    signal applied(string language)
    signal failed(string message)

    function pick(language) {
        if (preview.running || save.running || opened) return
        code = language
        plan = { moves: [], blocked: [] }
        error = ""
        open()
        if (code !== "") {
            checking = true
            preview.running = true
            previewTimeout.restart()
        }
    }

    function apply(rename) {
        if (save.running) return
        previewTimeout.stop()
        checking = false
        preview.running = false
        error = ""
        save.rename = rename
        save.running = true
    }

    Process {
        id: preview
        command: [choice.tool, "dirs-plan", choice.code]
        stdout: StdioCollector { id: previewResult }
        onExited: function(status) {
            if (!choice.checking) return
            previewTimeout.stop()
            choice.checking = false
            try { choice.plan = JSON.parse(previewResult.text) } catch (e) { status = 1 }
            if (status !== 0) choice.error = I18n.t("The folder names could not be checked.")
        }
    }

    Timer {
        id: previewTimeout
        interval: 12000
        onTriggered: {
            choice.checking = false
            preview.running = false
            choice.error = I18n.t("The folder names could not be checked.")
        }
    }

    Process {
        id: save
        property bool rename: false
        command: [choice.tool, "set", "lang", choice.code].concat(rename ? [JSON.stringify(choice.plan.moves)] : [])
        stderr: StdioCollector { id: saveError }
        onExited: function(status) {
            if (status === 0) {
                Prefs.lang = choice.code || "en"
                choice.close()
                choice.applied(choice.code)
            } else {
                choice.error = saveError.text.trim() || I18n.t("Could not save the language.")
                choice.failed(choice.error)
                choice.open()
            }
        }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(540, parent.width - 40)
        height: content.implicitHeight + 44
        radius: M3.sq ? 0 : M3.rk * 24
        color: M3.surfaceC
        Column {
            id: content
            x: 22; y: 22; width: parent.width - 44
            spacing: 12
            T { width: parent.width; kind: "title"; text: I18n.t("Language") + " · " + (choice.code ? I18n.nameOf(choice.code) : I18n.t("System")) }
            T {
                visible: choice.plan.moves.length > 0
                width: parent.width; wrapMode: Text.WordWrap
                text: I18n.t("The session language changes either way. Renaming also updates the standard folder locations and keeps old paths working.")
            }
            T {
                visible: choice.plan.moves.length > 0
                width: parent.width; wrapMode: Text.WordWrap; textFormat: Text.PlainText
                text: choice.plan.moves.map(folder => folder.from + "  →  " + folder.to).join("\n")
            }
            T {
                visible: choice.plan.blocked.length > 0
                width: parent.width; wrapMode: Text.WordWrap; textFormat: Text.PlainText
                text: I18n.t("Skipped because the destination exists: %1", choice.plan.blocked.map(folder => folder.to).join(", "))
            }
            T { visible: choice.checking; text: I18n.t("Checking folder names…") }
            T { visible: choice.error !== ""; width: parent.width; wrapMode: Text.WordWrap; textFormat: Text.PlainText; text: choice.error }
            Flow {
                width: parent.width; spacing: 8
                Btn { text: I18n.t("Cancel"); variant: "text"; enabled: !save.running; onClicked: choice.close() }
                Btn { text: I18n.t(choice.plan.moves.length > 0 ? "Keep folder names" : "Apply language"); variant: "tonal"; enabled: !save.running; onClicked: choice.apply(false) }
                Btn { text: I18n.t("Rename folders"); primary: true; enabled: !save.running && !choice.checking && choice.plan.moves.length > 0; onClicked: choice.apply(true) }
            }
        }
    }
}
