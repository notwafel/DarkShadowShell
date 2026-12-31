import Quickshell
import Quickshell.Io
import QtQuick

// V10, Settings > Modes: one click for how you use the computer right now (rice-modes). Your modes stand on top; the one you
// touch is opened below: its name, sign and shape, what it does, and when it starts by itself.
Item {
    id: page
    property var ctl: Prefs.win
    property var st: ({ auto: true, modes: [], on: "", by: "" })
    property string sel: ""
    readonly property var m: st.modes.find(function(x) { return x.key === sel }) || null
    readonly property var stock: ({ work: "Work", game: "Game", movie: "Movie", night: "Night" })
    function nameOf(x) { return stock[x.key] === x.name ? I18n.t(x.name) : x.name }
    function bin(a) { return [Quickshell.env("HOME") + "/.local/bin/rice-modes"].concat(a) }
    Process {
        id: get
        command: page.bin(["state"]); running: true
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); page.st = j; if (!j.modes.some(function(x) { return x.key === page.sel })) page.sel = j.on || (j.modes[0] || { key: "" }).key } catch (e) { } } }
    }
    FileView { path: Quickshell.env("HOME") + "/.config/rice/mode-now.json"; watchChanges: true; printErrors: false; onFileChanged: { reload(); get.running = true } }
    // one change after another: every write is a whole mode
    property var queue: []
    Process { id: put
        stdout: StdioCollector { onStreamFinished: { const k = text.trim(); if (k !== "" && put.fresh) page.sel = k } }
        property bool fresh: false
        onExited: page.next() }
    function next() { if (put.running) return; if (queue.length === 0) { get.running = true; return } const q = queue[0]; queue = queue.slice(1); put.fresh = q[0] === "put" && q[1].indexOf("\"key\"") < 0; put.command = bin(q); put.running = true }
    function tell(a) { queue = queue.concat([a]); next() }
    function change(f) {
        if (!m) return
        const n = JSON.parse(JSON.stringify(st)), x = n.modes.find(function(y) { return y.key === page.sel })
        f(x); st = n
        // the last change of the same mode counts: what is still waiting for it is not needed
        queue = queue.filter(function(q) { return !(q[0] === "put" && q[1].indexOf("\"key\":\"" + page.sel + "\"") >= 0) })
        tell(["put", JSON.stringify(x)])
    }
    function act(k, v) { change(function(x) { if (v === undefined || v === false) delete x.acts[k]; else x.acts[k] = v }) }
    function flip(k) { const was = st.on === k; const n = JSON.parse(JSON.stringify(st)); n.on = was ? "" : k; st = n; tell(was ? ["off"] : ["on", k]) }

    property var themes: []
    Process { command: [Quickshell.env("HOME") + "/.local/bin/rice-theme", "list"]; running: true
        stdout: StdioCollector { onStreamFinished: { try { page.themes = JSON.parse(text).themes } catch (e) { } } } }
    property var wins: []
    Process { id: winP; command: [Quickshell.env("HOME") + "/.local/bin/rice-rules", "windows"]; running: true
        stdout: StdioCollector { onStreamFinished: { try { const s = {}; page.wins = JSON.parse(text).map(function(w) { return w.cls }).filter(function(c) { if (!c || s[c]) return false; s[c] = true; return true }) } catch (e) { } } } }

    readonly property var icons: ["work", "sports_esports", "movie", "bedtime", "school", "code", "music_note", "headphones", "brush", "photo_camera", "videocam", "podcasts", "menu_book", "coffee", "home", "flight", "fitness_center", "self_improvement", "groups", "celebration", "bolt", "eco", "rocket_launch", "star"]
    readonly property var shapes: ["cookie", "sun", "clover", "flower", "circle", "square", "pill"]
    readonly property var acts: [
        ["dnd", "Do Not Disturb", "No pop-ups; they wait in the control center", "do_not_disturb_on"], ["gaming", "Gaming mode", "Effects off for speed (Settings > Gaming hub says which)", "sports_esports"],
        ["awake", "Screen stays on", "No lock and no sleep while it is on", "coffee"], ["nightlight", "Night light", "Warmer colors, easier on the eyes", "nightlight"],
        ["bar_hide", "Bar hides", "It comes back when you touch its edge", "toolbar"], ["dock_hide", "No dock", "", "dock_to_bottom"],
        ["widgets_hide", "Widgets rest", "Only the wallpaper on the desktop", "widgets"], ["quiet", "No interface sounds", "", "volume_off"]]

    component Pick: Rectangle {
        id: pk
        property string text: ""
        property bool on: false
        signal clicked()
        width: pt.implicitWidth + 28; height: 36; radius: M3.sq ? 0 : on ? 12 : 18
        color: on ? M3.primary : pm.containsMouse ? M3.surfaceHighest : M3.surfaceHigh
        Behavior on radius { NumberAnimation { duration: 200 } }
        Behavior on color { ColorAnimation { duration: 160 } }
        T { id: pt; anchors.centerIn: parent; text: pk.text; font.pixelSize: 13; color: pk.on ? M3.inkPrimary : M3.ink }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pk.clicked() }
    }
    component Clock: Field { property string key: ""; width: 96; placeholder: "22:00"
                        readonly property string is: page.m ? page.m.auto[key] || "" : ""
                        onIsChanged: text = is
                        Component.onCompleted: text = is
                        function ok(s) { return /^([01]?\d|2[0-3]):[0-5]\d$/.test(s) }
                        onAccepted: { const v = text.trim(); if (v === "" || ok(v)) page.change(function(x) { x.auto[key] = v }); else page.ctl.status = I18n.t("A time looks like 22:30") } }
    component Card: Rectangle { width: parent ? parent.width : 0; radius: M3.sq ? 0 : M3.rL; color: M3.card }

    PageScroll {
        anchors.fill: parent

        // ---------- your modes ----------
        Flow {
            id: row
            width: parent.width; spacing: 10
            readonly property int per: Math.max(2, Math.floor((width + 10) / 180))
            readonly property real cell: (width - (per - 1) * 10) / per
            Repeater {
                model: page.st.modes
                delegate: Rectangle {
                    id: c
                    required property var modelData
                    readonly property bool on: page.st.on === modelData.key
                    readonly property bool cur: page.sel === modelData.key
                    width: row.cell; height: 176; radius: M3.sq ? 0 : M3.rXL
                    color: on ? M3.primaryContainer : cm.containsMouse || cur ? M3.cardHi : M3.card
                    border.width: cur ? 2 : 0; border.color: M3.primary
                    Behavior on color { ColorAnimation { duration: 260 } }
                    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.sel = c.modelData.key }
                    Item {
                        width: 84; height: 84; anchors.horizontalCenter: parent.horizontalCenter; y: 16
                        scale: bm.pressed ? 0.92 : bm.containsMouse ? 1.06 : 1
                        Behavior on scale { NumberAnimation { duration: M3.d(260); easing.type: M3.springy } }
                        Blob { anchors.fill: parent; kind: c.modelData.shape; color: c.on ? M3.primary : M3.secondaryContainer
                            RotationAnimation on rotation { running: c.on && page.ctl.visible; from: 0; to: 360; duration: 24000; loops: Animation.Infinite } }
                        Icon { anchors.centerIn: parent; name: c.modelData.icon; glyph: "\uf013"; size: 32; color: c.on ? M3.inkPrimary : M3.inkSecondaryC }
                        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { page.sel = c.modelData.key; page.flip(c.modelData.key) } }
                    }
                    T { x: 10; width: parent.width - 20; y: 110; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: page.nameOf(c.modelData); font.pixelSize: 16; font.weight: Font.DemiBold; color: c.on ? M3.inkPrimaryC : M3.ink }
                    T { x: 10; width: parent.width - 20; y: 136; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; font.pixelSize: 12; color: c.on ? M3.inkPrimaryC : M3.inkDim
                        text: c.on ? (page.st.by === "time" ? I18n.t("On, by the clock") : page.st.by === "app" ? I18n.t("On, an app is open") : I18n.t("On"))
                            : c.modelData.auto.from ? c.modelData.auto.from + " – " + c.modelData.auto.to : c.modelData.auto.apps.length ? c.modelData.auto.apps.join(", ") : I18n.t("Click the shape to start") }
                }
            }
            Rectangle {
                visible: page.st.modes.length < 12
                width: row.cell; height: 176; radius: M3.sq ? 0 : M3.rXL; color: nm.containsMouse ? M3.card : "transparent"; border.width: 2; border.color: M3.outlineVariant
                Column { anchors.centerIn: parent; spacing: 8
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "add"; glyph: "\uf067"; size: 30; color: M3.primary }
                    T { text: I18n.t("Your own mode"); font.pixelSize: 14 } }
                MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: page.tell(["put", JSON.stringify({ name: I18n.t("My mode"), icon: page.icons[4 + page.st.modes.length % 20], shape: page.shapes[page.st.modes.length % 5], acts: {} })]) }
            }
        }
        T { kind: "reading"; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 12; color: M3.inkDim
            text: I18n.t("Super + Shift + M opens them anywhere. When a mode ends, everything goes back to how it was, except what you changed yourself meanwhile.") }

        // ---------- the one you picked ----------
        SectionTitle { visible: page.m !== null; fixed: true; text: page.m ? page.nameOf(page.m) : ""; sub: I18n.t("What it does when it starts.") }
        Card {
            visible: page.m !== null; height: look.implicitHeight + 36
            Column {
                id: look
                x: 18; y: 18; width: parent.width - 36; spacing: 14
                Item { width: parent.width; height: 44
                    Field { id: nameF; width: Math.min(300, parent.width - 200); placeholder: I18n.t("Name")
                        readonly property string is: page.m ? page.nameOf(page.m) : ""
                        onIsChanged: text = is
                        Component.onCompleted: text = is
                        onAccepted: { const v = text.trim(); if (v !== "" && v !== is) page.change(function(x) { x.name = v }) } }
                    Row { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                        Btn { text: page.st.on === page.sel ? I18n.t("End it") : I18n.t("Start"); sym: page.st.on === page.sel ? "stop" : "play_arrow"; primary: true; onClicked: page.flip(page.sel) }
                        Btn { visible: !page.stock[page.sel]; text: I18n.t("Delete"); sym: "delete"; onClicked: page.tell(["delete", page.sel]) } } }
                Flow { width: parent.width; spacing: 6
                    Repeater { model: page.shapes
                        delegate: Rectangle { required property var modelData; readonly property bool on: page.m && page.m.shape === modelData
                            width: 46; height: 46; radius: M3.sq ? 0 : 14; color: on ? M3.primaryContainer : sm.containsMouse ? M3.surfaceHigh : "transparent"
                            Blob { anchors.centerIn: parent; width: 28; height: 28; kind: parent.modelData; keepShape: true; color: parent.on ? M3.primary : M3.inkDim }
                            MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.change(function(x) { x.shape = parent.modelData }) } } } }
                Flow { width: parent.width; spacing: 6
                    Repeater { model: page.icons
                        delegate: Rectangle { required property var modelData; readonly property bool on: page.m && page.m.icon === modelData
                            width: 42; height: 42; radius: M3.sq ? 0 : on ? 14 : 21; color: on ? M3.primary : im.containsMouse ? M3.surfaceHighest : M3.surfaceHigh
                            Behavior on radius { NumberAnimation { duration: 200 } }
                            Icon { anchors.centerIn: parent; name: parent.modelData; glyph: "\uf111"; size: 21; color: parent.on ? M3.inkPrimary : M3.ink }
                            MouseArea { id: im; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.change(function(x) { x.icon = parent.modelData }) } } } }
            }
        }
        Repeater {
            model: page.acts
            delegate: ToggleRow { required property var modelData
                visible: page.m !== null
                sym: modelData[3]; label: I18n.t(modelData[1]); desc: modelData[2] !== "" ? I18n.t(modelData[2]) : ""; checked: page.m !== null && page.m.acts[modelData[0]] === true
                onToggled: function(v) { page.act(modelData[0], v) } }
        }
        SegRow { visible: page.m !== null; sym: "bolt"; label: I18n.t("Power mode"); options: [{ label: I18n.t("As it is"), value: "" }, { label: I18n.t("Saver"), value: "power-saver" }, { label: I18n.t("Balanced"), value: "balanced" }, { label: I18n.t("Performance"), value: "performance" }]
            current: page.m && page.m.acts.power ? page.m.acts.power : ""; onChosen: function(v) { page.act("power", v === "" ? undefined : v) } }
        ToggleRow { visible: page.m !== null; sym: "volume_up"; label: I18n.t("Set the volume"); checked: page.m !== null && page.m.acts.volume !== undefined; onToggled: function(v) { page.act("volume", v ? 40 : undefined) } }
        SliderRow { visible: page.m !== null && page.m.acts.volume !== undefined; label: I18n.t("Volume"); from: 0; to: 100; step: 5; unit: "%"; value: page.m && page.m.acts.volume !== undefined ? page.m.acts.volume : 40; onCommitted: function(v) { page.act("volume", v) } }

        SectionTitle { visible: page.m !== null; text: I18n.t("Its own look"); sub: I18n.t("A theme that comes with the mode. Your look comes back when it ends.") }
        Flow {
            visible: page.m !== null; width: parent.width; spacing: 8
            Pick { text: I18n.t("As it is"); on: page.m !== null && !page.m.acts.look; onClicked: page.act("look", undefined) }
            Repeater { model: page.themes
                delegate: Pick { required property var modelData; text: modelData.name; on: page.m !== null && page.m.acts.look === modelData.key; onClicked: page.act("look", modelData.key) } }
        }

        // ---------- by itself ----------
        SectionTitle { text: I18n.t("By itself"); sub: I18n.t("A mode can start at a time of day, or while an app is open.") }
        ToggleRow { sym: "schedule"; label: I18n.t("Modes may start by themselves"); desc: I18n.t("A mode you started by hand is never changed"); checked: page.st.auto === true
            onToggled: function(v) { const n = JSON.parse(JSON.stringify(page.st)); n.auto = v; page.st = n; page.tell(["auto", v ? "on" : "off"]) } }
        Card {
            visible: page.m !== null && page.st.auto === true; height: au.implicitHeight + 36
            Column {
                id: au
                x: 18; y: 18; width: parent.width - 36; spacing: 14
                T { text: I18n.t("At a time of day"); font.pixelSize: 14; font.weight: Font.Medium }
                Row { spacing: 10
                    Clock { id: cf; key: "from" }
                    T { anchors.verticalCenter: parent.verticalCenter; text: "–"; color: M3.inkDim }
                    Clock { id: ct; key: "to" }
                    Btn { anchors.verticalCenter: parent.verticalCenter; text: I18n.t("Save"); sym: "check"; onClicked: { const a = cf.text.trim(), b = ct.text.trim(); if ((a === "" && b === "") || (cf.ok(a) && ct.ok(b))) page.change(function(x) { x.auto.from = a; x.auto.to = b }); else page.ctl.status = I18n.t("A time looks like 22:30") } }
                    Btn { visible: page.m !== null && page.m.auto.from !== ""; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("No time"); sym: "close"; onClicked: page.change(function(x) { x.auto.from = ""; x.auto.to = "" }) }
                }
                Flow { width: parent.width; spacing: 6
                    Repeater { model: 7
                        delegate: Pick { required property int index; text: I18n.loc.standaloneDayName((index + 1) % 7, Locale.ShortFormat)
                            on: page.m !== null && (page.m.auto.days.length === 0 || page.m.auto.days.indexOf(index) >= 0)
                            onClicked: page.change(function(x) { let d = x.auto.days.length ? x.auto.days : [0, 1, 2, 3, 4, 5, 6]; d = d.indexOf(index) >= 0 ? d.filter(function(y) { return y !== index }) : d.concat([index]); x.auto.days = d.length === 7 ? [] : d }) } } }
                Rectangle { width: parent.width; height: 1; color: M3.outlineVariant }
                T { text: I18n.t("While an app is open"); font.pixelSize: 14; font.weight: Font.Medium }
                Flow { width: parent.width; spacing: 8
                    Repeater { model: page.m ? page.m.auto.apps : []
                        delegate: Pick { required property var modelData; on: true; text: modelData + "  ×"; onClicked: page.change(function(x) { x.auto.apps = x.auto.apps.filter(function(a) { return a !== modelData }) }) } }
                    Repeater { model: page.wins.filter(function(w) { return !page.m || page.m.auto.apps.indexOf(w) < 0 }).slice(0, 10)
                        delegate: Pick { required property var modelData; text: "+ " + modelData; onClicked: page.change(function(x) { x.auto.apps = x.auto.apps.concat([modelData]) }) } } }
                Field { width: Math.min(380, parent.width); placeholder: I18n.t("The name of an app, for example mpv"); onAccepted: { const v = text.trim(); if (v !== "") { page.change(function(x) { if (x.auto.apps.indexOf(v) < 0) x.auto.apps = x.auto.apps.concat([v]) }); text = "" } } }
            }
        }
    }
}
