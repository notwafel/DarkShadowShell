import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Polkit
import QtQuick

// V9.1.8: the window for the administrator's password (polkit), in the shell's own look: what wants it, in a card that pours out in the
// middle, your password as a row of shapes, a shake when it is wrong. The password goes straight to polkit: it is kept
// nowhere, written nowhere, and the field is empty the moment it is sent. Esc says no.
Scope {
    id: ask
    readonly property bool registered: agent.isRegistered
    readonly property bool busy: agent.isActive
    PolkitAgent {
        id: agent
        path: "/org/darkshadowshell/PolicyKit1/AuthenticationAgent"
        onAuthenticationRequestStarted: { win.begin() }
    }
    readonly property var flow: agent.flow
    // it ended without us (the program that asked is gone, somebody else answered)
    // (the good news of the flow arrives together with this: a moment, so that the check mark is seen)
    onBusyChanged: if (!busy) endT.restart(); else endT.stop()
    Timer { id: endT; interval: 60; onTriggered: if (win.open && !win.done) win.close() }
    Connections {
        target: ask.flow
        ignoreUnknownSignals: true
        function onAuthenticationFailed() { win.wrong() }
        function onAuthenticationRequestCancelled() { win.close() }
        function onIsResponseRequiredChanged() { if (ask.flow && ask.flow.isResponseRequired) win.ready() }
    }

    PanelWindow {
        id: win
        screen: Mon.screen
        property bool open: false
        property bool done: false                    // it was right: the check mark, then it goes
        property string state: "wait"               // wait (polkit gets ready) | type | check
        property string note: ""
        // kept while it goes away: the flow is gone by then
        property string message: ""
        property string action: ""
        property string who: ""
        property bool details: false
        property bool secret: true
        property int tries: 0
        function begin() {
            const f = ask.flow; if (!f) return
            // (not through the Connections: the agent lets go of the flow before it says so)
            f.authenticationSucceeded.connect(win.good)
            message = f.message || Tr.t("A program wants to do something only the administrator may"); action = f.actionId || ""
            // several administrators: you are the one at the keyboard
            const u = Quickshell.env("USER") || ""; for (const x of f.identities) if (!x.isGroup && x.string === u && f.selectedIdentity !== x) { f.selectedIdentity = x; break }
            const i = f.selectedIdentity; who = i ? (i.displayName || i.string || "") : ""
            done = false; note = ""; tries = 0; details = false; pw.text = ""; state = f.isResponseRequired ? "type" : "wait"
            open = true; Sfx.play("intro/tip"); focusT.restart()
        }
        function ready() { const f = ask.flow; secret = !f.responseVisible; if (state !== "type") { state = "type"; pw.text = "" } focusT.restart() }
        function send() { const f = ask.flow; if (state !== "type" || !f || pw.text === "") return; const v = pw.text; state = "check"; pw.text = ""; note = ""; f.submit(v) }
        function wrong() { tries++; note = Tr.t("That is not the password"); state = "wait"; Sfx.play("switch-off"); shake.restart() }
        function good() { if (!open || done) return; done = true; state = "check"; note = ""; Sfx.play("done"); byeT.restart() }
        function close() { open = false; pw.text = "" }
        function no() { const f = ask.flow; pw.text = ""; if (f && !f.isCompleted) f.cancelAuthenticationRequest(); close() }
        Timer { id: byeT; interval: 620; onTriggered: win.close() }
        Timer { id: focusT; interval: 40; onTriggered: pw.forceActiveFocus() }

        property real t: 0
        onOpenChanged: { tA.stop(); tA.to = open ? 1 : 0; tA.duration = Look.ms(open ? 520 : 240); tA.start() }
        NumberAnimation { id: tA; target: win; property: "t" }
        readonly property real soft: 1 - Math.pow(1 - Math.max(0, Math.min(1, t)), 4)
        visible: open || t > 0.01
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "rice-askpass"
        WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        NPal { id: pal; theme: "shell"; alpha: Math.max(0.94, Look.panel); cardAlpha: 1 }

        // the rest of the screen steps back; a click there does nothing (a password window should not close by accident)
        Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.62 * win.soft); MouseArea { anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.AllButtons; onClicked: nudge.restart() } }
        SequentialAnimation { id: nudge; NumberAnimation { target: card; property: "bump"; to: 1; duration: 90 } NumberAnimation { target: card; property: "bump"; to: 0; duration: 340; easing.type: Easing.OutBack } }
        SequentialAnimation { id: shake
            loops: 1
            NumberAnimation { target: card; property: "sx"; to: -14; duration: 50 } NumberAnimation { target: card; property: "sx"; to: 12; duration: 70 }
            NumberAnimation { target: card; property: "sx"; to: -8; duration: 65 } NumberAnimation { target: card; property: "sx"; to: 0; duration: 180; easing.type: Easing.OutBack } }

        Shadow { anchors.fill: card; radius: card.radius; opacity: card.opacity; on: Look.shadows; size: Look.shadowSize * 1.4; strength: Look.shadowStrength }
        Rectangle {
            id: card
            property real bump: 0
            property real sx: 0
            width: 460; height: col.implicitHeight + 48
            Behavior on height { enabled: win.t > 0.9; NumberAnimation { duration: Look.ms(300); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.emph } }
            x: (win.width - width) / 2 + sx; y: (win.height - height) / 2 + (1 - win.soft) * 46
            radius: Look.sq ? 0 : Look.rk * 36; color: pal.surface; border.width: 1; border.color: pal.line; opacity: Math.min(1, win.t * 2.2); Fog { under: parent } Skin { r: parent.radius }
            scale: (win.open ? 0.88 + 0.12 * win.soft : 0.94 + 0.06 * win.soft) + 0.012 * bump
            Frame { visible: Look.sq && Look.frameIn > 0 }
            MouseArea { anchors.fill: parent; onClicked: pw.forceActiveFocus() }
            Column {
                id: col
                x: 28; y: 24; width: parent.width - 56; spacing: 16
                // the sign: it turns slowly, stands still while polkit checks, and becomes a check mark
                Item {
                    width: parent.width; height: 92
                    Item { anchors.horizontalCenter: parent.horizontalCenter; width: 92; height: 92; scale: 0.5 + 0.5 * Math.min(1, win.soft * 1.05)
                        WavyArc { anchors.fill: parent; visible: win.state === "check" && !win.done; value: 0.3; moving: visible; thick: 4; color: pal.primary; track: Qt.rgba(pal.primary.r, pal.primary.g, pal.primary.b, 0.15)
                            RotationAnimator on rotation { from: 0; to: 360; duration: 1100; loops: Animation.Infinite; running: win.state === "check" && win.open } }
                        Blob { id: sign; anchors.centerIn: parent; width: win.state === "check" && !win.done ? 66 : 84; height: width; kind: win.done ? "sun" : Look.shape; color: win.done ? pal.primary : (win.tries > 0 && win.note !== "" ? Look.bad : pal.container)
                            Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 220 } }
                            SlowSpin { turn: 360; period: 26000; running: win.open } }
                        MIcon { anchors.centerIn: parent; size: 34; name: win.done ? "check" : "lock"; glyph: ""; color: win.done ? pal.inkPrimary : (win.tries > 0 && win.note !== "" ? "#410e0b" : pal.inkContainer) } }
                }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; text: win.done ? Tr.t("Allowed") : Tr.t("Your password, please"); color: pal.fg; font.family: Fonts.main; font.pixelSize: 23; font.weight: Font.Bold }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 5; elide: Text.ElideRight; text: win.message; textFormat: Text.PlainText; color: pal.dim; font.family: Fonts.main; font.pixelSize: 13; lineHeight: 1.15 }
                // the password: a shape for every letter, they pop in
                Rectangle {
                    width: parent.width; height: 56; radius: Look.sq ? 0 : Look.rk * 28; color: pal.card; border.width: 2; border.color: win.note !== "" ? Look.bad : (pw.activeFocus && win.state === "type" ? pal.primary : "transparent"); clip: true
                    Behavior on border.color { ColorAnimation { duration: 180 } }
                    TextInput {
                        id: pw
                        anchors.fill: parent; anchors.leftMargin: 24; anchors.rightMargin: 60; verticalAlignment: TextInput.AlignVCenter; clip: true
                        // the letters themselves are never drawn while they are secret
                        opacity: see.on || !win.secret ? 1 : 0; echoMode: see.on || !win.secret ? TextInput.Normal : TextInput.NoEcho
                        color: pal.fg; font.family: Fonts.main; font.pixelSize: 16; selectionColor: pal.primary; selectedTextColor: pal.inkPrimary; maximumLength: 512
                        readOnly: win.state === "check" || win.done
                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                        onTextChanged: if (text !== "") win.note = ""
                        Keys.onReturnPressed: win.send(); Keys.onEnterPressed: win.send(); Keys.onEscapePressed: win.no()
                    }
                    Row {
                        id: dots
                        visible: pw.opacity === 0; anchors.verticalCenter: parent.verticalCenter; spacing: 7
                        x: Math.min(24, parent.width - 66 - width)
                        readonly property var kinds: ["cookie", "clover", "sun", "circle", "flower", "cookie4", "softburst", "square"]
                        Repeater { model: pw.length
                            Blob { required property int index; width: 17; height: 17; kind: dots.kinds[index % 8]; color: index % 3 === 1 ? pal.dim : pal.primary; scale: 0; Component.onCompleted: scale = 1
                                Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack; easing.overshoot: 2.6 } } } }
                    }
                    Text { x: 24; anchors.verticalCenter: parent.verticalCenter; visible: pw.length === 0; color: win.note !== "" ? Look.bad : pal.dim; font.family: Fonts.main; font.pixelSize: 14
                        text: win.done ? "" : win.note !== "" ? win.note : (win.state === "check" ? Tr.t("Checking ...") : (win.who !== "" ? Tr.t("Password of %1").replace("%1", win.who) : Tr.t("Password"))) }
                    MIcon { id: see; property bool on: false; visible: win.secret; anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; size: 20; name: on ? "visibility_off" : "visibility"; glyph: ""; color: pal.dim
                        MouseArea { anchors.fill: parent; anchors.margins: -10; cursorShape: Qt.PointingHandCursor; onClicked: { see.on = !see.on; pw.forceActiveFocus() } }
                        Connections { target: win; function onOpenChanged() { see.on = false } } }
                }
                Text { visible: ask.flow && ask.flow.supplementaryMessage !== "" && win.note === ""; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; textFormat: Text.PlainText; text: ask.flow ? ask.flow.supplementaryMessage : ""; color: ask.flow && ask.flow.supplementaryIsError ? Look.bad : pal.dim; font.family: Fonts.main; font.pixelSize: 12 }
                // what exactly it is, for who wants to know
                Text { visible: win.details; width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WrapAnywhere; textFormat: Text.PlainText; text: win.action; color: pal.dim; font.family: Fonts.numbers; font.pixelSize: 11 }
                Row {
                    width: parent.width; spacing: 10
                    Rectangle { width: 52; height: 52; radius: Look.sq ? 0 : Look.rk * (dm.pressed ? 14 : 26); color: win.details || dm.containsMouse ? pal.cardHi : pal.card; Behavior on radius { NumberAnimation { duration: 180 } }
                        MIcon { anchors.centerIn: parent; size: 20; name: "info"; glyph: ""; color: pal.dim }
                        MouseArea { id: dm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("click"); win.details = !win.details; pw.forceActiveFocus() } } }
                    Rectangle { width: (parent.width - 72) / 2; height: 52; radius: Look.sq ? 0 : Look.rk * (nm.pressed ? 14 : 26); color: nm.containsMouse ? pal.cardHi : pal.card; Behavior on radius { NumberAnimation { duration: 180 } }
                        Text { anchors.centerIn: parent; text: Tr.t("No"); color: pal.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
                        MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.no() } }
                    Rectangle { readonly property bool can: win.state === "type" && pw.length > 0; width: (parent.width - 72) / 2; height: 52; radius: Look.sq ? 0 : Look.rk * (ym.pressed ? 14 : (can ? 20 : 26)); color: pal.primary; opacity: can || win.done ? 1 : 0.4; Behavior on radius { NumberAnimation { duration: 260; easing.type: Easing.OutBack } } Behavior on opacity { NumberAnimation { duration: 180 } }
                        Text { anchors.centerIn: parent; text: Tr.t("Allow"); color: pal.inkPrimary; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
                        MouseArea { id: ym; anchors.fill: parent; enabled: parent.can; cursorShape: Qt.PointingHandCursor; onClicked: win.send() } }
                }
            }
        }
    }
}
