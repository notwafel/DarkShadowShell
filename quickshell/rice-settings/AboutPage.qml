import Quickshell
import Quickshell.Io
import QtQuick

// Settings > About: the version of DarkShadow's Shell, updates, this computer and what it is made with.
Item {
    id: page
    property var ctl: Prefs.win
    // V9.2.7: this file is several pages (Settings > About and what is under it): the window says which part it wants, and only
    // that one is made
    property string part: "about"
    component Part: Loader { property string of: ""; active: page.part === of; visible: active; width: parent ? parent.width : 0 }
    property bool reported: false

    // V9.2.0: what this computer is comes from rice-about, once the page stands (starting programs while it slides in made it
    // stutter), and what was read before is there at once
    property var info: Prefs.about
    Timer { interval: 450; running: true; onTriggered: infoProc.running = true }
    Process {
        id: infoProc
        command: [Quickshell.env("HOME") + "/.local/bin/rice-about"]
        stdout: StdioCollector { onStreamFinished: { try { Prefs.about = JSON.parse(text) } catch (e) { } } }
    }
    property string upd: ""
    Process {
        id: updProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-update\" check 2>&1 | tail -1"]
        stdout: StdioCollector { onStreamFinished: { page.upd = text.trim() || "Up to date"; page.ctl.status = page.upd } }
    }
    function open(url) { Quickshell.execDetached(["xdg-open", url]) }

    PageScroll {
        anchors.fill: parent

        Part { of: "about"; sourceComponent: Component { FoldColumn { foldId: "about-" + page.part
                // ---------- who we are ----------
                Rectangle {
                    width: parent.width
                    height: Math.max(200, about.implicitHeight + 36)
                    radius: M3.sq ? 0 : M3.rk * (M3.rXL)
                    color: M3.primaryContainer
                    clip: true
                    RollShapes { running: page.visible; from: 0.36 }
                    AtomLogo { x: 18; anchors.verticalCenter: parent.verticalCenter; size: 190; running: page.visible }
                    Column {
                        id: about
                        x: 212; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 212 - 24
                        spacing: 6
                        T { kind: "title"; text: "DarkShadowShell Reimagined"; font.pixelSize: 28; font.weight: Font.Medium; color: M3.inkPrimaryC }
                        Row {
                            spacing: 8
                            Rectangle { width: vt.implicitWidth + 20; height: 26; radius: M3.sq ? 0 : M3.rk * (13); color: M3.primary
                                T { id: vt; anchors.centerIn: parent; text: "V" + (page.info.version || "?"); font.pixelSize: 12; font.bold: true; color: M3.inkPrimary } }
                            Rectangle { width: lt.implicitWidth + 20; height: 26; radius: M3.sq ? 0 : M3.rk * (13); color: M3.alpha(M3.ink, 0.1)
                                T { id: lt; anchors.centerIn: parent; text: I18n.t("MIT license"); font.pixelSize: 12; color: M3.inkPrimaryC } }
                        }
                        T { kind: "reading"; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 12; color: M3.inkPrimaryC
                            text: I18n.t("A desktop for Hyprland, niri, MangoWM, sway and DriftWM with its own bar with a dynamic island, launcher, dock, widgets and this Settings app. Made by shadow.") }
                        Flow {
                            width: parent.width
                            spacing: 8
                            topPadding: 4
                            Btn { text: I18n.t("Update Center"); sym: "system_update_alt"; icon: "\uf021"; primary: true; onClicked: page.ctl.page = 35 }
                            Btn { text: I18n.t("GitHub"); sym: "code"; icon: ""; onClicked: page.open("https://github.com/shadowww-dev/DarkShadowShell") }
                            Btn { text: I18n.t("Website"); sym: "language"; icon: ""; onClicked: page.open("https://darkshadowshell.shadowww-dev.workers.dev") }
                            Btn { text: "Discord"; sym: "forum"; icon: ""; onClicked: page.open("https://discord.gg/S3Ss9s99r") }
                        }
                    }
                }

                // ---------- this computer ----------
                SectionTitle { text: I18n.t("This computer"); sub: I18n.t("What DarkShadowShell Reimagined runs on.") }
                Grid {
                    id: grid
                    width: parent.width
                    columns: width > 640 ? 2 : 1
                    columnSpacing: 10
                    rowSpacing: 10
                    Repeater {
                        model: [
                            { k: "os", n: "System", g: "" }, { k: "kernel", n: "Kernel", g: "" },
                            { k: "hypr", n: "", g: "" }, { k: "qs", n: "Quickshell", g: "" },
                            { k: "cpu", n: "Processor", g: "" }, { k: "gpu", n: "Graphics", g: "" },
                            { k: "mem", n: "Memory", g: String.fromCodePoint(0xF035B) }, { k: "up", n: "Up for", g: "" }
                        ]
                        delegate: Rectangle {
                            width: (grid.width - (grid.columns - 1) * 10) / grid.columns
                            height: 64
                            radius: M3.sq ? 0 : M3.rk * (M3.rM)
                            color: M3.card
                            Rectangle {
                                x: 14; anchors.verticalCenter: parent.verticalCenter
                                width: 38; height: 38; radius: M3.sq ? 0 : M3.rk * (19); color: M3.secondaryContainer
                                T { kind: "icon"; anchors.centerIn: parent; text: modelData.g; font.pixelSize: 15; color: M3.inkSecondaryC }
                            }
                            Column {
                                x: 64; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 64 - 14
                                spacing: 2
                                T { text: modelData.n === "" ? (page.info.wm || "Hyprland") : I18n.t(modelData.n); font.pixelSize: 11; color: M3.inkDim }
                                T { text: page.info[modelData.k] || "—"; font.pixelSize: 14; font.weight: Font.Medium; width: parent.width; elide: Text.ElideRight }
                            }
                        }
                    }
                }
        } } }
        Part { of: "report"; sourceComponent: Component { FoldColumn { foldId: "about-" + page.part
                // ---------- V5.03: report a problem ----------
                T { kind: "reading"; width: parent.width; leftPadding: 6; rightPadding: 6; bottomPadding: 4; wrapMode: Text.WordWrap; font.pixelSize: 13; color: M3.inkDim; text: I18n.t("Something broke? One click writes a report (your system, the shell's settings, the last lines of its logs), puts it on the clipboard and opens a new issue on GitHub: paste it there and say what happened. Your home folder, user name and computer name are left out.") }
                Rectangle {
                    width: parent.width
                    height: 76
                    radius: M3.sq ? 0 : M3.rk * (M3.rM)
                    color: M3.card
                    Item { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44
                        Blob { anchors.fill: parent; kind: Prefs.accentShape; color: M3.secondaryContainer }
                        Icon { anchors.centerIn: parent; name: "bug_report"; glyph: ""; size: 20; color: M3.inkSecondaryC } }
                    Column {
                        x: 72; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 72 - repRow.width - 28
                        spacing: 2
                        T { text: I18n.t("Report a problem"); font.pixelSize: 14; font.weight: Font.Medium }
                        T { text: page.reported ? I18n.t("The report is on your clipboard: paste it into the issue") : I18n.t("Nothing is sent by itself: you see it and paste it"); font.pixelSize: 11; color: page.reported ? M3.primary : M3.inkDim
                            width: parent.width; elide: Text.ElideRight }
                    }
                    Row {
                        id: repRow
                        anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Btn { anchors.verticalCenter: parent.verticalCenter; text: I18n.t("See it"); sym: "description"; icon: ""; variant: "text"
                            onClicked: Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-report\" >/dev/null 2>&1; xdg-open \"$HOME/.cache/rice/report.md\""]) }
                        Btn { anchors.verticalCenter: parent.verticalCenter; primary: true; text: I18n.t("Report"); sym: "bug_report"; icon: ""
                            onClicked: { page.reported = true; Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-report\" --open"]) } }
                    }
                }
        } } }
    }
}
