import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: page
    property var ctl: Prefs.win
    // V9.8.0: three pages (Settings > Lock & login): the lock screen, the picture while you are away with the timers, the login screen
    property string part: "lock"
    component Part: Loader { property string of: ""; active: page.part === of; visible: active; width: parent ? parent.width : 0 }
    property var ls: ({})
    property string wall: ""
    property date now: new Date()

    // the looks: the scenes (Scene.qml), and the ones from before them
    readonly property var locks: [
        { k: "depth", n: "Depth", d: "A big clock behind the person in your wallpaper, your music and notifications at the side", old: "lock", scene: false },
        { k: "dynamic", n: "Dynamic", d: "Your music in a cookie with a ring round it, a big clock, and everything else in one quiet row", old: "lock", scene: false },
        { k: "atom", n: "Atom", d: "The time is the nucleus. Every letter of your password is one more electron" },
        { k: "orbit", n: "Orbit", d: "Three planets are the hours, the minutes and the seconds. Your picture is the sun" },
        { k: "horizon", n: "Horizon", d: "A black hole bends the light of your wallpaper, and what you type falls in" },
        { k: "poster", n: "Poster", d: "Huge digits, and your wallpaper in a shape that changes every minute" },
        { k: "stage", n: "Stage", d: "What plays: the cover, a wavy ring, the words of the song and the buttons" },
        { k: "recap", n: "Recap", d: "What happened since you left: who wrote (never what), the battery, the weather" },
        { k: "cards", n: "Cards", d: "The month, the time and your music on tall cards", old: "lock", scene: false },
        { k: "glance", n: "Glance", d: "A big clock with your music and the week", old: "lock", scene: false },
        { k: "classic", n: "Classic", d: "One column: the clock, a greeting and the password", old: "lock", scene: false }]
    readonly property var aways: [
        { k: "off", n: "Nothing", d: "The screen stays as it is until it is locked", scene: false },
        { k: "atom", n: "Atom", d: "The time with three electrons round it, and the seconds as a ring" },
        { k: "orbit", n: "Orbit", d: "Three planets are the hours, the minutes and the seconds" },
        { k: "horizon", n: "Horizon", d: "A black hole bends the light of your wallpaper" },
        { k: "poster", n: "Poster", d: "Huge digits, and your wallpaper in a shape that changes every minute" },
        { k: "stage", n: "Stage", d: "What plays, with the words of the song and the sound along the bottom" },
        { k: "shapes", n: "Shapes", d: "Material shapes that drift through the dark and turn into each other" },
        { k: "slides", n: "Your pictures", d: "Your wallpapers one after another, each slowly coming closer" }]
    readonly property var logins: [
        { k: "depth", n: "Depth", d: "Your lock screen, with its clock behind the person in your wallpaper", old: "lock", scene: false },
        { k: "atom", n: "Atom", d: "The time is the nucleus. Every letter of your password is one more electron" },
        { k: "orbit", n: "Orbit", d: "Three planets are the hours, the minutes and the seconds. Your picture is the sun" },
        { k: "horizon", n: "Horizon", d: "A black hole bends the light of your wallpaper, and what you type falls in" },
        { k: "poster", n: "Poster", d: "Huge digits, and your wallpaper in a shape that changes every minute" },
        { k: "classic", n: "Classic", d: "The clock in the corner and one pill for the password", old: "login", scene: false },
        { k: "stacked", n: "Stacked", d: "The hours over the minutes, big", old: "login", scene: false },
        { k: "center", n: "Center", d: "A thin clock in the middle", old: "login", scene: false },
        { k: "pill", n: "Pill", d: "The clock in a pill at the bottom", old: "login", scene: false },
        { k: "shapes", n: "Two shapes", d: "The hours and the minutes, a shape for each", old: "login", scene: false }]
    readonly property bool sceneOn: ["atom", "orbit", "horizon", "poster", "stage", "recap"].indexOf(v("style", "depth")) >= 0
    function url(p) { return p === "" ? "" : "file://" + p.split("/").map(encodeURIComponent).join("/") }
    // your wallpaper in small for the little pictures, and a few others
    property string thumb: ""
    readonly property string small: thumb !== "" ? url(thumb) : url(wall)
    property var few: []
    onWallChanged: listP.running = true
    Process { id: listP; command: ["bash", "-c", "\"$HOME/.local/bin/rice-walls\" list 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { try {
            const l = (JSON.parse(text).walls || []).filter(function(x) { return x.thumb && x.live !== true }), me = l.filter(function(x) { return x.path === page.wall })
            page.thumb = me.length ? me[0].thumb : ""
            page.few = (me.length ? [me[0]] : []).concat(l.filter(function(x) { return x.path !== page.wall }).slice(0, 6)).map(function(x) { return page.url(x.thumb) })
        } catch (e) { page.thumb = "" } } } }
    // the picture while you are away: picking one turns it on, a moment before the lock
    readonly property int awayMin: Number(v("away_after", 0))
    readonly property int ends: { let e = 999; for (const k of ["lock_after", "screen_off_after", "suspend_after"]) if (Number(v(k, 0)) > 0) e = Math.min(e, Number(v(k, 0))); return e }
    function pickAway(k) {
        if (k === "off") { setv("away_after", 0); return }
        if (awayMin === 0 || awayMin >= ends) { const n = Object.assign({}, ls); n.away = k; ls = n; Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-lock\" set away \"$1\"; \"$HOME/.local/bin/rice-lock\" set away_after \"$2\"", "_", k, String(Math.max(1, Math.min(3, ends - 1)))]); page.ctl.status = I18n.t("Applied"); n.away_after = Math.max(1, Math.min(3, ends - 1)); ls = Object.assign({}, n); refresh.restart() }
        else setv("away", k)
    }
    // the login screen's look (rice-sddm clock)
    property string login: "depth"
    Process { running: page.part === "login"; command: ["bash", "-c", "\"$HOME/.local/bin/rice-sddm\" clock 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { const x = text.trim(); if (x !== "") page.login = x } } }
    function pickLogin(k) { login = k; Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-sddm\" clock \"$1\"", "_", k]); page.ctl.status = I18n.t("Applied") }
    function run(a) { Quickshell.execDetached(["bash", "-c", "setsid -f \"$HOME/.local/bin/$1\" $2 >/dev/null 2>&1", "_", a[0], a[1]]) }

    function v(k, d) { return ls[k] !== undefined ? ls[k] : d }
    function norm(value) { return value === "on" ? true : value === "off" ? false : value }
    function setv(key, value) {
        const n = Object.assign({}, ls)
        n[key] = page.norm(value)
        ls = n
        Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-lock\" set \"$1\" \"$2\"", "_", key, String(value)])
        page.ctl.status = I18n.t("Applied")
        refresh.restart()
    }
    // V8.10: Depth: the clock behind the person in the wallpaper (rice-depth cuts it out)
    readonly property bool depth: v("style", "depth") === "depth"
    property var dep: ({})
    property bool depBusy: false
    Process { id: depP; running: true; command: ["bash", "-c", "\"$HOME/.local/bin/rice-depth\" state"]; stdout: StdioCollector { onStreamFinished: { try { page.dep = JSON.parse(text) } catch (e) { } } } }
    Process { id: depGet; command: ["bash", "-c", "\"$HOME/.local/bin/rice-depth\" setup"]; stdout: SplitParser { onRead: function(l) { page.ctl.status = l } }
        onExited: function(c) { page.depBusy = false; page.ctl.status = c === 0 ? I18n.t("Ready") : I18n.t("That did not work: is there a connection?"); depP.running = true; refresh.restart() } }
    readonly property bool classic: v("style", "depth") === "classic"
    readonly property bool glance: v("style", "depth") === "glance" || v("style", "depth") === "dynamic"
    // V5.03: unlock with a finger (rice-lock fingerprint: is there a reader with a finger enrolled)
    property var fpInfo: ({ ok: false, why: "" })
    Process {
        running: true
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-lock\" fingerprint 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { try { page.fpInfo = JSON.parse(text) } catch (e) { } } }
    }
    function mins(x) { return x <= 0 ? I18n.t("Never") : (x + " min") }
    // lock screen clock fonts (rice-fonts downloads them)
    readonly property var clockFonts: [
        { k: "default", n: "Default", f: "" },
        { k: "bebas", n: "Bebas Neue", f: "Bebas Neue" },
        { k: "orbitron", n: "Orbitron", f: "Orbitron" },
        { k: "outfit", n: "Outfit", f: "Outfit" },
        { k: "grotesk", n: "Space Grotesk", f: "Space Grotesk" },
        { k: "unbounded", n: "Unbounded", f: "Unbounded" },
        { k: "shoulders", n: "Big Shoulders", f: "Big Shoulders Display" }
    ]
    // the fonts on this computer: Qt's list from the start, plus fc-list again after a clock font is downloaded
    property var famList: Qt.fontFamilies()
    function hasFam(f) { return f === "" || famList.indexOf(f) >= 0 }
    Process {
        id: famProc
        command: ["bash", "-c", "fc-list : family 2>/dev/null | tr ',' '\\n' | sort -u"]
        stdout: StdioCollector { onStreamFinished: {
            const l = text.split("\n").map(function(x) { return x.trim() }).filter(function(x) { return x !== "" })
            if (l.length > 0) page.famList = Qt.fontFamilies().concat(l)
        } }
    }
    // a font that is downloading: look again every 3 s for half a minute
    property int famTries: 0
    Timer { id: famT; interval: 3000; repeat: true; onTriggered: { famProc.running = true; if (++page.famTries >= 10) stop() } }
    function watchFont() { famTries = 0; famT.restart() }
    function two(n) { return n < 10 ? "0" + n : "" + n }
    function hh() { const h = now.getHours(); return v("clock_24h", true) ? two(h) : String((h + 11) % 12 + 1) }
    function mm() { return two(now.getMinutes()) }
    function clockFam() {
        const k = v("clock_font", "default")
        for (let i = 0; i < clockFonts.length; i++) if (clockFonts[i].k === k && clockFonts[i].f !== "") return clockFonts[i].f
        return Fonts.family("number")
    }
    function greeting() {
        const h = now.getHours()
        return (h < 5 ? I18n.t("Good night") : h < 12 ? I18n.t("Good morning") : h < 18 ? I18n.t("Good afternoon") : I18n.t("Good evening")) + ", " + Quickshell.env("USER")
    }

    Process {
        id: stateProc
        command: ["bash", "-c", "\"$HOME/.local/bin/rice-lock\" state 2>/dev/null"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("\n")
                try { page.ls = JSON.parse(parts[0]) } catch (e) { }
                page.wall = page.ls.wall || ""
            }
        }
    }
    Timer { id: refresh; interval: 800; onTriggered: stateProc.running = true }
    Timer { interval: 20000; running: Prefs.shown; repeat: true; onTriggered: page.now = new Date() }

    // the big one at the top: the look you use, alive. Rest or Password: what it does when you type
    component Stage_: Item {
        id: big
        property var look: ({ k: "atom" })
        property bool typing: false
        property bool twoSides: true
        width: parent ? parent.width : 400; height: frame.height + (twoSides ? 58 : 12)
        property real t0: 0
        property real fade: 1
        property var shown: look
        onLookChanged: if (shown.k !== look.k) swap.restart()
        SequentialAnimation { id: swap
            NumberAnimation { target: big; property: "fade"; to: 0; duration: 150 }
            ScriptAction { script: { big.shown = big.look; big.t0 = 0; big.typing = false; inA.restart() } }
            NumberAnimation { target: big; property: "fade"; to: 1; duration: 260 } }
        NumberAnimation { id: inA; target: big; property: "t0"; from: 0; to: 1; duration: Prefs.moves ? 1800 : 1; running: true }
        property real q: typing ? 1 : 0
        Behavior on q { NumberAnimation { duration: M3.d(560); easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
        property int letters: 0
        Timer { interval: 420; repeat: true; running: big.typing && Prefs.shown; onTriggered: big.letters = big.letters >= 8 ? 0 : big.letters + 1 }
        onTypingChanged: letters = 0
        Item {
            id: frame
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, 720); height: Math.round(width * 9 / 16); opacity: big.fade; scale: 0.97 + 0.03 * big.fade
            layer.enabled: true; layer.smooth: true
            layer.effect: ShaderEffect { fragmentShader: Qt.resolvedUrl("round.frag.qsb"); property real r: M3.sq ? 0 : M3.rk * 32; property size size: Qt.size(width, height); property point sc: Qt.point(1, 1) }
            readonly property real k: height / 1000
            Loader { anchors.fill: parent; active: big.shown.scene !== false
                sourceComponent: Component { LockScene { id: ls0; page: page_; style: big.shown.k; mode: big.twoSides ? "lock" : "away"; t: big.t0; q: big.q; typed: big.letters; live: Prefs.shown && Prefs.moves; wall: page_.url(page_.wall); pics: page_.few
                    // a stand-in for the field and your picture
                    Item {
                        x: parent.width * parent.loginX; y: parent.height * 0.42; opacity: big.q; visible: opacity > 0
                        Blob { x: -66 * frame.k; y: -66 * frame.k; width: 132 * frame.k; height: width; kind: Prefs.accentShape; color: M3.primaryContainer
                            Icon { anchors.centerIn: parent; name: "person"; glyph: "\uf007"; size: 50 * frame.k; color: M3.inkPrimaryC } }
                        Rectangle { x: -200 * frame.k; y: 150 * frame.k; width: 400 * frame.k; height: 64 * frame.k; radius: M3.sq ? 0 : M3.rk * height / 2; color: Qt.rgba(0, 0, 0, 0.45)
                            Row { anchors.centerIn: parent; spacing: 8 * frame.k; Repeater { model: 8; Blob { required property int index; scale: index < big.letters ? 1 : 0; opacity: scale; Behavior on scale { NumberAnimation { duration: M3.d(300); easing.type: M3.springy; easing.overshoot: 2 * Prefs.bounce } } width: 20 * frame.k; height: width; kind: ["cookie6", "clover", "verysunny", "pentagon", "heart", "flower"][index % 6]; color: index % 3 === 1 ? "white" : M3.primary } } } }
                    } } } }
            Loader { anchors.fill: parent; active: big.shown.old === "lock"; sourceComponent: Component { LockMini { page: page_; style: big.shown.k } } }
            Loader { anchors.fill: parent; active: big.shown.old === "login"; sourceComponent: Component { LoginMini { page: page_; style: big.shown.k } } }
            Rectangle { visible: big.shown.k === "off"; anchors.fill: parent; color: M3.surfaceHigh; T { anchors.centerIn: parent; text: I18n.t("Nothing"); color: M3.inkDim; font.pixelSize: 20 } }
        }
        Seg { visible: big.twoSides && big.shown.scene !== false; anchors.horizontalCenter: parent.horizontalCenter; y: frame.height + 12
            options: [{ label: I18n.t("Resting"), value: "rest" }, { label: I18n.t("Password"), value: "pass" }]; current: big.typing ? "pass" : "rest"; onChosen: function(x) { big.typing = x === "pass" } }
        T { visible: big.twoSides && big.shown.scene === false; anchors.horizontalCenter: parent.horizontalCenter; y: frame.height + 20; width: Math.min(implicitWidth, parent.width); elide: Text.ElideRight; text: I18n.t(big.shown.d || ""); color: M3.inkDim; font.pixelSize: 12 }
    }
    // all the looks
    component Looks: Grid {
        id: gr
        property var list: []
        property string current: ""
        signal picked(string k)
        width: parent ? parent.width : 400; columns: Math.max(2, Math.floor((width + 18) / 238)); columnSpacing: 18; rowSpacing: 12; topPadding: 6; leftPadding: 4; rightPadding: 4
        Repeater { model: gr.list; delegate: StyleTile { required property var modelData; required property int index; width: (gr.width - 8 - (gr.columns - 1) * gr.columnSpacing) / gr.columns; page: page_; look: modelData; order: index; on: gr.current === modelData.k; onPicked: function(k) { gr.picked(k) } } }
    }
    readonly property var page_: page
    function of(l, k) { for (let i = 0; i < l.length; i++) if (l[i].k === k) return l[i]; return l[0] }

    PageScroll {
        anchors.fill: parent

        // ==================== the lock screen ====================
        Part { of: "lock"; sourceComponent: Component { FoldColumn { foldId: "lock-" + page.part
            Stage_ { look: page.of(page.locks, page.v("style", "depth")) }
            Row {
                spacing: 10
                Btn { primary: true; icon: ""; text: I18n.t("Lock now"); onClicked: Quickshell.execDetached(["bash", "-c", "setsid -f \"$HOME/.local/bin/rice-lock\" now >/dev/null 2>&1"]) }
                // the real lock screen in a window: try it without locking (Esc closes it)
                Btn { sym: "visibility"; text: I18n.t("Preview")
                    onClicked: Quickshell.execDetached(["bash", "-c", "setsid -f \"$HOME/.local/bin/rice-lock\" preview >/dev/null 2>&1"]) }
                // a real lock that unlocks itself after 30 seconds: try the keyboard without risk
                Btn { sym: "timer"; text: I18n.t("Test (30 s)")
                    onClicked: Quickshell.execDetached(["bash", "-c", "setsid -f \"$HOME/.local/bin/rice-lock\" test >/dev/null 2>&1"]) }
                Btn { text: I18n.t("Reset"); onClicked: { Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-lock\" reset"]); page.ctl.status = I18n.t("Lock screen reset"); refresh.restart() } }
            }
            SectionTitle { text: I18n.t("Style"); sub: I18n.t(page.of(page.locks, page.v("style", "depth")).d) }
            Looks { list: page.locks; current: page.v("style", "depth"); onPicked: function(k) { page.setv("style", k) } }
            SectionTitle { text: I18n.t("Lock screen"); sub: I18n.t("Changes show up the next time you lock. Preview shows it without locking.") }
            SegRow {
                visible: page.v("style", "depth") === "classic"
                label: I18n.t("Layout")
                desc: I18n.t("Everything centered, or on the left side")
                options: [{ label: I18n.t("Center"), value: "center" }, { label: I18n.t("Left"), value: "left" }]
                dflt: "center"; current: page.v("layout", "center")
                onChosen: function(x) { page.setv("layout", x) }
            }
            SegRow {
                visible: page.v("style", "depth") === "classic"
                label: I18n.t("Clock style")
                desc: I18n.t("Big, stacked hours over minutes, small, or inside your shape")
                options: [{ label: I18n.t("Big"), value: "big" }, { label: I18n.t("Stacked"), value: "stacked" }, { label: I18n.t("Minimal"), value: "minimal" }, { label: I18n.t("Shape"), value: "shape" }]
                dflt: "big"; current: page.v("clock", "big")
                onChosen: function(x) { page.setv("clock", x) }
            }
            // the clock's digits, its place and the parts: Edit mode shows the lock screen itself
            SettingRow { visible: page.depth; reserved: 150; label: I18n.t("Widgets, the clock and the rest"); desc: I18n.t("Edit mode: put your widgets on it, move and stretch the clock, pick its digits and colors")
                Btn { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; sym: "edit"; text: I18n.t("Edit"); primary: true; onClicked: { Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/desktop-set\" edit on lock"]); if (page.ctl.closeNow) page.ctl.closeNow() } } }
            SettingRow { visible: page.depth && page.dep.ready !== true; reserved: 150; cardHeight: 84; label: I18n.t("Depth"); desc: page.depBusy || page.dep.busy === true ? I18n.t("Getting it, this takes a minute or two ...") : I18n.t("Two small models that find the person in a picture, about 300 MB, once. Everything runs on this computer")
                Btn { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; sym: "download"; text: page.depBusy ? I18n.t("Downloading") : I18n.t("Get it"); primary: true; onClicked: if (!page.depBusy) { page.depBusy = true; depGet.running = true } } }
            ToggleRow { visible: page.depth && page.dep.ready === true; label: I18n.t("Depth"); desc: page.dep.ok === true ? I18n.t("The clock stands behind what is in front") : I18n.t("This wallpaper has nothing in front, so the clock stands free"); dflt: true; checked: page.v("depth", true) === true; onToggled: function(x) { page.setv("depth", x ? "on" : "off") } }
            // ---------- clock font ----------
            Column {
                visible: !page.depth && !page.sceneOn
                width: parent.width
                spacing: 8
                topPadding: 4
                T { text: I18n.t("Clock font"); font.pixelSize: 14 }
                T { kind: "reading"; text: I18n.t("For the month and the time (Cards) or the clock (Classic). Fonts that are not here yet download when you pick them."); color: M3.inkDim; font.pixelSize: 11; width: parent.width; wrapMode: Text.WordWrap }
                Grid {
                    id: cfGrid
                    width: parent.width
                    columns: 4
                    spacing: 10
                    Repeater {
                        model: page.clockFonts
                        delegate: Rectangle {
                            id: ft
                            readonly property bool on: page.v("clock_font", "default") === modelData.k
                            readonly property bool here: page.hasFam(modelData.f)
                            width: (cfGrid.width - 30) / 4
                            height: 92
                            radius: M3.sq ? 0 : M3.rk * (14)
                            color: fm.containsMouse ? M3.surfaceHigh : M3.surfaceC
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
                                color: "#F6F5F4"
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
                                onClicked: { page.setv("clock_font", modelData.k); if (!ft.here) { page.ctl.status = I18n.t("Downloading ") + modelData.n + "..."; page.watchFont() } } }
                        }
                    }
                }
            }
            ToggleRow { label: I18n.t("24-hour clock"); dflt: true; checked: page.v("clock_24h", true) === true; onToggled: function(x) { page.setv("clock_24h", x ? "on" : "off") } }
            ToggleRow { visible: page.classic; label: I18n.t("Accent clock"); desc: I18n.t("Color the clock with your Theme"); dflt: false; checked: page.v("accent_clock", false) === true; onToggled: function(x) { page.setv("accent_clock", x ? "on" : "off") } }
            ToggleRow { visible: page.v("style", "depth") !== "cards"; label: I18n.t("Date"); dflt: true; checked: page.v("date", true) === true; onToggled: function(x) { page.setv("date", x ? "on" : "off") } }
            ToggleRow { visible: page.v("style", "depth") !== "cards"; label: I18n.t("Greeting"); desc: I18n.t("Good morning / evening with your name"); dflt: true; checked: page.v("greeting", true) === true; onToggled: function(x) { page.setv("greeting", x ? "on" : "off") } }
            ToggleRow { visible: page.v("style", "depth") !== "cards"; label: I18n.t("Profile picture"); desc: I18n.t("Your avatar from Home"); dflt: true; checked: page.v("avatar", true) === true; onToggled: function(x) { page.setv("avatar", x ? "on" : "off") } }
            SegRow {
                visible: page.classic
                label: I18n.t("Password field")
                options: [{ label: I18n.t("Pill"), value: "pill" }, { label: I18n.t("Box"), value: "box" }, { label: I18n.t("Line"), value: "line" }]
                dflt: "pill"; current: page.v("input", "pill")
                onChosen: function(x) { page.setv("input", x) }
            }
            ToggleRow {
                label: I18n.t("Fingerprint")
                desc: page.fpInfo.ok ? I18n.t("Touch the reader to unlock, or type your password: whichever comes first")
                                     : (page.fpInfo.why ? I18n.t(page.fpInfo.why) : I18n.t("Looking for a fingerprint reader ..."))
                enabled: page.fpInfo.ok || page.v("fingerprint", false) === true
                dflt: false; checked: page.v("fingerprint", false) === true
                onToggled: function(x) { page.setv("fingerprint", x ? "on" : "off") }
            }
            ToggleRow { label: I18n.t("Power buttons"); desc: I18n.t("Sleep, restart and shut down (in red); restart and shut down ask for a second click"); dflt: true; checked: page.v("power", true) === true; onToggled: function(x) { page.setv("power", x ? "on" : "off") } }

            SectionTitle { visible: !page.depth && !page.sceneOn; text: I18n.t("Background") }
            SegRow {
                visible: !page.depth && !page.sceneOn
                label: I18n.t("Source")
                desc: I18n.t("Blurred screenshot, your wallpaper, or a plain color")
                options: [{ label: I18n.t("Screenshot"), value: "screenshot" }, { label: I18n.t("Wallpaper"), value: "wallpaper" }, { label: I18n.t("Color"), value: "color" }]
                dflt: "screenshot"; current: page.v("background", "screenshot")
                onChosen: function(x) { page.setv("background", x) }
            }
            SliderRow {
                visible: !page.depth && !page.sceneOn
                label: I18n.t("Blur")
                from: 0; to: 4; step: 1
                dflt: 3; value: page.v("blur", 3)
                onCommitted: function(x) { page.setv("blur", Math.round(x)) }
            }
            SliderRow {
                visible: !page.depth && !page.sceneOn
                label: I18n.t("Brightness")
                desc: I18n.t("Lower makes the background darker")
                from: 0.2; to: 1.0; step: 0.05; decimals: 2
                dflt: 0.5; value: page.v("dim", 0.5)
                onCommitted: function(x) { page.setv("dim", x.toFixed(2)) }
            }

            SectionTitle { text: I18n.t("What it shows"); sub: page.depth || page.sceneOn ? I18n.t("Notifications show only which app and how many, never what they say.") : page.classic ? I18n.t("Small lines at the bottom of the lock screen.") : (page.glance ? I18n.t("Glance shows the apps with notifications (only their icons), your music and the week.") : I18n.t("Cards shows your music on its own card.")) }
            ToggleRow { label: I18n.t("Media"); desc: I18n.t("What is playing right now"); dflt: true; checked: page.v("media", true) === true; onToggled: function(x) { page.setv("media", x ? "on" : "off") } }
            ToggleRow { visible: page.classic || page.v("style", "depth") === "glance"; label: I18n.t("Resources"); desc: I18n.t("CPU, RAM and GPU usage"); dflt: false; checked: page.v("resources", false) === true; onToggled: function(x) { page.setv("resources", x ? "on" : "off") } }
            ToggleRow { visible: page.v("style", "depth") !== "cards"; label: I18n.t("Notifications"); desc: I18n.t("How many notifications are waiting"); dflt: true; checked: page.v("notifications", true) === true; onToggled: function(x) { page.setv("notifications", x ? "on" : "off") } }
            ToggleRow { visible: page.classic || page.glance; label: I18n.t("Weather"); desc: I18n.t("Current weather from wttr.in"); dflt: false; checked: page.v("weather", false) === true; onToggled: function(x) { page.setv("weather", x ? "on" : "off") } }
            Row {
                topPadding: 8
                Btn { text: I18n.t("Restore my original files"); onClicked: { Quickshell.execDetached(["bash", "-c", "\"$HOME/.local/bin/rice-lock\" restore"]); page.ctl.status = I18n.t("Original hyprlock/hypridle restored"); refresh.restart() } }
            }
        } } }

        // ==================== when you're away ====================
        Part { of: "away"; sourceComponent: Component { FoldColumn { foldId: "lock-" + page.part
            Stage_ { twoSides: false; look: page.of(page.aways, page.awayMin > 0 ? page.v("away", "atom") : "off") }
            Row { spacing: 10
                Btn { primary: true; sym: "play_arrow"; text: I18n.t("See it now"); enabled: page.awayMin > 0; opacity: enabled ? 1 : 0.4; Behavior on opacity { NumberAnimation { duration: 200 } } onClicked: page.run(["rice-lock", "away try"]) } }
            SectionTitle { sym: "auto_awesome"; text: I18n.t("The picture while you're away"); sub: I18n.t(page.of(page.aways, page.awayMin > 0 ? page.v("away", "atom") : "off").d) }
            Looks { list: page.aways; current: page.awayMin > 0 ? page.v("away", "atom") : "off"; onPicked: function(k) { page.pickAway(k) } }
            SectionTitle { text: I18n.t("Idle"); sub: I18n.t("What happens when you leave the computer. Slide to 0 for Never.") }
            AwayLine { steps: [{ sym: "auto_awesome", n: "Picture", m: page.awayMin < page.ends ? page.awayMin : 0 }, { sym: "lock", n: "Locked", m: page.v("lock_after", 5) }, { sym: "monitor", n: "Screen off", m: page.v("screen_off_after", 0) }, { sym: "bedtime", n: "Sleep", m: page.v("suspend_after", 15) }] }
            SliderRow {
                label: I18n.t("Show the picture after")
                desc: page.awayMin > 0 && page.awayMin >= page.ends ? I18n.t("It is never seen: the screen is locked, dark or asleep before that") : I18n.t("Currently: ") + page.mins(page.awayMin)
                from: 0; to: 60; step: 1; unit: " min"
                dflt: 0; value: page.awayMin
                onCommitted: function(x) { page.setv("away_after", Math.round(x)) }
            }
            SliderRow {
                label: I18n.t("Lock after")
                desc: I18n.t("Currently: ") + page.mins(page.v("lock_after", 5))
                from: 0; to: 60; step: 1; unit: " min"
                dflt: 5; value: page.v("lock_after", 5)
                onCommitted: function(x) { page.setv("lock_after", Math.round(x)) }
            }
            SliderRow {
                label: I18n.t("Turn screen off after")
                desc: I18n.t("Currently: ") + page.mins(page.v("screen_off_after", 0))
                from: 0; to: 60; step: 1; unit: " min"
                dflt: 0; value: page.v("screen_off_after", 0)
                onCommitted: function(x) { page.setv("screen_off_after", Math.round(x)) }
            }
            SliderRow {
                label: I18n.t("Sleep after")
                desc: I18n.t("Currently: ") + page.mins(page.v("suspend_after", 15))
                from: 0; to: 120; step: 5; unit: " min"
                dflt: 15; value: page.v("suspend_after", 15)
                onCommitted: function(x) { page.setv("suspend_after", Math.round(x)) }
            }
            ToggleRow { label: I18n.t("Lock before sleep"); desc: I18n.t("Always lock the screen before the computer sleeps"); dflt: true; checked: page.v("lock_before_sleep", true) === true; onToggled: function(x) { page.setv("lock_before_sleep", x ? "on" : "off") } }
        } } }

        // ==================== the login screen ====================
        Part { of: "login"; sourceComponent: Component { FoldColumn { foldId: "lock-" + page.part
            Stage_ { look: page.of(page.logins, page.login) }
            LoginScreenCard { ctl: page.ctl }
            SectionTitle { sym: "palette"; text: I18n.t("Look of the login screen"); sub: I18n.t(page.of(page.logins, page.login).d) }
            Looks { list: page.logins; current: page.login; onPicked: function(k) { page.pickLogin(k) } }
        } } }
    }
}
