import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: page
    property var ctl: Prefs.win
    readonly property var root_: page

    readonly property var widgets: [
        { key: "media", label: I18n.t("Music"), icon: "", desc: I18n.t("Now playing + controls") },
        { key: "resources", label: I18n.t("Resources"), icon: "", desc: I18n.t("CPU, RAM and GPU") },
        { key: "visualizer", label: I18n.t("Visualizer"), icon: "\uf001", desc: I18n.t("See-through, at the bottom") },
        { key: "battery", label: I18n.t("Battery"), icon: "\uf240", desc: I18n.t("Charge and time left") },
        { key: "focus", label: I18n.t("Focus timer"), icon: "\uf017", desc: I18n.t("Work and break timer") },
        { key: "date", label: I18n.t("Date"), icon: "\uf073", desc: I18n.t("Today in a flower or cookie shape") },
        { key: "sky", label: I18n.t("Weather"), icon: "\uf0c2", desc: I18n.t("Now, the wind, the air and the day") },
        { key: "player", label: I18n.t("Player"), icon: "\uf144", desc: I18n.t("Cover, seek line, buttons and lyrics") },
        { key: "storage", label: I18n.t("Storage"), icon: "\uf0a0", desc: I18n.t("Used and free disk space") },
        { key: "trio", label: I18n.t("CPU · GPU · RAM"), icon: "\uf2db", desc: I18n.t("Three small shapes") },
        { key: "forecast", label: I18n.t("Forecast"), icon: "\uf0c2", desc: I18n.t("Now, how it feels and the next hours") },
        { key: "music", label: I18n.t("Music card"), icon: "\uf001", desc: I18n.t("Cover and buttons; opens to the lyrics") },
        { key: "datepill", label: I18n.t("Date & time"), icon: "\uf017", desc: I18n.t("A slim pill with the date and the time") },
        { key: "month", label: I18n.t("Month"), icon: "\uf073", desc: I18n.t("The whole month, today and the holidays") },
        { key: "week", label: I18n.t("Week"), icon: "\uf073", desc: I18n.t("Seven days and the next holiday") },
        { key: "count", label: I18n.t("Countdown"), icon: "\uf252", desc: I18n.t("Days to your date or the next holiday") },
        { key: "photo", label: I18n.t("Photo"), icon: "\uf03e", desc: I18n.t("Your pictures in a soft shape") },
        { key: "world", label: I18n.t("World clock"), icon: "\uf0ac", desc: I18n.t("The time in up to four cities") },
        { key: "net", label: I18n.t("Internet"), icon: "\uf1eb", desc: I18n.t("How fast data comes and goes, drawn") },
        { key: "words", label: I18n.t("Big words"), icon: "\uf001", desc: I18n.t("The line being sung, big on the wallpaper") },
        { key: "solar", label: I18n.t("Solar system"), icon: "\uf185", desc: I18n.t("The planets where they are today") },
        { key: "cradle", label: I18n.t("Newton's cradle"), icon: "\uf0ec", desc: I18n.t("Five balls that click with the seconds") },
        { key: "todo", label: I18n.t("To-do"), icon: "\uf0ae", desc: I18n.t("Your tasks. Click to write, tick them off") },
        { key: "note", label: I18n.t("Note"), icon: "\uf249", desc: I18n.t("Write on the desktop. The same notes as in the Tools") },
        { key: "hello", label: I18n.t("Greeting"), icon: "\uf27a", desc: I18n.t("Good morning, and your name") },
        { key: "day", label: I18n.t("Day"), icon: "\uf252", desc: I18n.t("How much of today is left") },
        { key: "year", label: I18n.t("Year"), icon: "\uf073", desc: I18n.t("Every day of the year, one dot each") },
        { key: "timer", label: I18n.t("Timer"), icon: "\uf017", desc: I18n.t("Minutes that run down, with a sound at the end") },
        { key: "sun", label: I18n.t("Sun"), icon: "\uf185", desc: I18n.t("When it rises and sets, and where it is now") },
        { key: "moon", label: I18n.t("Moon"), icon: "\uf186", desc: I18n.t("How it looks tonight, and the next full moon") },
        { key: "meteo", label: I18n.t("Outside"), icon: "\uf72e", desc: I18n.t("The wind, the humidity, how it feels and the UV") },
        { key: "dials", label: I18n.t("Volume and brightness"), icon: "\uf028", desc: I18n.t("Turn or slide them right on the desktop") },
        { key: "switches", label: I18n.t("Switches"), icon: "\uf205", desc: I18n.t("Wi-Fi, Bluetooth, Do Not Disturb and more") },
        { key: "apps", label: I18n.t("Apps"), icon: "\uf00a", desc: I18n.t("The apps of your dock, on the desktop") },
        { key: "art", label: I18n.t("Shapes"), icon: "\uf53f", desc: I18n.t("Shapes in your colors that move slowly") },
        { key: "pet", label: I18n.t("Companion"), icon: "\uf1b0", desc: I18n.t("A cat, a dog, a bunny, a panda, a penguin, a ghost or a fish. Click it") },
        { key: "own", label: I18n.t("Your own"), icon: "\uf1fc", desc: I18n.t("Clock, emojis, pictures, numbers: put together by you in Edit mode") },
        { key: "term", label: I18n.t("Terminal"), icon: "\uf120", desc: I18n.t("btop, fastfetch, cava, any command or your shell") }
    ].concat(page.wOn("term") || page.wOn("term2") ? [{ key: "term2", label: I18n.t("Terminal 2"), icon: "\uf120", desc: I18n.t("One more, with a program of its own") }] : [])
     .concat(page.wOn("term2") || page.wOn("term3") ? [{ key: "term3", label: I18n.t("Terminal 3"), icon: "\uf120", desc: I18n.t("One more, with a program of its own") }] : [])

    // widget styles (Settings > Widgets > Theme)
    readonly property var themes: [
        { k: "shadow", n: "DarkShadow", d: "Frosted glass, black and white" },
        { k: "google", n: "Google", d: "Soft cards in your theme color" },
        { k: "outline", n: "Outline", d: "No fill, just a thin line" }
    ]
    function wv(id, key, d) { const w = page.ctl.dst.widgets; return w && w[id] && w[id][key] !== undefined ? w[id][key] : d }
    property color accent: "#9ec9bd"
    Process {
        command: ["bash", "-c", "sed -n 's/^@define-color accent *\\(#[0-9a-fA-F]\\{6\\}\\).*/\\1/p' \"$HOME/.config/rice/colors.css\" 2>/dev/null | head -1"]
        running: true
        stdout: StdioCollector { onStreamFinished: { const t = text.trim(); if (/^#[0-9a-fA-F]{6}$/.test(t)) page.accent = t } }
    }

    // the lock screen clock fonts (rice-fonts downloads them)
    readonly property var clockFonts: [
        { k: "default", n: "Default", f: "" },
        { k: "bebas", n: "Bebas Neue", f: "Bebas Neue" },
        { k: "orbitron", n: "Orbitron", f: "Orbitron" },
        { k: "outfit", n: "Outfit", f: "Outfit" },
        { k: "grotesk", n: "Space Grotesk", f: "Space Grotesk" },
        { k: "unbounded", n: "Unbounded", f: "Unbounded" },
        { k: "shoulders", n: "Big Shoulders", f: "Big Shoulders Display" }
    ]
    readonly property var famList: Qt.fontFamilies()
    function hasFam(f) { return f === "" || famList.indexOf(f) >= 0 }

    function wOn(k) {
        const w = page.ctl.dst.widgets
        return w && w[k] ? w[k].enabled === true : false
    }
    function cv(k, d) {
        const c = page.ctl.dst.clock
        return c && c[k] !== undefined ? c[k] : d
    }

    PageScroll {
        id: ps
        anchors.fill: parent
        side: 24

        SectionTitle { text: I18n.t("Widgets") }
        // the widget editor on the desktop (Settings closes so you can see it)
        Rectangle {
            width: parent.width
            height: 72
            radius: M3.sq ? 0 : M3.rk * (14)
            color: edMouse.containsMouse ? M3.cardHi : M3.card
            border.width: 1
            border.color: M3.surfaceHighest
            Behavior on color { ColorAnimation { duration: 140 } }
            Rectangle {
                x: 16; anchors.verticalCenter: parent.verticalCenter
                width: 42; height: 42; radius: M3.sq ? 0 : M3.rk * (edMouse.containsMouse ? 21 : 13)
                color: M3.primary
                Behavior on radius { NumberAnimation { duration: M3.d(260); easing.type: Easing.OutBack } }
                Icon { anchors.centerIn: parent; name: "edit"; glyph: "\uf044"; size: 20; color: M3.inkPrimary }
            }
            Column {
                x: 72; anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                T { text: I18n.t("Edit widgets"); font.pixelSize: 15; font.bold: true }
                T { kind: "reading"; text: I18n.t("Add, move, resize and style widgets right on your desktop"); font.pixelSize: 12; color: M3.inkDim }
            }
            T { kind: "icon"; anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; text: "\uf054"; color: M3.inkDim }
            MouseArea {
                id: edMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" edit on"])
                    Qt.quit()
                }
            }
        }
        T {
            width: parent.width
            text: I18n.t("Switch a widget on to put it on the desktop. Edit widgets opens the editor on your desktop: add widgets, drag them, pull a corner to resize, change style and opacity. Shortcut: SUPER + ALT + W.")
            color: M3.inkDim
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }

        Flickable {
            id: rowFlick
            width: parent.width
            height: 150
            contentWidth: wrow.width
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.HorizontalFlick

            Behavior on contentX {
                enabled: !rowFlick.dragging && !rowFlick.flicking && !rowFlickWheel.active
                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
            }
            WheelScroll { id: rowFlickWheel; flick: rowFlick; horizontal: true; outer: ps.wheel }

            Row {
                id: wrow
                spacing: 10
                Repeater {
                    model: page.widgets
                    delegate: Rectangle {
                        id: card
                        width: 172
                        height: 146
                        radius: M3.sq ? 0 : M3.rk * (14)
                        readonly property bool on: page.wOn(modelData.key)
                        color: cardMouse.containsMouse ? M3.cardHi : M3.card
                        border.width: 1
                        border.color: card.on ? M3.primary : M3.outlineVariant
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 200 } }

                        MouseArea {
                            id: cardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: page.ctl.dset("widget", modelData.key, card.on ? "off" : "on")
                        }
                        Rectangle {
                            x: 14
                            y: 14
                            width: 40
                            height: 40
                            radius: M3.sq ? 0 : M3.rk * (12)
                            color: card.on ? M3.primary : M3.primaryContainer
                            Behavior on color { ColorAnimation { duration: 200 } }
                            T { anchors.centerIn: parent; text: modelData.icon; font.pixelSize: 18; color: card.on ? M3.inkPrimary : M3.inkPrimaryC }
                        }
                        Column {
                            x: 14
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 14
                            spacing: 3
                            T { text: I18n.t(modelData.label); font.pixelSize: 14; font.bold: true }
                            T { text: I18n.t(modelData.desc); font.pixelSize: 10; color: M3.inkDim }
                        }
                        Tog {
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            y: 22
                            checked: card.on
                            onToggled: function(v) { page.ctl.dset("widget", modelData.key, v ? "on" : "off") }
                        }
                    }
                }
            }
        }

        ToggleRow {
            label: I18n.t("Blur behind widgets")
            desc: I18n.t("Frosted glass: the widgets take the colors of your wallpaper. Off: plain dark cards")
            checked: page.ctl.dst.widgetBlur !== false
            onToggled: function(v) {
                const d = JSON.parse(JSON.stringify(page.ctl.dst)); d.widgetBlur = v; page.ctl.dst = d
                Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" widgets-blur \"$1\"", "_", v ? "on" : "off"])
                page.ctl.status = I18n.t("Widget blur ") + (v ? "on" : "off")
            }
        }
        SliderRow {
            label: I18n.t("See-through terminal")
            desc: I18n.t("How much of what is behind the terminal (kitty) shows through. Blur behind it: Settings > Hyprland > Blur. Off in gaming mode without blur")
            from: 0; to: 70; step: 5; decimals: 0; unit: "%"
            value: Math.round((1 - (page.ctl.dst.terminalOpacity !== undefined ? Number(page.ctl.dst.terminalOpacity) : 0.6)) * 100)
            onCommitted: function(x) {
                const o = (1 - x / 100).toFixed(2)
                const d = JSON.parse(JSON.stringify(page.ctl.dst)); d.terminalOpacity = Number(o); page.ctl.dst = d
                Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" terminal-opacity \"$1\"", "_", o])
            }
        }
        SliderRow {
            label: I18n.t("Transparency of the widgets")
            desc: I18n.t("How much of the wallpaper shows through the cards (with blur: frosted glass), on Hyprland and niri")
            from: 0; to: 80; step: 5; decimals: 0; unit: "%"
            value: Math.round((1 - (page.ctl.dst.widgetOpacity !== undefined ? Number(page.ctl.dst.widgetOpacity) : 1)) * 100)
            onCommitted: function(x) {
                const o = (1 - x / 100).toFixed(2)
                const d = JSON.parse(JSON.stringify(page.ctl.dst)); d.widgetOpacity = Number(o); page.ctl.dst = d
                Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" widgets-opacity \"$1\"", "_", o])
            }
        }
        SegRow {
            label: I18n.t("Frame rate")
            desc: I18n.t("How smooth the moving parts of the widgets are (turning shapes, the visualizer). Screen: follow the display, up to 90 FPS")
            options: [{ label: "60", value: "60" }, { label: "90", value: "90" }, { label: I18n.t("Screen"), value: "0" }]
            current: String(page.ctl.dst.fps === 0 ? 0 : Math.max(60, Math.min(90, page.ctl.dst.fps || 60)))
            onChosen: function(v) {
                const d = JSON.parse(JSON.stringify(page.ctl.dst)); d.fps = Number(v); page.ctl.dst = d
                Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" widgets-fps \"$1\"", "_", v])
            }
        }
        Row {
            spacing: 8
            Pill { label: I18n.t("Reset widget positions"); onClicked: page.ctl.dreset() }
        }

        // ---------- Task view (rice-taskview) ----------
        SectionTitle { text: I18n.t("Task view") }
        T {
            width: parent.width; wrapMode: Text.WordWrap; kind: "dim"
            text: I18n.t("Super + Tab shows every workspace with its windows: type to find one, drag a window to another workspace, middle click closes it. Alt + Tab switches windows: hold Alt, press Tab, let go. Other keys: Settings > Keybinds (the pencil).")
        }
        Item {
            id: tvs
            width: parent.width; height: tvCol.implicitHeight
            property var c: ({ live: true, count: 10, empty: true, super: false })
            Process { id: tvGet; running: true; command: ["bash", "-c", "\"$HOME/.local/bin/rice-taskview\" get 2>/dev/null"]
                stdout: StdioCollector { onStreamFinished: { try { tvs.c = JSON.parse(text) } catch (e) { } } } }
            function setv(k, v) {
                const n = JSON.parse(JSON.stringify(tvs.c)); n[k] = (v === "on") ? true : (v === "off" ? false : Number(v)); tvs.c = n
                Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-taskview\" set \"$1\" \"$2\"", "_", k, String(v)])
            }
            Column {
                id: tvCol
                width: parent.width; spacing: 8
                ToggleRow { visible: Wmk.hypr; label: I18n.t("Super alone opens it"); desc: I18n.t("Press Super and let go (Super + a key still does what it did)")
                    checked: tvs.c.super === true; onToggled: function(v) { tvs.setv("super", v ? "on" : "off") } }
                ToggleRow { label: I18n.t("Live pictures of the windows"); desc: I18n.t("Off: their icons (lighter)")
                    checked: tvs.c.live !== false; onToggled: function(v) { tvs.setv("live", v ? "on" : "off") } }
                ToggleRow { label: I18n.t("Empty workspaces too"); desc: I18n.t("Off: only the workspaces with windows")
                    checked: tvs.c.empty !== false; onToggled: function(v) { tvs.setv("empty", v ? "on" : "off") } }
                SegRow { label: I18n.t("Workspaces"); desc: I18n.t("How many it shows (more when you use more)")
                    options: [{ label: "5", value: "5" }, { label: "10", value: "10" }]
                    current: String(tvs.c.count || 10); onChosen: function(v) { tvs.setv("count", v) } }
            }
        }

        // ---------- Performance ----------
        SectionTitle { text: I18n.t("Performance") }
        Item {
            id: perf
            width: parent.width; height: perfCol.implicitHeight
            Column {
                id: perfCol
                width: parent.width; spacing: 8
                ToggleRow { label: I18n.t("Keep Settings ready in the background"); desc: I18n.t("Opens at once, but waits in memory (about 100 MB). Off: it starts when you open it and quits after you close it")
                    checked: page.ctl.keepReady
                    onToggled: function(v) { page.ctl.keepReady = v; Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-settings\" lazy \"$1\"", "_", v ? "off" : "on"]) } }
                T { width: parent.width; wrapMode: Text.WordWrap; kind: "dim"
                    text: I18n.t("Less memory: turn off the widgets you do not use (an off widget takes no memory now), and the Visualizer. Panels like the control center are only made when you open them.") }
            }
        }

        // ---------- V8.20: what the new widgets show ----------
        SectionTitle { visible: page.wOn("world"); text: I18n.t("World clock") }
        Flow {
            id: cityF
            visible: page.wOn("world"); width: parent.width; spacing: 8
            readonly property var sel: String(page.wv("world", "cities", "london,newyork,tokyo")).split(",").filter(function(x) { return x !== "" })
            Repeater {
                model: [["warsaw", I18n.t("Warsaw")], ["london", I18n.t("London")], ["berlin", I18n.t("Berlin")], ["paris", I18n.t("Paris")], ["kyiv", I18n.t("Kyiv")], ["istanbul", I18n.t("Istanbul")], ["dubai", I18n.t("Dubai")], ["delhi", I18n.t("Delhi")], ["singapore", I18n.t("Singapore")], ["beijing", I18n.t("Beijing")], ["seoul", I18n.t("Seoul")], ["tokyo", I18n.t("Tokyo")], ["sydney", I18n.t("Sydney")], ["newyork", I18n.t("New York")], ["chicago", I18n.t("Chicago")], ["losangeles", I18n.t("Los Angeles")], ["saopaulo", I18n.t("Sao Paulo")]]
                delegate: Rectangle {
                    id: cy
                    required property var modelData
                    readonly property int nth: cityF.sel.indexOf(modelData[0])
                    width: cyT.implicitWidth + 32; height: 38; radius: M3.sq ? 0 : M3.rk * (nth >= 0 ? 12 : 19); color: nth >= 0 ? M3.primary : (cyM.containsMouse ? M3.surfaceHighest : M3.surfaceHigh)
                    opacity: nth < 0 && cityF.sel.length >= 4 ? 0.45 : 1
                    Behavior on radius { NumberAnimation { duration: 240; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                    T { id: cyT; anchors.centerIn: parent; text: (cy.nth >= 0 ? (cy.nth + 1) + "  " : "") + cy.modelData[1]; font.pixelSize: 13; color: cy.nth >= 0 ? M3.inkPrimary : M3.ink }
                    MouseArea { id: cyM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { let l = cityF.sel.slice(); if (cy.nth >= 0) { if (l.length > 1) l.splice(cy.nth, 1) } else if (l.length < 4) l.push(cy.modelData[0]); page.ctl.dwset("world", "cities", l.join(",")) } }
                }
            }
        }
        SectionTitle { visible: page.wOn("count"); text: I18n.t("Countdown") }
        Row {
            visible: page.wOn("count"); width: parent.width; spacing: 10
            Field { id: cdD; width: 170; placeholder: "2027-06-25"; text: page.wv("count", "day", ""); onAccepted: cdB.go() }
            Field { id: cdT; width: parent.width - 170 - cdB.width - cdH.width - 30; placeholder: I18n.t("What you wait for"); text: page.wv("count", "title", ""); onAccepted: cdB.go() }
            Pill { id: cdB; anchors.verticalCenter: parent.verticalCenter; label: I18n.t("Save"); onClicked: go()
                function go() {
                    const m = /^(\d{4})-(\d{1,2})-(\d{1,2})$/.exec(cdD.text.trim()), two = function(n) { return (n < 10 ? "0" : "") + n }
                    const d = m ? new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3])) : null
                    if (!d || d.getMonth() !== Number(m[2]) - 1) { page.ctl.status = I18n.t("Write the date like this: 2027-06-25"); return }
                    page.ctl.dwset("count", "day", d.getFullYear() + "-" + two(d.getMonth() + 1) + "-" + two(d.getDate())); page.ctl.dwset("count", "title", cdT.text.trim())
                } }
            Pill { id: cdH; anchors.verticalCenter: parent.verticalCenter; label: I18n.t("Next holiday"); onClicked: { cdD.text = ""; cdT.text = ""; page.ctl.dwset("count", "day", ""); page.ctl.dwset("count", "title", "") } }
        }
        SectionTitle { visible: page.wOn("photo"); text: I18n.t("Photo") }
        Row {
            visible: page.wOn("photo"); width: parent.width; spacing: 10
            Field { id: phF; width: parent.width - phB.width - 10; placeholder: I18n.t("A picture or a folder, for example ~/Pictures/Holidays (empty: your Pictures folder)"); text: page.wv("photo", "photo", ""); onAccepted: phB.clicked() }
            Pill { id: phB; anchors.verticalCenter: parent.verticalCenter; label: I18n.t("Save"); onClicked: page.ctl.dwset("photo", "photo", phF.text.trim()) }
        }
        SegRow { visible: page.wOn("photo"); label: I18n.t("Next picture"); desc: I18n.t("A click on the photo shows the next one too")
            options: [{ label: I18n.t("Only a click"), value: "0" }, { label: "1 min", value: "1" }, { label: "10 min", value: "10" }, { label: "60 min", value: "60" }]
            current: String(page.wv("photo", "every", 10)); onChosen: function(v) { page.ctl.dwset("photo", "every", Number(v)) } }

        // ---------- V9.8.1: the terminals ----------
        Repeater {
            model: ["term", "term2", "term3"]
            TermPick { required property string modelData; required property int index; visible: page.wOn(modelData); page: root_; wid: modelData; name: index === 0 ? I18n.t("Terminal") : I18n.t("Terminal " + (index + 1)); width: parent.width }
        }

        // ---------- visualizer ----------
        SectionTitle { text: I18n.t("Visualizer") }
        SegRow {
            label: I18n.t("Style")
            desc: I18n.t("Bars with round tops, pills, blocks, caps that fall, or one liquid shape")
            options: [["Rounded", "rounded"], ["Bars", "bars"], ["Pills", "pills"], ["Blocks", "blocks"], ["Peaks", "peaks"], ["Echo", "echo"], ["Liquid", "liquid"], ["Hills", "hills"], ["Stems", "stems"], ["Steps", "steps"]].map(function(o) { return { label: I18n.t(o[0]), value: o[1] } })
            current: page.wv("visualizer", "style", "rounded")
            onChosen: function(v) { page.ctl.dwset("visualizer", "style", v) }
        }
        SegRow {
            label: I18n.t("Color")
            desc: I18n.t("Your Theme color, a gradient from it, rainbow, or white (black on a light wallpaper)")
            options: [{ label: I18n.t("Theme"), value: "accent" }, { label: I18n.t("Gradient"), value: "gradient" }, { label: I18n.t("Rainbow"), value: "rainbow" }, { label: I18n.t("White / black"), value: "mono" }]
            current: page.wv("visualizer", "color", "accent")
            onChosen: function(v) { page.ctl.dwset("visualizer", "color", v) }
        }
        SegRow {
            label: I18n.t("Screen edge")
            desc: I18n.t("The edge the bars grow out of: at the left and right they grow sideways")
            options: [{ label: I18n.t("Bottom"), value: "bottom" }, { label: I18n.t("Top"), value: "top" }, { label: I18n.t("Left"), value: "left" }, { label: I18n.t("Right"), value: "right" }]
            current: page.wv("visualizer", "edge", (page.wv("visualizer", "flip", false) === true || page.wv("visualizer", "flip", false) === "on") ? "top" : "bottom")
            onChosen: function(v) { page.ctl.dwset("visualizer", "flip", v === "top" ? "on" : "off"); page.ctl.dwset("visualizer", "edge", v) }
        }
        ToggleRow {
            label: I18n.t("Start after the bar")
            desc: I18n.t("On the edge your bar is on, the bars begin under it, so it covers none of them")
            dflt: true; checked: page.wv("visualizer", "clear", "on") !== "off"
            onToggled: function(v) { page.ctl.dwset("visualizer", "clear", v ? "on" : "off") }
        }
        SliderRow {
            label: I18n.t("See-through"); from: 0; to: 90; step: 1; unit: "%"; dflt: 0
            value: Math.round((1 - Number(page.wv("visualizer", "opacity", 1))) * 100)
            onCommitted: function(v) { page.ctl.dwset("visualizer", "opacity", (1 - v / 100).toFixed(2)) }
        }
        SegRow {
            label: I18n.t("Bars")
            options: ["16", "32", "48", "64", "96", "128"].map(function(n) { return { label: n, value: n } })
            dflt: "64"; current: String(page.wv("visualizer", "bars", "64"))
            onChosen: function(v) { page.ctl.dwset("visualizer", "bars", v) }
        }

        SectionTitle { text: I18n.t("Clock") }

        ToggleRow {
            label: I18n.t("Enable")
            desc: I18n.t("Show a clock on the desktop")
            dflt: false; checked: page.cv("enabled", false) === true
            onToggled: function(v) { page.ctl.dset("clock", "enabled", v ? "on" : "off") }
        }
        ToggleRow {
            label: I18n.t("Show only when locked")
            desc: I18n.t("Hide it on the desktop")
            dflt: false; checked: page.cv("onlyLocked", false) === true
            onToggled: function(v) { page.ctl.dset("clock", "onlyLocked", v ? "on" : "off") }
        }
        SegRow {
            label: I18n.t("Placement strategy")
            desc: I18n.t("Move it in the widget editor, or auto-pick a spot")
            options: [
                { label: I18n.t("Draggable"), value: "draggable" },
                { label: I18n.t("Least busy"), value: "leastBusy" },
                { label: I18n.t("Most busy"), value: "mostBusy" }
            ]
            dflt: "draggable"; current: page.cv("placement", "draggable")
            onChosen: function(v) { page.ctl.dset("clock", "placement", v) }
        }
        SegRow {
            label: I18n.t("Drawn digits")
            desc: I18n.t("One line that flows into the next digit, and can stand behind the person in your wallpaper") + ". " + I18n.t("Edit widgets: pull its lower edge and it gets taller")
            options: [
                { label: I18n.t("Line"), value: "pen" },
                { label: I18n.t("Bubble"), value: "bubble" },
                { label: I18n.t("Glass"), value: "glass" },
                { label: I18n.t("Hair"), value: "fine" },
                { label: I18n.t("Rail"), value: "rail" },
                { label: I18n.t("Beads"), value: "beads" }
            ]
            current: page.cv("style", "expressive")
            onChosen: function(v) { page.ctl.dset("clock", "style", v) }
        }
        SegRow {
            label: I18n.t("Clock style")
            desc: I18n.t("Look of the desktop clock")
            options: [
                { label: I18n.t("Expressive"), value: "expressive" },
                { label: I18n.t("Stacked"), value: "stacked" },
                { label: I18n.t("Shape"), value: "shape" },
                { label: I18n.t("Analog"), value: "analog" }
            ]
            current: ({ digital: "stacked", line: "expressive", cookie: "shape", pixel: "expressive" })[page.cv("style", "expressive")] || page.cv("style", "expressive")
            onChosen: function(v) { page.ctl.dset("clock", "style", v) }
        }

        Column {
            width: parent.width
            spacing: 8
            topPadding: 4
            T { text: I18n.t("Clock font"); font.pixelSize: 14 }
            T { kind: "reading"; text: I18n.t("The same fonts as the lock screen clock. They show on the Digital and Line styles. Fonts that are not here yet download when you pick them."); color: M3.inkDim; font.pixelSize: 11; width: parent.width; wrapMode: Text.WordWrap }
            Grid {
                id: cfGrid
                width: parent.width
                columns: 4
                spacing: 10
                Repeater {
                    model: page.clockFonts
                    delegate: Rectangle {
                        id: ft
                        readonly property bool on: page.cv("font", "default") === modelData.k
                        readonly property bool here: page.hasFam(modelData.f)
                        width: (cfGrid.width - 30) / 4
                        height: 92
                        radius: M3.sq ? 0 : M3.rk * (14)
                        color: fm.containsMouse ? M3.cardHi : M3.card
                        border.width: on ? 2 : 1
                        border.color: on ? M3.primary : M3.outlineVariant
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on border.color { ColorAnimation { duration: 160 } }
                        scale: fm.pressed ? 0.97 : 1
                        Behavior on scale { NumberAnimation { duration: 90 } }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 12
                            textFormat: Text.StyledText
                            text: I18n.t("<b>18</b><font color='#8c8c8c'>:36</font>")
                            font.family: modelData.f !== "" ? modelData.f : Fonts.family("number")
                            font.pixelSize: 34
                            color: M3.ink
                            opacity: ft.here ? 1 : 0.4
                        }
                        T {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height - 26
                            text: ft.here ? modelData.n : modelData.n + "  \u2193"
                            font.pixelSize: 11
                            color: ft.on ? M3.primary : M3.inkDim
                        }
                        MouseArea { id: fm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { page.ctl.dwset("clock", "font", modelData.k); if (!ft.here) page.ctl.status = I18n.t("Downloading ") + modelData.n + "..." } }
                    }
                }
            }
        }
    }
}
