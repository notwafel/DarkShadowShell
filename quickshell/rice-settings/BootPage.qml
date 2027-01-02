import Quickshell
import Quickshell.Io
import QtQuick

// Settings > Lock & login > Boot animation: what you see while the computer starts (Plymouth, bin/rice-boot). The atom of the shell, planets,
// or your own picture, GIF or video. It says beforehand what it will change, and nothing of another system is ever among it.
Item {
    id: page
    property var ctl: Prefs.win
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rice-boot"
    property var st: ({ style: "atom", why: "", plan: [], themes: [], on: false, drawn: 0, size: 45, file: "" })
    property bool known: false
    property string style: "atom"                  // the one you look at
    property int stamp: 0
    property bool typing: false
    property int letters: 0
    property string said: ""                       // how the last run ended
    property bool bad: false
    property string line: ""
    readonly property bool busy: run.running
    readonly property bool same: st.on === true && st.slow !== true && (st.style || "") === style && !fresh
    property bool fresh: false                     // your own was changed since it was put in
    Process { id: sp; command: [page.bin, "state"]; running: page.visible
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); page.st = j; if (!page.known) { page.known = true; page.style = j.style || "atom" } } catch (e) { } } } }
    function again() { sp.running = false; sp.running = true }
    readonly property var looks: [
        { k: "atom", n: "Atom", d: "The atom of the shell. With an encrypted disk every letter of the password is one more electron" },
        { k: "orbit", n: "Orbit", d: "Three planets round a sun, in your colors" },
        { k: "night", n: "Night", d: "The moon comes up behind the mountains while the computer starts. Every letter of the password is a star" },
        { k: "aurora", n: "Aurora", d: "Northern lights in your colors over a quiet land" },
        { k: "bloom", n: "Bloom", d: "A flower that opens while the computer starts" },
        { k: "morph", n: "Morph", d: "One soft shape turns into the next, as in Material 3" },
        { k: "galaxy", n: "Galaxy", d: "Two arms of stars turn round a bright middle" },
        { k: "drops", n: "Drops", d: "Drops on still water. Every letter of the password is one more" },
        { k: "own", n: "Your own", d: "A picture, a GIF or a short video" }]
    readonly property string shape: looks.some(function(l) { return l.k === page.style }) ? style : "other"

    // putting it in, taking it out: with your password. What it says is kept in ~/.cache/rice/boot/log
    Process { id: run
        stdout: SplitParser { onRead: function(l) { l = l.trim(); if (l === "") return; page.line = l; if (/^(DONE|HAND|STOP )/.test(l)) page.end = l; else if (l.indexOf("WHY ") === 0) page.why = l.slice(4) } }
        onExited: function(code) {
            page.bad = code !== 0
            page.said = page.end.indexOf("STOP ") === 0 ? I18n.t(page.end.slice(5)) + (page.why !== "" ? ":  " + page.why : "") : code !== 0 ? I18n.t("It did not work. Nothing was left half done: ~/.cache/rice/boot/log")
                      : page.end === "HAND" ? I18n.t("It is in. One thing is left for you: add  quiet splash  to the kernel options of your boot loader") : page.off ? I18n.t("Everything is as it was before") : I18n.t("Done. You see it the next time you start the computer")
            if (code === 0) page.fresh = false
            Sfx.play(code === 0 ? "success" : "error"); page.again()
        } }
    property string end: ""
    property bool took: false
    property string why: ""                        // what the program that builds it said itself
    property bool off: false
    function go(a) { end = ""; why = ""; took = false; line = ""; said = ""; off = a[0] === "off"; run.command = [bin].concat(a); run.running = true }
    // your own
    Process { id: ow; property string f: ""; command: [page.bin, "own", f]; stderr: StdioCollector { id: oe }
        onExited: function(code) { if (code !== 0) { page.bad = true; page.said = oe.text.trim() } else { page.said = ""; page.fresh = true; page.stamp++; page.known = false } page.again() } }
    function own(f) { if (f === "") return; ow.f = f.replace(/^file:\/\//, ""); ow.running = true }
    Process { id: sz; property int n: 45; command: ["bash", "-c", "\"$1\" size \"$2\"", "_", page.bin, String(n)]; onExited: { page.fresh = true; page.again() } }
    property var found: []
    Process { running: page.visible && page.style === "own" && page.found.length === 0; command: [page.bin, "find"]; stdout: StdioCollector { onStreamFinished: { try { page.found = JSON.parse(text) } catch (e) { } } } }
    Timer { interval: 420; repeat: true; running: page.typing && Prefs.shown; onTriggered: page.letters = page.letters >= 8 ? 0 : page.letters + 1 }

    PageScroll {
        anchors.fill: parent
        Item {
            width: parent.width; height: big.height + 58
            Item {
                id: big
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width, 720); height: Math.round(width * 9 / 16)
                layer.enabled: true; layer.smooth: true
                layer.effect: ShaderEffect { fragmentShader: Qt.resolvedUrl("round.frag.qsb"); property real r: M3.sq ? 0 : M3.rk * 32; property size size: Qt.size(width, height); property point sc: Qt.point(1, 1) }
                BootMini { anchors.fill: parent; style: page.shape; st: page.st; stamp: page.stamp; live: Prefs.shown && Prefs.moves; asks: page.typing; typed: page.typing ? page.letters : 0 }
            }
            Seg { visible: page.shape !== "other"; anchors.horizontalCenter: parent.horizontalCenter; y: big.height + 12; options: [{ label: I18n.t("Starting"), value: "a" }, { label: I18n.t("Password of the disk"), value: "b" }]; current: page.typing ? "b" : "a"
                onChosen: function(x) { page.letters = 0; page.typing = x === "b" } }
        }

        // ---------- in or not, and what happens ----------
        Rectangle {
            width: parent.width; height: Math.max(96, inf.implicitHeight + 36); radius: M3.sq ? 0 : M3.rk * M3.rXL; color: M3.card
            Blob { id: sig; x: 20; anchors.verticalCenter: parent.verticalCenter; width: 58; height: 58; kind: page.busy ? "flower" : page.st.on ? Prefs.accentShape : "circle"; color: page.st.on || page.busy ? M3.primary : M3.surfaceHighest
                RotationAnimation on rotation { running: page.busy; from: 0; to: 360; duration: 2600; loops: Animation.Infinite; onRunningChanged: if (!running) sig.rotation = 0 }
                Icon { anchors.centerIn: parent; name: page.busy ? "progress_activity" : page.st.on ? "check" : "power_settings_new"; glyph: "\uf011"; size: 26; color: page.st.on || page.busy ? M3.inkPrimary : M3.inkDim } }
            Column {
                id: inf
                x: 96; width: parent.width - 116; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                T { kind: "title"; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 18; font.weight: Font.Medium
                    text: page.busy ? I18n.t("Working. This takes a minute, leave the computer on") : !page.known ? "" : page.st.why === "nixos" ? I18n.t("NixOS: it goes into configuration.nix") : page.st.on ? I18n.t("The boot animation is on") : page.st.why !== "" ? I18n.t("Not on this computer") : I18n.t("Not in yet") }
                T { kind: "dim"; width: parent.width; wrapMode: Text.WordWrap; visible: text !== ""
                    text: page.busy ? page.line : page.said !== "" ? page.said : page.st.why !== "" ? (page.st.why === "nixos" ? (page.st.plan || [""])[0] : I18n.t(page.st.why)) : page.st.slow === true ? I18n.t("Your own animation slows the start of the computer down. Put it in once more: this version loads it bit by bit") : ""
                    color: !page.busy && page.said !== "" && page.bad ? M3.error : M3.inkDim }
                Flow { width: parent.width; spacing: 8; visible: page.known && !page.busy
                    Btn { visible: page.st.why === "" && !page.same && (page.style !== "own" || page.st.drawn > 0); primary: true; sym: "download_done"; text: page.st.on ? I18n.t("Use this one") : I18n.t("Put it in"); onClicked: page.go(["on", page.style]) }
                    Btn { visible: page.st.why === "" && page.same && page.shape !== "other" && page.shape !== "own"; sym: "sync"; text: I18n.t("Update colors"); onClicked: page.go(["on", page.style]) }
                    Btn { visible: page.bad && page.said !== ""; sym: page.took ? "check" : "content_copy"; text: page.took ? I18n.t("Copied. Paste it where you ask for help") : I18n.t("Copy the log")
                        onClicked: { page.took = true; Quickshell.execDetached(["bash", "-c", "wl-copy < ~/.cache/rice/boot/log"]) } }
                    Btn { visible: page.st.on; variant: "text"; sym: "undo"; text: I18n.t("Take it out"); onClicked: page.go(["off"]) }
                }
            }
        }

        SectionTitle { sym: "movie"; text: I18n.t("Style"); sub: { const l = page.looks.filter(function(x) { return x.k === page.style }); return l.length ? I18n.t(l[0].d) : I18n.t("A Plymouth theme that this computer has") } }
        Grid {
            id: gr
            width: parent.width; columns: Math.max(2, Math.floor((width + 18) / 238)); columnSpacing: 18; rowSpacing: 12; topPadding: 6; leftPadding: 4; rightPadding: 4
            Repeater { model: page.looks; StyleTile { required property var modelData; required property int index; width: (gr.width - 8 - (gr.columns - 1) * gr.columnSpacing) / gr.columns; page: page_; look: ({ k: modelData.k, n: modelData.n, scene: false, old: "boot" }); order: index; on: page.style === modelData.k
                onPicked: function(k) { page.style = k } } }
        }

        // ---------- your own ----------
        Column {
            visible: page.style === "own"; width: parent.width; spacing: 10
            SectionTitle { sym: "folder_open"; text: I18n.t("Your own"); sub: I18n.t("A GIF, a video of a few seconds, a picture, or a folder with a Plymouth theme. Click one, drop it here, or write where it is") }
            DropArea { width: parent.width; height: fl.height
                onDropped: function(d) { if (d.hasUrls && d.urls.length) page.own(decodeURIComponent(String(d.urls[0]))) }
                Rectangle { anchors.fill: parent; anchors.margins: -6; radius: M3.sq ? 0 : M3.rk * 24; color: "transparent"; border.width: 2; border.color: M3.primary; visible: parent.containsDrag }
                Flow { id: fl; width: parent.width; spacing: 10
                    Repeater { model: page.found
                        Rectangle { id: fi; required property var modelData; readonly property bool on: page.st.file === modelData.path
                            width: 132; height: 104; radius: M3.sq ? 0 : M3.rk * (on ? 28 : 16); color: "#101114"; clip: true; border.width: on ? 3 : 0; border.color: M3.primary
                            Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                            Image { visible: fi.modelData.kind === "picture" || fi.modelData.kind === "gif"; anchors.fill: parent; anchors.margins: 6; anchors.bottomMargin: 26; fillMode: Image.PreserveAspectFit; asynchronous: true; sourceSize: Qt.size(240, 160); source: visible ? "file://" + fi.modelData.path.split("/").map(encodeURIComponent).join("/") : "" }
                            Icon { visible: fi.modelData.kind === "video" || fi.modelData.kind === "theme"; anchors.centerIn: parent; anchors.verticalCenterOffset: -10; name: fi.modelData.kind === "video" ? "movie" : "folder_special"; glyph: "\uf03d"; size: 34; color: "#cfd3da" }
                            T { x: 8; width: parent.width - 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 7; elide: Text.ElideMiddle; horizontalAlignment: Text.AlignHCenter; text: fi.modelData.name; font.pixelSize: 11; color: "#e6e7ea" }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); page.own(fi.modelData.path) } } } } } }
            Row { width: parent.width; spacing: 10
                Field { id: pf; width: parent.width - pb.width - 10; placeholder: "~/Downloads/logo.gif"; onAccepted: page.own(text.trim()) }
                Pill { id: pb; anchors.verticalCenter: parent.verticalCenter; label: ow.running ? I18n.t("Working...") : I18n.t("Take it"); onClicked: page.own(pf.text.trim()) } }
            SliderRow { visible: page.st.drawn > 0; label: I18n.t("How big"); desc: I18n.t("Of the height of your screen"); from: 10; to: 100; step: 5; unit: " %"; dflt: 45; value: page.st.size || 45; onCommitted: function(v) { sz.n = Math.round(v); sz.running = true } }
        }

        // ---------- the ones Plymouth has ----------
        SectionTitle { visible: (page.st.themes || []).length > 0; sym: "style"; text: I18n.t("Others on this computer"); sub: I18n.t("Plymouth themes from your distribution, or ones you added") }
        Flow { visible: (page.st.themes || []).length > 0; width: parent.width; spacing: 8
            Repeater { model: page.st.themes || []
                Rectangle { id: th; required property string modelData; readonly property bool on: page.style === "theme:" + modelData || page.style === "folder:" + modelData
                    width: tht.implicitWidth + 32; height: 38; radius: M3.sq ? 0 : M3.rk * (on ? 12 : 19); color: on ? M3.primary : (thm.containsMouse ? M3.surfaceHighest : M3.surfaceHigh)
                    Behavior on radius { NumberAnimation { duration: 240; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                    T { id: tht; anchors.centerIn: parent; text: th.modelData; font.pixelSize: 13; color: th.on ? M3.inkPrimary : M3.ink }
                    MouseArea { id: thm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); page.style = "theme:" + th.modelData } } } } }

        // ---------- what it changes ----------
        SectionTitle { visible: page.known && page.st.why === ""; sym: "verified_user"; text: I18n.t("What it changes"); sub: I18n.t("It is tried out in a temporary place first. When that fails, nothing on your boot partition was touched") }
        Rectangle { visible: page.known && page.st.why === ""; width: parent.width; height: pl.implicitHeight + 32; radius: M3.sq ? 0 : M3.rk * M3.rL; color: M3.card
            Column { id: pl; x: 18; y: 16; width: parent.width - 36; spacing: 8
                Repeater { model: page.st.plan || []
                    Row { id: pr; required property string modelData; required property int index; width: pl.width; spacing: 12
                        readonly property bool safe: index === (page.st.plan || []).length - 1
                        Icon { name: pr.safe ? "shield" : "arrow_right_alt"; glyph: "\uf00c"; size: 18; color: pr.safe ? M3.primary : M3.inkDim }
                        T { width: parent.width - 30; wrapMode: Text.WordWrap; font.pixelSize: 13; text: page.words(pr.modelData); font.weight: pr.safe ? Font.DemiBold : Font.Normal } } } } }
        T { visible: page.known && page.st.why === ""; kind: "dim"; width: parent.width; wrapMode: Text.WordWrap; text: I18n.t("Esc while it starts shows the messages. Should it ever be in the way: press e in the boot menu, add  plymouth.enable=0  and start") }
    }
    readonly property var page_: page
    // the plan comes in English, with the names of files in it
    function words(s) {
        const l = [[/^Install: (.*)$/, "Install: %1"], [/^Put the theme into (.*)$/, "Put the theme into %1"], [/^Add plymouth to HOOKS in (.*)$/, "Add plymouth to HOOKS in %1"],
                   [/^Add the hook itself, your Plymouth has none for mkinitcpio: (.*)$/, "Add the hook itself, your Plymouth has none for mkinitcpio: %1"],
                   [/^Build this system's early boot picture again \((.*)\), first in a temporary place$/, "Build this system's early boot picture again (%1), first in a temporary place"],
                   [/^Add "quiet splash" for this system's own kernels \((.*?)\): (.*)$/, "Add \"quiet splash\" for this system's own kernels (%1): %2"]]
        for (const x of l) { const m = x[0].exec(s); if (m) return I18n.t(x[1], m[1], m[2]) }
        return I18n.t(s)
    }
}
