import Quickshell
import Quickshell.Io
import QtQuick

// Settings > Applications > Default apps: which app opens a link, a folder, a song, a picture ...
// v7.55: laid out like macOS's default-apps list - one calm row per kind (icon, what it is, the app that opens it
// and a chevron); tapping a row opens the list of apps to choose from. The list and the choice are xdg-mime's own,
// so it is the same answer every other app sees.
Item {
    id: page
    property var ctl
    property var cats: []
    property bool ready: false
    property int openIdx: -1          // the row whose app list is open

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
        page.openIdx = -1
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

        // one rounded card, a row per kind, a hairline between them (the macOS list)
        Column {
            width: parent.width
            spacing: 0

            Repeater {
                model: page.cats
                delegate: Column {
                    id: cat
                    required property var modelData
                    required property int index
                    width: parent.width
                    spacing: 0

                    Rectangle {
                        width: parent.width
                        height: 64
                        topLeftRadius: M3.sq ? 0 : (index === 0 ? M3.rL : 0)
                        topRightRadius: topLeftRadius
                        bottomLeftRadius: M3.sq ? 0 : (index === page.cats.length - 1 && page.openIdx !== index ? M3.rL : 0)
                        bottomRightRadius: bottomLeftRadius
                        color: catHover.hovered ? M3.surfaceHighest : M3.surfaceC
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 14
                            spacing: 14
                            Rectangle {
                                width: 38; height: 38; radius: M3.sq ? 0 : (10)
                                color: M3.surfaceHighest
                                anchors.verticalCenter: parent.verticalCenter
                                Icon { anchors.centerIn: parent; name: cat.modelData.icon; size: 20; color: M3.primary }
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 38 - 14 - current.implicitWidth - 14 - 16 - 14
                                spacing: 2
                                T { kind: "title"; text: I18n.t(cat.modelData.name); font.pixelSize: 15; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideRight }
                                T { kind: "reading"; color: M3.inkDim; font.pixelSize: 12; width: parent.width; elide: Text.ElideRight
                                    text: page.chosen(cat.modelData) !== "" ? I18n.t("Opens with %1", page.chosen(cat.modelData)) : I18n.t("Nothing is set: pick the app you want") }
                            }
                            Row {
                                id: current
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6
                                T { anchors.verticalCenter: parent.verticalCenter; text: page.chosen(cat.modelData) !== "" ? page.chosen(cat.modelData) : I18n.t("Choose"); font.pixelSize: 13
                                    color: page.chosen(cat.modelData) !== "" ? M3.ink : M3.primary; elide: Text.ElideRight; width: Math.min(implicitWidth, 220) }
                                Icon { anchors.verticalCenter: parent.verticalCenter; name: page.openIdx === cat.index ? "expand_less" : "expand_more"; size: 18; color: M3.inkDim }
                            }
                        }
                        HoverHandler { id: catHover }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: page.openIdx = page.openIdx === cat.index ? -1 : cat.index }
                    }

                    // the apps to choose from, shown when the row is open
                    Rectangle {
                        width: parent.width
                        visible: page.openIdx === cat.index
                        height: visible ? appList.implicitHeight + 16 : 0
                        bottomLeftRadius: M3.sq ? 0 : (index === page.cats.length - 1 ? M3.rL : 0)
                        bottomRightRadius: bottomLeftRadius
                        color: M3.surfaceHigh
                        clip: true
                        Column {
                            id: appList
                            x: 16; y: 8
                            width: parent.width - 32
                            spacing: 2
                            Repeater {
                                model: cat.modelData.apps
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool on: modelData.id === cat.modelData.default
                                    width: appList.width; height: 44
                                    radius: M3.sq ? 0 : (10)
                                    color: on ? M3.primaryContainer : (appHover.hovered ? M3.surfaceHighest : "transparent")
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left; anchors.leftMargin: 12
                                        spacing: 10
                                        Icon { visible: modelData.id === cat.modelData.default; anchors.verticalCenter: parent.verticalCenter; name: "check"; size: 16; color: M3.inkPrimaryC }
                                        T { anchors.verticalCenter: parent.verticalCenter; text: modelData.name; font.pixelSize: 13; font.weight: on ? Font.Medium : Font.Normal
                                            color: on ? M3.inkPrimaryC : M3.ink }
                                    }
                                    HoverHandler { id: appHover }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: page.pick(cat.modelData, modelData.id) }
                                }
                            }
                            T { visible: (cat.modelData.apps || []).length === 0; width: parent.width; wrapMode: Text.WordWrap
                                text: I18n.t("No installed app says it opens this. Install one (a browser for links, a text editor for text) and it appears here.") }
                        }
                    }

                    // the hairline between rows
                    Rectangle {
                        width: parent.width; height: 1
                        visible: index < page.cats.length - 1 && page.openIdx !== index && page.openIdx !== index + 1
                        color: M3.outlineVariant
                    }
                }
            }
        }
    }
}
