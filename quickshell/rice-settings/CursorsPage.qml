import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: page
    property var ctl: Prefs.win
    property var cs: ({ theme: "", size: 24, themes: [] })
    property string pick: ""          // theme shown in the preview (hovered or current)

    readonly property var current: {
        const id = pick.length > 0 ? pick : cs.theme
        const l = cs.themes || []
        for (let i = 0; i < l.length; i++) if (l[i].id === id) return l[i]
        return l.length > 0 ? l[0] : null
    }
    function img(t, role) { return t && t.preview && t.preview[role] ? "file://" + t.preview[role] : "" }
    function apply(id) {
        const n = Object.assign({}, cs); n.theme = id; cs = n
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-cursor\" set \"$1\"", "_", id])
        page.ctl.status = I18n.t("Cursor: ") + id.replace(/-/g, " ")
    }

    Process {
        id: stateProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-cursor\" state"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { page.cs = JSON.parse(text) } catch (e) { } } }
    }

    PageScroll {
        anchors.fill: parent

        SectionTitle { text: I18n.t("Size") }
        SliderRow {
            label: I18n.t("Cursor size")
            desc: I18n.t("24 is normal, bigger is easier to see")
            from: 16; to: 64; step: 2; unit: " px"
            value: page.cs.size || 24
            onCommitted: function(x) {
                const n = Object.assign({}, page.cs); n.size = Math.round(x); page.cs = n
                Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-cursor\" size \"$1\"", "_", String(Math.round(x))])
                page.ctl.status = I18n.t("Cursor size ") + Math.round(x)
            }
        }

        SectionTitle { text: I18n.t("Themes"); sub: I18n.t("Hover to preview, click to use. Applies to ") + Wmk.name + I18n.t(" and all apps.") }
        Flow {
            id: grid
            width: parent.width
            spacing: 10
            Repeater {
                model: page.cs.themes || []
                delegate: Rectangle {
                    readonly property bool on: page.cs.theme === modelData.id
                    width: (grid.width - 20) / 3
                    height: 92
                    radius: M3.sq ? 0 : M3.rk * (14)
                    color: tm.containsMouse ? M3.cardHi : M3.card
                    border.width: on ? 2 : 1
                    border.color: on ? M3.primary : (tm.containsMouse ? M3.outline : M3.surfaceHighest)
                    Behavior on border.color { ColorAnimation { duration: 140 } }
                    Row {
                        x: 14; y: 14
                        spacing: 10
                        Image { width: 26; height: 26; fillMode: Image.PreserveAspectFit; source: page.img(modelData, "default") }
                        Image { width: 26; height: 26; fillMode: Image.PreserveAspectFit; source: page.img(modelData, "pointer") }
                        Image { width: 26; height: 26; fillMode: Image.PreserveAspectFit; source: page.img(modelData, "text") }
                    }
                    Rectangle {
                        visible: modelData.kind === "hyprcursor" || modelData.kind === "both"
                        anchors.right: parent.right; anchors.rightMargin: on ? 34 : 10
                        y: 10
                        width: hb.implicitWidth + 12; height: 18; radius: M3.sq ? 0 : M3.rk * (9)
                        color: M3.veil(0.08)
                        T { id: hb; anchors.centerIn: parent; text: I18n.t("Hyprcursor"); font.pixelSize: 9; color: M3.inkDim }
                    }
                    T {
                        x: 14
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 14
                        width: parent.width - 40
                        text: modelData.name
                        font.pixelSize: 12
                        font.bold: on
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        visible: on
                        anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10
                        width: 18; height: 18; radius: M3.sq ? 0 : M3.rk * (9)
                        color: M3.primary
                        T { anchors.centerIn: parent; text: "✓"; font.pixelSize: 11; font.bold: true; color: M3.inkPrimary }
                    }
                    MouseArea {
                        id: tm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: page.pick = modelData.id
                        onExited: if (page.pick === modelData.id) page.pick = ""
                        onClicked: page.apply(modelData.id)
                    }
                }
            }
        }
        T {
            visible: !(page.cs.themes && page.cs.themes.length > 0)
            width: parent.width
            text: I18n.t("No cursor themes found. Install Bibata: bibata-cursor-theme-bin (Arch, AUR) or bibata-cursors (NixOS).")
            color: "#e0a050"
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }
    }
}
