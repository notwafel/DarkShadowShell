import Quickshell
import Quickshell.Io
import QtQuick

// Settings > Applications > Default apps: which app opens a link, a folder, a song, a picture ... like GNOME's
// Default Applications. The list and the choice are xdg-mime's own, so it is the same answer every other app sees.
Item {
    id: page
    property var ctl
    property var cats: []
    property bool ready: false

    readonly property string helper: Quickshell.env("HOME") + "/.local/bin/rice-apps-helper"

    Process {
        id: getProc
        command: ["bash", "-c", "\"$1\" defapps 2>/dev/null", "_", page.helper]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try { page.cats = (JSON.parse(text).cats) || [] } catch (e) { page.cats = [] }
                page.ready = true
            }
        }
    }
    Process {
        id: setProc
        stdout: StdioCollector { onStreamFinished: getProc.running = true }
    }
    function pick(mime, id) {
        setProc.command = ["bash", "-c", "\"$1\" defapps \"$2\" \"$3\"", "_", page.helper, mime, id]
        setProc.running = true
    }
    function chosen(c) {
        const a = (c.apps || []).filter(function(x) { return x.id === c.default })
        return a.length > 0 ? a[0].name : ""
    }

    PageScroll {
        anchors.fill: parent

        SectionTitle { text: I18n.t("Default apps"); sub: I18n.t("Which app opens a link, a folder, a song or a picture. One choice per kind, and every app on the system follows it.") }

        Repeater {
            model: page.cats
            delegate: Item {
                id: cat
                required property var modelData
                width: parent.width
                height: body.implicitHeight + 18
                Column {
                    id: body
                    width: parent.width
                    spacing: 8
                    Row {
                        spacing: 10
                        Icon { name: cat.modelData.icon; size: 20; color: M3.primary; anchors.verticalCenter: parent.verticalCenter }
                        T { kind: "title"; text: I18n.t(cat.modelData.name); font.pixelSize: 16; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                    }
                    T { kind: "reading"; color: M3.inkDim; font.pixelSize: 12; width: parent.width
                        text: page.chosen(cat.modelData) !== "" ? I18n.t("Opens with %1", page.chosen(cat.modelData)) : I18n.t("Nothing is set: pick the app you want") }
                    Flow {
                        width: parent.width
                        spacing: 8
                        Repeater {
                            model: cat.modelData.apps
                            delegate: Btn {
                                required property var modelData
                                text: modelData.name
                                variant: modelData.id === cat.modelData.default ? "filled" : "outlined"
                                onClicked: page.pick(cat.modelData.mime, modelData.id)
                            }
                        }
                    }
                    T { visible: (cat.modelData.apps || []).length === 0; kind: "reading"; color: M3.inkDim; font.pixelSize: 12
                        width: parent.width; wrapMode: Text.WordWrap
                        text: I18n.t("No installed app says it opens this. Install one (a browser for links, a text editor for text) and it appears here.") }
                }
            }
        }
    }
}