import QtQuick

// V8.30: a message of Settings (win.status) as a small card that springs up in the bottom right corner: an icon in your shape, the
// words, a wave that runs out. Pointing at it holds it, a click puts it away. An update that waits gets a button.
Item {
    id: to
    property string text: ""
    property bool shown: false
    property string icon: "check"
    property string action: ""
    signal acted()
    signal gone()
    readonly property string now: Prefs.win ? Prefs.win.status : ""
    onNowChanged: if (now !== "") say(now)
    function say(t) {
        text = I18n.t(t)
        const en = I18n.en(t)
        icon = Symbols.message(en)
        action = /available/i.test(en) && Prefs.win && Prefs.win.page !== 35 ? I18n.t("Update Center") : ""
        if (shown) pulse.restart(); else { shown = true; turn.restart() }
        life = 1; lifeA.stop(); lifeA.duration = Math.max(2600, Math.min(6500, 1800 + t.length * 55)) * (action !== "" ? 2 : 1); lifeA.start()
    }
    property real life: 1
    NumberAnimation { id: lifeA; target: to; property: "life"; to: 0; paused: running && hov.hovered; onFinished: to.hide() }
    function hide() { shown = false; if (Prefs.win) Prefs.win.status = ""; gone() }
    width: card.width; height: card.height
    property real p: shown ? 1 : 0
    Behavior on p { NumberAnimation { duration: to.shown ? 520 : 240; easing.type: to.shown ? Easing.OutBack : Easing.InCubic; easing.overshoot: 1.3 } }
    visible: p > 0.01
    opacity: Math.min(1, p * 1.6)
    transform: Translate { y: (1 - to.p) * 70 }
    Rectangle {
        id: card
        width: row.width + 26; height: 58; radius: M3.sq ? 0 : M3.rk * 29
        Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        color: M3.surfaceHighest; border.width: 1; border.color: M3.alpha(M3.primary, 0.35)
        HoverHandler { id: hov }
        MouseArea { anchors.fill: parent; onClicked: to.hide() }
        SequentialAnimation { id: pulse; NumberAnimation { target: card; property: "scale"; to: 1.035; duration: 90 } NumberAnimation { target: card; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack } }
        Row {
            id: row
            x: 9; anchors.verticalCenter: parent.verticalCenter; spacing: 13
            Item { width: 40; height: 40
                Blob { id: bl; anchors.fill: parent; kind: Prefs.accentShape; color: to.icon === "error" ? M3.errorContainer : M3.primary }
                RotationAnimation { id: turn; target: bl; property: "rotation"; from: -120; to: 0; duration: 900; easing.type: Easing.OutBack }
                Icon { anchors.centerIn: parent; name: to.icon; glyph: "\uf00c"; size: 20; color: to.icon === "error" ? M3.inkErrorC : M3.inkPrimary } }
            Column { anchors.verticalCenter: parent.verticalCenter; spacing: 3
                T { text: to.text; width: Math.min(implicitWidth, 420); elide: Text.ElideRight; font.pixelSize: 14; font.weight: Font.DemiBold; color: M3.ink }
                Rectangle { width: Math.max(4, parent.width * to.life); height: 3; radius: 1.5; color: to.icon === "error" ? M3.error : M3.primary; opacity: 0.75 } }
            Btn { visible: to.action !== ""; anchors.verticalCenter: parent.verticalCenter; primary: true; text: to.action; onClicked: { to.acted(); to.hide() } }
            Item { width: 1; height: 1 }
        }
    }
}
