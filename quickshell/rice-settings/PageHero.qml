import QtQuick

// V9.2.2: the card on top of every page: its sign, its name and what it is for, with shapes that float behind them (Drift.qml).
// There is one card for all pages: on Home it grows and says hello, on the way to another page the words change places.
// About and the Update Center have a big card of their own: there it is only the name.
Rectangle {
    id: ph
    property var win
    property var home                             // the Home page (the greeting, how long the computer runs)
    property int roomRight: 170                   // the buttons in the corner
    readonly property bool isHome: win.page === 0
    readonly property bool bare: win.page === 17 || win.page === 35
    readonly property bool live: win.visible && Prefs.shown
    height: isHome ? 184 : (bare ? 78 : 104)
    Behavior on height { NumberAnimation { duration: M3.d(M3.bouncy ? 520 : 380); easing.type: M3.bouncy ? Easing.OutBack : Easing.OutCubic; easing.overshoot: 0.7 * Prefs.bounce } }
    radius: M3.sq ? 0 : M3.rk * M3.rXL
    // V9.2.7: soft: a hint of your color, the blur is seen through it; color: filled, as in 9.2.2; plain: only the words
    readonly property string look: Prefs.hero
    readonly property bool plain: bare || look === "plain"
    readonly property color words: plain ? M3.ink : M3.inkPrimaryC
    color: M3.alpha(M3.primaryContainer, plain ? 0 : look === "color" ? 1 : Math.min(1, M3.cardA * 0.85))
    Behavior on color { ColorAnimation { duration: 280 } }
    clip: true

    Drift { id: drift; running: ph.live && !ph.bare && Prefs.shapes && ph.visible; opacity: ph.bare || !Prefs.shapes ? 0 : 1; from: ph.isHome ? 0.36 : 0.3; seed: 3; Behavior on opacity { NumberAnimation { duration: 260 } } }

    // Christmas (Fest.qml): it snows on it, and a branch in the corner (on Home a little tree)
    Loader { anchors.fill: parent; active: Fest.settings && Fest.snow !== "" && ph.visible; sourceComponent: Snowfall { running: ph.live && Prefs.moves; speed: Prefs.flow; strong: 0.75 } }
    Loader { active: Fest.settings && !ph.bare && ph.width > (ph.isHome ? 900 : 560); anchors.right: parent.right; anchors.rightMargin: ph.roomRight + (ph.isHome ? 190 : 14); y: ph.isHome ? 22 : -8
        sourceComponent: Image { source: Fest.art(ph.isHome ? "tree.png" : "twig.png"); height: ph.isHome ? 168 : 98; width: height * (ph.isHome ? 0.82 : 1.11); fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true } }

    // what is on the card now; it follows the page a moment later, when the old words are gone
    property int shown: win.page
    property real k: 1
    Connections { target: ph.win; function onPageChanged() { swap.restart() } }
    SequentialAnimation {
        id: swap
        NumberAnimation { target: ph; property: "k"; to: 0; duration: M3.d(110); easing.type: Easing.InCubic }
        ScriptAction { script: { ph.shown = ph.win.page; drift.kick() } }
        NumberAnimation { target: ph; property: "k"; to: 1; duration: M3.d(420); easing.type: Easing.OutCubic }
    }
    readonly property bool atHome: shown === 0
    readonly property var pg: win.pages[shown] || ({ name: "", icon: "" })

    // ---------- a page ----------
    Item {
        anchors.fill: parent
        visible: !ph.atHome
        opacity: ph.k
        Item {
            id: sign
            x: ph.bare ? 6 : 24; anchors.verticalCenter: parent.verticalCenter
            width: 60; height: 60
            scale: 0.8 + 0.2 * ph.k
            Blob { anchors.fill: parent; kind: Prefs.accentShape; color: M3.primary; rotation: ph.shown * 45 - (1 - ph.k) * 60 }
            Icon { anchors.centerIn: parent; name: ph.win.symOf(ph.shown); glyph: ph.pg.icon; size: 28; color: M3.inkPrimary }
        }
        Column {
            x: sign.x + sign.width + 18 + (1 - ph.k) * 18
            anchors.verticalCenter: parent.verticalCenter
            width: ph.width - x - ph.roomRight
            spacing: 2
            T { kind: "title"; text: ph.pg.name ? I18n.t(ph.pg.name) : ""; font.pixelSize: 29; font.weight: Font.Bold; color: ph.words; width: parent.width; elide: Text.ElideRight }
            T { kind: "reading"; text: ph.win.subOf(ph.shown); font.pixelSize: 13; color: ph.plain ? M3.inkDim : M3.alpha(M3.inkPrimaryC, 0.78); width: parent.width; elide: Text.ElideRight }
        }
    }

    // ---------- Home: hello ----------
    Item {
        anchors.fill: parent
        visible: ph.atHome && ph.home !== null
        opacity: ph.k
        AtomLogo {
            objectName: "homeLogo"
            anchors.right: parent.right; anchors.rightMargin: ph.roomRight - 4
            anchors.verticalCenter: parent.verticalCenter
            size: 172
            visible: ph.width > 760
            running: ph.live && ph.atHome
        }
        Column {
            x: 28 + (1 - ph.k) * 18
            // a small window has the search beside the buttons: the words stand under them
            readonly property bool low: ph.width <= 760
            y: low ? ph.height - height - 18 : (parent.height - height) / 2
            width: ph.width - 28 - (low ? 20 : ph.roomRight + 180)
            spacing: 6
            T { kind: "title"; text: ph.home ? ph.home.greeting() + ", " + (ph.home.user || "").charAt(0).toUpperCase() + (ph.home.user || "").slice(1) : ""
                font.pixelSize: 32; font.weight: Font.Medium; color: ph.words; width: parent.width; elide: Text.ElideRight }
            T { text: ph.home ? ph.home.now.toLocaleDateString(I18n.loc, "dddd, d MMMM") + "  \u00b7  " + ph.home.now.toLocaleTimeString(I18n.loc, "HH:mm") : ""
                color: M3.alpha(ph.words, 0.8); font.pixelSize: 14 }
            Flow {
                width: parent.width
                spacing: 6
                topPadding: 6
                Repeater {
                    model: ph.home ? [
                        { s: "palette", i: "\udb80\udfd8", t: I18n.t("Color theme") + ": " + ph.home.themeName(), p: 8 },
                        { s: "schedule", i: "\uf017", t: I18n.t("Running for %1", ph.home.uptime), p: -1 },
                        { s: "", i: ph.win.osGlyph(), t: ph.win.osName, p: 17 }
                    ] : []
                    delegate: Rectangle {
                        required property var modelData
                        height: 30
                        width: chip.implicitWidth + 24
                        radius: M3.sq ? 0 : M3.rk * 15
                        color: M3.alpha(ph.words, chM.containsMouse && modelData.p >= 0 ? 0.2 : 0.12)
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Row {
                            id: chip
                            anchors.centerIn: parent
                            spacing: 7
                            Icon { name: modelData.s; glyph: modelData.i; size: 14; color: ph.words; anchors.verticalCenter: parent.verticalCenter }
                            T { text: modelData.t; font.pixelSize: 12; color: ph.words; anchors.verticalCenter: parent.verticalCenter }
                        }
                        MouseArea { id: chM; anchors.fill: parent; hoverEnabled: true; enabled: modelData.p >= 0; cursorShape: Qt.PointingHandCursor; onClicked: ph.win.page = modelData.p }
                    }
                }
            }
        }
    }
}
