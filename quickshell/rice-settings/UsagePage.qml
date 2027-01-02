import Quickshell
import Quickshell.Io
import QtQuick

// Settings > System > Screen time (V9.1.6): the last seven days, the hours of the day you pick, every app with its time and,
// if you want one, a limit. The shell counts (Usage.qml of rice-desktop); rice-usage reads the days and keeps the limits.
Item {
    id: page
    property var ctl: Prefs.win
    property var st: ({ on: false, limits: ({}), days: [] })
    property bool loaded: false
    property int sel: 6
    property bool sure: false
    property bool all: false
    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rice-usage"
    readonly property var days: st.days || []
    readonly property var day: days[sel] || ({ total: 0, hours: [], apps: [], wd: 0, day: "" })
    readonly property int most: Math.max(3600, days.reduce(function(a, d) { return Math.max(a, d.total) }, 0))
    readonly property int used: days.filter(function(d) { return d.total > 0 }).length
    readonly property int avg: used > 0 ? days.reduce(function(a, d) { return a + d.total }, 0) / used : 0
    readonly property var steps: [0, 15, 30, 45, 60, 90, 120, 150, 180, 240, 300, 360]

    Process { id: readP; command: [page.bin, "state", "7"]
        stdout: StdioCollector { onStreamFinished: { try { page.st = JSON.parse(text); page.loaded = true } catch (e) { } } } }
    Timer { interval: 15000; repeat: true; triggeredOnStart: true; running: page.visible; onTriggered: if (!readP.running) readP.running = true }
    Process { id: doP; onExited: { if (!readP.running) readP.running = true } }
    function run(a) { doP.running = false; doP.command = [bin].concat(a); doP.running = true }

    function dur(s) { const m = Math.floor(s / 60); return m < 60 ? (m < 1 && s >= 1 ? "< 1" : m) + " min" : Math.floor(m / 60) + " h" + (m % 60 ? " " + (m % 60) + " min" : "") }
    readonly property var loc: Qt.locale(I18n.lang === "en" ? "en_US" : I18n.lang.replace("-", "_"))
    function cap(s) { return s.charAt(0).toUpperCase() + s.slice(1) }
    function dayName(d, i) { return i === 6 ? I18n.t("Today") : (i === 5 ? I18n.t("Yesterday") : cap(loc.standaloneDayName(d.wd, Locale.LongFormat))) }
    function nameOf(a) { if (/quickshell/i.test(a)) return "DarkShadowShell"; DesktopEntries.applications.values.length; const e = DesktopEntries.heuristicLookup(a); if (e && e.name) return e.name; const s = a.split(".").pop().replace(/[-_]/g, " "); return cap(s) }
    function iconOf(a) { DesktopEntries.applications.values.length; const e = DesktopEntries.heuristicLookup(/quickshell/i.test(a) ? "darkshadow-settings" : a); return e && e.icon ? e.icon : a }
    function limit(a, up) {
        const now = Number(st.limits[a] || 0)
        let i = 0
        for (let k = 0; k < steps.length; k++) if (steps[k] <= now) i = k
        const v = steps[Math.max(0, Math.min(steps.length - 1, i + (up ? 1 : -1)))]
        const s = JSON.parse(JSON.stringify(st)); if (v) s.limits[a] = v; else delete s.limits[a]
        st = s; run(["limit", a, String(v)])
    }
    Timer { id: calm; interval: 3000; onTriggered: page.sure = false }

    PageScroll {
        anchors.fill: parent

        SectionTitle { text: I18n.t("Screen time"); sym: "timelapse"
            sub: I18n.t("How long you use each app. Only the names of the apps and the time are kept, on this computer.") }
        ToggleRow {
            label: I18n.t("Count the time in apps")
            desc: I18n.t("Not while the screen is locked or nobody is here")
            checked: page.st.on
            onToggled: function(v) { const s = Object.assign({}, page.st); s.on = v; page.st = s; page.run([v ? "on" : "off"]) }
        }

        // ---------- the week: a column a day, and the hours of the one you pick ----------
        Rectangle {
            visible: page.st.on || page.used > 0
            width: parent.width; height: 332; radius: M3.sq ? 0 : M3.rk * M3.rL; color: M3.card
            Column {
                x: 24; y: 20; spacing: 2
                T { kind: "title"; text: page.dur(page.day.total); font.pixelSize: 34; font.weight: Font.Bold; color: M3.primary }
                T { text: page.day.day !== "" ? page.dayName(page.day, page.sel) : ""; font.pixelSize: 14; color: M3.inkDim }
            }
            Column {
                anchors.right: parent.right; anchors.rightMargin: 24; y: 28; spacing: 2
                T { anchors.right: parent.right; text: page.dur(page.avg); font.pixelSize: 18; font.weight: Font.DemiBold }
                T { anchors.right: parent.right; text: I18n.t("a day on average"); font.pixelSize: 12; color: M3.inkDim }
            }
            Row {
                id: week
                x: 24; y: 92; spacing: 10
                readonly property real cw: (parent.width - 48 - 60) / 7
                Repeater {
                    model: page.days.length
                    delegate: Item {
                        id: dc
                        required property int index
                        readonly property var d: page.days[index]
                        readonly property bool here: page.sel === index
                        width: week.cw; height: 134
                        Rectangle { width: parent.width; height: 108; radius: M3.sq ? 0 : M3.rk * (dc.here ? 18 : 26); color: dm.containsMouse ? M3.surfaceHighest : M3.surfaceHigh; Behavior on radius { NumberAnimation { duration: 260 } } Behavior on color { ColorAnimation { duration: 160 } } }
                        Rectangle {
                            y: 108 - height; width: parent.width; visible: dc.d.total > 0
                            height: Math.max(20, 108 * dc.d.total / page.most); radius: M3.sq ? 0 : M3.rk * Math.min(height / 2, dc.here ? 18 : 26)
                            color: dc.here ? M3.primary : M3.secondaryContainer
                            Behavior on height { NumberAnimation { duration: M3.d(480); easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 200 } } Behavior on radius { NumberAnimation { duration: 260 } }
                        }
                        T { y: 114; anchors.horizontalCenter: parent.horizontalCenter; text: page.cap(page.loc.standaloneDayName(dc.d.wd, Locale.ShortFormat)).replace(".", "").slice(0, 3); font.pixelSize: 12; font.weight: dc.here ? Font.Bold : Font.Medium; color: dc.here ? M3.primary : M3.inkDim }
                        MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); page.sel = dc.index } }
                    }
                }
            }
            Item {
                id: hrs
                x: 24; y: 244; width: parent.width - 48; height: 70
                Repeater {
                    model: 24
                    delegate: Item {
                        required property int index
                        readonly property real v: Math.min(1, ((page.day.hours || [])[index] || 0) / 3600)
                        x: index * hrs.width / 24; width: hrs.width / 24; height: 50
                        Rectangle { x: 3; width: parent.width - 6; height: 50; radius: M3.sq ? 0 : M3.rk * Math.min(9, width / 2); color: M3.surfaceHigh }
                        Rectangle { x: 3; width: parent.width - 6; y: 50 - height; height: 50 * parent.v; visible: parent.v > 0.02; radius: M3.sq ? 0 : M3.rk * Math.min(9, height / 2); color: M3.primary; opacity: 0.8; Behavior on height { NumberAnimation { duration: M3.d(420); easing.type: Easing.OutCubic } } }
                    }
                }
                Repeater { model: [0, 6, 12, 18]; T { required property int modelData; x: modelData * hrs.width / 24 + 3; y: 54; text: modelData + ":00"; font.pixelSize: 11; color: M3.inkDim } }
            }
        }

        // ---------- the apps ----------
        SectionTitle { visible: page.day.apps.length > 0; text: I18n.t("Your apps"); sym: "apps"; sub: I18n.t("Set a limit with + and you get a notification when you reach it. Nothing is closed.") }
        Repeater {
            model: page.day.apps.slice(0, page.all ? 60 : 8)
            delegate: Rectangle {
                id: ar
                required property var modelData
                required property int index
                readonly property string app: modelData[0]
                readonly property int lim: Number(page.st.limits[app] || 0)
                readonly property bool over: lim > 0 && modelData[1] >= lim * 60
                width: parent.width; height: 66; radius: M3.sq ? 0 : M3.rk * M3.rM; color: M3.card
                Image { id: ic; x: 18; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; sourceSize.width: 64; sourceSize.height: 64; asynchronous: true
                    source: { const p = Icons.get(page.iconOf(ar.app), true); return p !== "" ? p : Icons.get("application-x-executable", true) } }
                T { x: 66; y: 13; width: parent.width - x - 330; elide: Text.ElideRight; text: page.nameOf(ar.app); font.pixelSize: 14; font.weight: Font.Medium }
                Rectangle {
                    x: 66; y: 41; width: parent.width - x - 330; height: 8; radius: 4; color: M3.surfaceHigh
                    Rectangle { height: 8; radius: 4; width: Math.max(8, parent.width * Math.min(1, ar.modelData[1] / Math.max(1, ar.lim > 0 ? ar.lim * 60 : page.day.apps[0][1]))); color: ar.over ? M3.error : M3.primary; Behavior on width { NumberAnimation { duration: M3.d(420); easing.type: Easing.OutCubic } } }
                }
                T { anchors.right: lb.left; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; text: page.dur(ar.modelData[1]); font.pixelSize: 14; font.weight: Font.DemiBold; color: ar.over ? M3.error : M3.ink }
                Rectangle {
                    id: lb
                    anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                    width: 172; height: 38; radius: M3.sq ? 0 : M3.rk * 19; color: ar.lim > 0 ? M3.secondaryContainer : M3.surfaceHigh
                    Behavior on color { ColorAnimation { duration: 180 } }
                    T { anchors.centerIn: parent; text: ar.lim > 0 ? page.dur(ar.lim * 60) : I18n.t("No limit"); font.pixelSize: 12; font.weight: Font.Medium; color: ar.lim > 0 ? M3.inkSecondaryC : M3.inkDim }
                    Step { up: false; enabled: ar.lim > 0; opacity: ar.lim > 0 ? 1 : 0.3; onHit: page.limit(ar.app, false) }
                    Step { up: true; anchors.right: parent.right; onHit: page.limit(ar.app, true) }
                }
            }
        }
        Btn { visible: page.day.apps.length > 8; variant: "text"; text: page.all ? I18n.t("Show less") : I18n.t("Show all (%1)", page.day.apps.length); onClicked: page.all = !page.all }
        T { visible: page.loaded && page.st.on && page.day.apps.length === 0; text: page.sel === 6 ? I18n.t("Nothing yet: it counts from now on.") : I18n.t("Nothing was counted on this day."); color: M3.inkDim; font.pixelSize: 13 }

        SettingRow {
            visible: page.used > 0
            label: I18n.t("Forget everything"); desc: I18n.t("Removes all counted days. Your limits stay"); reserved: 180
            Btn { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                variant: page.sure ? "danger" : "tonal"; text: page.sure ? I18n.t("Really?") : I18n.t("Forget")
                onClicked: { if (!page.sure) { page.sure = true; calm.restart(); return } page.sure = false; page.run(["clear"]); if (page.ctl) page.ctl.status = I18n.t("Forgotten") } }
        }
    }

    component Step: Rectangle {
        id: sb
        property bool up: true
        signal hit()
        width: 38; height: 38; radius: M3.sq ? 0 : M3.rk * (sm.pressed ? 11 : 19); color: sm.containsMouse ? M3.surfaceHighest : "transparent"
        Behavior on radius { NumberAnimation { duration: 160 } }
        Icon { anchors.centerIn: parent; name: sb.up ? "add" : "remove"; glyph: sb.up ? "\uf067" : "\uf068"; size: 17; color: M3.ink }
        MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); sb.hit() } }
    }
}
