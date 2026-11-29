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
        property string picked: ""
        onExited: function(code) {
            if (code !== 0) { getProc.running = true; return }
            if (page.ctl) page.ctl.status = I18n.t("%1 is the default now", setProc.picked)
        }
    }
    // the choice shows at once; the helper writes it for the whole system (all the kinds of that one category)
    function pick(c, id) {
        const n = page.cats.slice()
        for (let i = 0; i < n.length; i++) {
            if (n[i].key !== c.key) continue
            n[i] = Object.assign({}, n[i], { default: id, apps: n[i].apps.map(function(a) {
                return Object.assign({}, a, { default: a.id === id })
            }) })
        }
        page.cats = n
        const a = (c.apps || []).filter(function(x) { return x.id === id })
        setProc.picked = a.length > 0 ? a[0].name : id
        setProc.command = ["bash", "-c", "\"$1\" defapps set \"$2\" \"$3\"", "_", page.helper, id, (c.mimes || [c.mime]).join(",")]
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
            delegate: Rectangle {
                id: cat
                required property var modelData
                width: parent ? parent.width : 400
                height: body.implicitHeight + 28
                radius: M3.sq ? 0 : (M3.rL)
                color: M3.surfaceC

                Column {
                    id: body
                    x: 16; y: 14
                    width: parent.width - 32
                    spacing: 10

                    Row {
                        width: parent.width
                        spacing: 12
                        Rectangle {
                            width: 38; height: 38
                            radius: M3.sq ? 0 : (12 * M3.shapeK)
                            color: M3.surfaceHighest
                            anchors.verticalCenter: parent.verticalCenter
                            Icon { anchors.centerIn: parent; name: cat.modelData.icon; size: 20; color: M3.inkDim }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 50 - 26
                            spacing: 1
                            T { kind: "title"; text: I18n.t(cat.modelData.name); font.pixelSize: 16; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideRight }
                            T { kind: "reading"; color: M3.inkDim; font.pixelSize: 12; width: parent.width; elide: Text.ElideRight
                                text: page.chosen(cat.modelData) !== "" ? I18n.t("Opens with %1", page.chosen(cat.modelData)) : I18n.t("Nothing is set: pick the app you want") }
                        }
                        Icon { visible: page.chosen(cat.modelData) !== ""; name: "check_circle"; size: 18; color: M3.primary; anchors.verticalCenter: parent.verticalCenter }
                    }

                    Flow {
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: cat.modelData.apps
                            delegate: Rectangle {
                                id: chip
                                required property var modelData
                                readonly property bool on: modelData.id === cat.modelData.default
                                width: chipRow.implicitWidth + 24
                                height: 34
                                radius: M3.sq ? 0 : (17)
                                color: chip.on ? M3.primaryContainer : (chipHover.hovered ? M3.surfaceHighest : M3.surfaceHigh)
                                border.width: chip.on ? 0 : 1
                                border.color: M3.outlineVariant
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Row {
                                    id: chipRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Icon { visible: chip.on; name: "check"; size: 14; color: M3.inkPrimaryC; anchors.verticalCenter: parent.verticalCenter }
                                    T { text: chip.modelData.name; font.pixelSize: 12; font.weight: chip.on ? Font.Medium : Font.Normal
                                        color: chip.on ? M3.inkPrimaryC : M3.ink; anchors.verticalCenter: parent.verticalCenter }
                                }
                                HoverHandler { id: chipHover }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: page.pick(cat.modelData, chip.modelData.id) }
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
