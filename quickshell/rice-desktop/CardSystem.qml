import Quickshell
import Quickshell.Io
import QtQuick

// V8.10: the System card of the bar: the processor big in your shape with the rest in rings around it, two minutes of
// graphs, and what works the most (a click on the cross ends it, after a second click).
Item {
    id: sy
    property var bp: null
    StatsHold { on: !!sy.bp && sy.bp.open && sy.visible && !Look.locked; gpu: true }
    readonly property var st: Stats.st
    readonly property var ph: [now.implicitHeight, graphs.implicitHeight, procs.implicitHeight]
    implicitHeight: ph[bp ? bp.tab : 0] || 240
    readonly property var topProcess: procs.list[0] || null
    function gb(v) { return bp.gb(v) }
    function speed(b) { b = b || 0; return b >= 1048576 ? (b / 1048576).toFixed(1) + " MB/s" : Math.round(b / 1024) + " kB/s" }
    function upText(sec) { const s = Number(sec) || 0, d = Math.floor(s / 86400), h = Math.floor(s / 3600) % 24, m = Math.floor(s / 60) % 60; return (d > 0 ? d + " d " : "") + (d > 0 || h > 0 ? h + " h " : "") + m + " min" }
    readonly property var tiles: [
        { n: "RAM", icon: "memory_alt", v: st.ram || 0, d: gb(st.ramu) + "/" + gb(st.ramt) + " GB" },
        Stats.haveGpu ? { n: "GPU", icon: "developer_board", v: st.gpu || 0, d: st.gtemp ? st.gtemp + "°C" : "" }
                      : { n: "Swap", icon: "swap_horiz", v: st.swap || 0, d: st.swapt ? gb(st.swapu) + "/" + gb(st.swapt) + " GB" : Tr.t("Off") },
        { n: Tr.t("Disk"), icon: "hard_drive", v: st.disk || 0, d: Math.round(st.disku || 0) + "/" + Math.round(st.diskt || 0) + " GB" },
        { n: Tr.t("Heat"), icon: "device_thermostat", v: st.temp || 0, d: st.temp ? st.temp + "°C" : "--" }
    ]

    CardPage {
        id: now
        bp: sy.bp; nth: 0
        implicitHeight: 236; height: implicitHeight
        Item {
            id: big
            width: 150; height: 150; x: 2; y: 4
            Blob { anchors.fill: parent; kind: Look.shape; color: sy.bp.cont
                // it turns faster when the processor is busy
                SlowSpin { turn: 360; period: Math.round(60000 - 480 * Math.min(100, sy.st.cpu || 0)); running: sy.bp.open && now.on } }
            Column { anchors.centerIn: parent; spacing: -4
                Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 1
                    property real shown: sy.st.cpu || 0
                    Behavior on shown { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
                    id: cpuRow
                    Text { text: Math.round(cpuRow.shown); color: sy.bp.inkCont; font.family: Fonts.numbers; font.pixelSize: 46; font.weight: Font.Bold }
                    Text { y: 10; text: "%"; color: sy.bp.inkCont; opacity: 0.7; font.family: Fonts.numbers; font.pixelSize: 18; font.weight: Font.DemiBold } }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "CPU"; color: sy.bp.inkCont; opacity: 0.75; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold } }
        }
        Grid {
            x: big.x + big.width + 14; y: 0; columns: 2; spacing: 8
            readonly property real cw: (parent.width - x - spacing) / 2
            Repeater {
                model: 4                  // fixed: the tiles stay, only their numbers move
                delegate: Rectangle {
                    id: ti
                    required property int index
                    readonly property var md: sy.tiles[index]
                    width: parent.cw; height: 75; radius: Look.sq ? 0 : 22; color: sy.bp.chip
                    property real use: Math.max(0, Math.min(100, md.v)) / 100
                    Behavior on use { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
                    Item { x: 9; y: 9; width: 34; height: 34
                        WavyArc { anchors.fill: parent; value: ti.use; thick: 3; wavy: false; color: ti.md.v >= 90 ? Look.bad : sy.bp.acc; track: sy.bp.pal ? sy.bp.pal.track : "gray" }
                        MIcon { anchors.centerIn: parent; size: 15; name: ti.md.icon; glyph: ""; color: sy.bp.fg } }
                    Text { anchors.right: parent.right; anchors.rightMargin: 11; y: 13; text: index === 3 ? (ti.md.v > 0 ? ti.md.v + "°" : "--") : ti.md.v + "%"; color: sy.bp.fg; font.family: Fonts.numbers; font.pixelSize: 16; font.weight: Font.Bold }
                    Text { x: 11; y: 50; width: parent.width - 14; elide: Text.ElideRight; text: ti.md.n + (index !== 3 && ti.md.d !== "" ? "  " + ti.md.d : ""); color: sy.bp.dim; font.family: Fonts.main; font.pixelSize: 10 }
                }
            }
        }
        Row {
            y: 172; spacing: 8
            Repeater {
                model: 3
                delegate: Rectangle {
                    required property int index
                    readonly property var md: [["schedule", Tr.t("Up for"), sy.upText(sy.st.up)], ["south", Tr.t("Down"), sy.speed(sy.st.rx)], ["north", Tr.t("Up"), sy.speed(sy.st.tx)]][index]
                    width: (now.width - 16) / 3; height: 58; radius: Look.sq ? 0 : 20; color: sy.bp.chip
                    MIcon { x: 11; y: 11; size: 15; name: md[0]; glyph: ""; color: sy.bp.acc }
                    Text { x: 31; y: 10; text: md[1]; color: sy.bp.dim; font.family: Fonts.main; font.pixelSize: 11 }
                    Text { x: 11; y: 31; width: parent.width - 18; elide: Text.ElideRight; text: md[2]; color: sy.bp.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold }
                }
            }
        }
    }
    CardPage {
        id: graphs
        bp: sy.bp; nth: 1
        readonly property var list: [["CPU", "cpu", "%"], ["RAM", "ram", "%"]].concat(Stats.haveGpu ? [["GPU", "gpu", "%"]] : [[Tr.t("Heat"), "temp", "°"]])
        implicitHeight: 3 * 92 - 8; height: implicitHeight
        Column { width: parent.width; spacing: 8
            Repeater {
                model: 3
                delegate: Rectangle {
                    required property int index
                    readonly property var md: graphs.list[index]
                    width: parent.width; height: 84; radius: Look.sq ? 0 : 22; color: sy.bp.chip
                    clip: true
                    Text { x: 16; y: 11; text: md[0]; color: sy.bp.dim; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold }
                    Text { x: 16; y: 29; text: (sy.st[md[1]] || 0) + md[2]; color: sy.bp.fg; font.family: Fonts.numbers; font.pixelSize: 25; font.weight: Font.Bold }
                    Sparkline { x: 96; y: 14; width: parent.width - 112; height: parent.height - 28; values: Stats.hist[md[1]] || []; color: (sy.st[md[1]] || 0) >= 90 ? Look.bad : sy.bp.acc }
                }
            }
        }
    }
    CardPage {
        id: procs
        bp: sy.bp; nth: 2
        property var list: []
        property int sure: 0
        implicitHeight: 6 * 46 - 6; height: implicitHeight
        Timer { interval: 2500; repeat: true; triggeredOnStart: true; running: procs.on && sy.bp.open; onTriggered: if (!ps.running) ps.running = true }
        Timer { id: calm; interval: 2500; onTriggered: procs.sure = 0 }
        Process {
            id: ps
            // the same program in many processes (a browser) is one row
            command: ["bash", "-c", "ps -eo pid=,pcpu=,rss=,comm= --sort=-pcpu | awk '{n=$4; for(i=5;i<=NF;i++) n=n\" \"$i; if(n==\"ps\"||n==\"awk\") next; if(!(n in c)){o[++k]=n; p[n]=$1} c[n]+=$2; m[n]+=$3} END {for(i=1;i<=k;i++) printf \"%s\\t%.1f\\t%d\\t%s\\n\", p[o[i]], c[o[i]], m[o[i]], o[i]}' | sort -t$'\\t' -k2 -rn | head -6; nproc"]
            stdout: StdioCollector { onStreamFinished: {
                const l = text.trim().split("\n"), cores = Math.max(1, Number(l.pop()) || 1)
                procs.list = l.map(function(x) { const f = x.split("\t"); return { pid: Number(f[0]), cpu: Number(f[1]) / cores, mb: Number(f[2]) / 1024, n: f[3] || "?" } })
            } }
        }
        Repeater {
            model: 6
            delegate: Rectangle {
                id: pr
                required property int index
                readonly property var md: procs.list[index] || null
                visible: md !== null
                y: index * 46; width: procs.width; height: 40; radius: Look.sq ? 0 : 20; color: sy.bp.chip; clip: true
                // how much of the processor, as the row filling up
                Rectangle { height: parent.height; radius: parent.radius; color: sy.bp.acc; opacity: 0.2; width: Math.max(parent.height, parent.width * Math.min(1, (pr.md ? pr.md.cpu : 0) / 100)); Behavior on width { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } } }
                Text { x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 190; elide: Text.ElideRight; text: pr.md ? pr.md.n : ""; color: sy.bp.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold }
                Text { anchors.right: cpuT.left; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: pr.md ? (pr.md.mb >= 1024 ? (pr.md.mb / 1024).toFixed(1) + " GB" : Math.round(pr.md.mb) + " MB") : ""; color: sy.bp.dim; font.family: Fonts.main; font.pixelSize: 11 }
                Text { id: cpuT; anchors.right: kill.left; anchors.rightMargin: 8; width: 44; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter; text: pr.md ? (pr.md.cpu >= 10 ? Math.round(pr.md.cpu) : pr.md.cpu.toFixed(1)) + "%" : ""; color: sy.bp.fg; font.family: Fonts.numbers; font.pixelSize: 12; font.weight: Font.DemiBold }
                Rectangle { id: kill; readonly property bool hot: pr.md && procs.sure === pr.md.pid
                    anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: 28; height: 28; radius: Look.sq ? 0 : 14
                    color: hot ? Look.bad : (km.containsMouse ? sy.bp.cont : "transparent")
                    MIcon { anchors.centerIn: parent; size: 15; name: kill.hot ? "check" : "close"; glyph: ""; color: kill.hot ? "#3b0a0a" : sy.bp.dim }
                    MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { const p = pr.md.pid; if (procs.sure !== p) { procs.sure = p; calm.restart(); return } procs.sure = 0; Quickshell.execDetached(["kill", String(p)]) } } }
            }
        }
    }
}
