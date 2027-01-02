import QtQuick

// V8.20: the Wi-Fi card of the bar: the network you are on, the others with a field for the password under the one you pick, and
// the connection in numbers (WifiSvc.qml does the work).
Item {
    id: wi
    property var bp: null
    readonly property var ph: [nets.implicitHeight, det.implicitHeight, vpn.implicitHeight, hot.implicitHeight]
    implicitHeight: ph[bp ? bp.tab : 0] || 240
    Component.onCompleted: { WifiSvc.users++; WifiSvc.msg = ""; WifiSvc.askFor = "" }
    Component.onDestruction: { WifiSvc.users = Math.max(0, WifiSvc.users - 1); WifiSvc.askFor = "" }
    readonly property var now: WifiSvc.now
    readonly property bool wire: !now && !!WifiSvc.info.ip && !WifiSvc.info.wifi
    readonly property var rest: WifiSvc.nets.filter(function(n) { return !n.active })
    function bars(s) { return s > 66 ? "wifi" : (s > 33 ? "wifi_2_bar" : "wifi_1_bar") }
    StatsHold { on: wi.bp.open && det.on }

    CardPage {
        id: nets
        bp: wi.bp; nth: 0
        implicitHeight: networksY + (ls.visible ? ls.implicitHeight + 10 : 0) + erH + (none ? 150 : 0); height: implicitHeight
        readonly property bool none: WifiSvc.radio && WifiSvc.nets.length === 0 && !wi.wire
        readonly property real networksY: hero.height + (wi.wire ? radioRow.height + 8 : 0)
        readonly property real erH: er.visible ? er.implicitHeight + 10 : 0
        Rectangle {
            id: hero
            readonly property bool big: WifiSvc.radio && !!wi.now
            width: parent.width; height: 84; radius: Look.sq ? 0 : Look.rk * 30; color: big || wi.wire ? wi.bp.cont : wi.bp.chip; Behavior on color { ColorAnimation { duration: 220 } }
            Item { id: hi; x: 14; anchors.verticalCenter: parent.verticalCenter; width: 58; height: 58
                WavyArc { visible: hero.big; anchors.fill: parent; anchors.margins: -5; value: wi.now ? wi.now.signal / 100 : 0; moving: wi.bp.open && nets.on; thick: 3.5; color: wi.bp.acc; track: Look.veil(0.12) }
                Blob { anchors.centerIn: parent; width: hero.big ? 44 : 54; height: width; kind: hero.big || wi.wire ? Look.shape : "circle"; color: hero.big || wi.wire ? wi.bp.acc : wi.bp.cont }
                MIcon { anchors.centerIn: parent; size: 22; name: wi.wire ? "lan" : (WifiSvc.radio ? (wi.now ? wi.bars(wi.now.signal) : "wifi") : "wifi_off"); glyph: ""; color: hero.big || wi.wire ? wi.bp.ink : wi.bp.inkCont } }
            Column { anchors.left: hi.right; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 1
                width: parent.width - x - (wi.wire ? 16 : sw.width + (rs.visible ? rs.width + 10 : 0) + 24)
                Text { width: parent.width; elide: Text.ElideRight; text: hero.big ? wi.now.ssid : (wi.wire ? Tr.t("Cable") : "Wi-Fi"); color: hero.big || wi.wire ? wi.bp.inkCont : wi.bp.fg; font.family: Fonts.main; font.pixelSize: 17; font.weight: Font.Bold }
                Text { width: parent.width; elide: Text.ElideRight; text: wi.wire ? Tr.t("Connected") : WifiSvc.busyFor !== "" ? Tr.t("Connecting…") : hero.big ? Tr.t("Connected") + "  ·  " + wi.now.signal + "%" : (WifiSvc.radio ? Tr.t("Not connected") : Tr.t("Off")); color: wi.bp.dim; font.family: Fonts.main; font.pixelSize: 12 } }
        }
        Item {
            id: radioRow
            visible: wi.wire
            y: hero.height + 8; width: parent.width; height: 48
            MIcon { x: 14; anchors.verticalCenter: parent.verticalCenter; size: 20; name: "wifi"; glyph: ""; color: wi.bp.dim }
            Text { x: 46; anchors.verticalCenter: parent.verticalCenter; text: "Wi-Fi"; color: wi.bp.fg; font.family: Fonts.main; font.pixelSize: 14 }
        }
        Item {
            parent: wi.wire ? radioRow : hero
            anchors.fill: parent
            Rectangle { id: rs; visible: WifiSvc.radio; anchors.right: sw.left; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; width: 38; height: 38; radius: Look.sq ? 0 : Look.rk * 19; color: rsm.containsMouse ? Look.veil(0.1) : "transparent"
                MIcon { anchors.centerIn: parent; size: 19; name: "refresh"; glyph: ""; color: wi.bp.dim; RotationAnimation on rotation { id: spin; running: false; from: 0; to: 360; duration: 900; easing.type: Easing.OutCubic } }
                MouseArea { id: rsm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { spin.restart(); WifiSvc.rescan() } } }
            CardSwitch { id: sw; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; bp: wi.bp; on: WifiSvc.radio; onFlipped: WifiSvc.power(!WifiSvc.radio) }
        }
        CardList { id: ls; y: nets.networksY + 10 + nets.erH; width: parent.width; bp: wi.bp; maxH: 342 - nets.networksY - nets.erH; visible: WifiSvc.radio && WifiSvc.nets.length > 0
            Repeater { model: wi.rest
                delegate: CardRow {
                    id: nr
                    required property var modelData
                    required property int index
                    readonly property bool asking: WifiSvc.askFor === modelData.ssid
                    bp: wi.bp; nth: index; icon: wi.bars(modelData.signal); name: modelData.ssid; busy: WifiSvc.busyFor === modelData.ssid
                    sub: busy ? Tr.t("Connecting…") : (modelData.known ? Tr.t("Saved") : (modelData.secure ? "" : Tr.t("No password")))
                    acts: (modelData.known ? [["delete", "drop", true]] : []).concat(modelData.secure && !modelData.known ? [["lock", "pick", false, true]] : [])
                    extra: asking ? 54 : 0
                    onHit: WifiSvc.pick(modelData); onAct: function(k) { if (k === "drop") WifiSvc.leave(modelData); else WifiSvc.pick(modelData) }
                    Rectangle { x: 8; width: parent.width - 16; height: 44; radius: Look.sq ? 0 : Look.rk * 22; color: Qt.rgba(0, 0, 0, 0.25); border.width: pf.activeFocus ? 2 : 0; border.color: wi.bp.acc
                        TextInput { id: pf; property bool see: false; x: 18; width: parent.width - 108; anchors.verticalCenter: parent.verticalCenter; echoMode: see ? TextInput.Normal : TextInput.Password; passwordCharacter: "•"; color: wi.bp.fg; font.family: Fonts.main; font.pixelSize: 14; clip: true; selectByMouse: true
                            text: WifiSvc.pw; onTextChanged: if (nr.asking && text !== WifiSvc.pw) WifiSvc.pw = text
                            readonly property bool want: nr.asking; onWantChanged: if (want) { WifiSvc.pw = ""; forceActiveFocus() } else if (activeFocus) wi.bp.grab()
                            Component.onCompleted: if (want) { WifiSvc.pw = ""; forceActiveFocus() }
                            Keys.onReturnPressed: if (text.length >= 8) WifiSvc.connect(nr.modelData, text)
                            Keys.onEnterPressed: if (text.length >= 8) WifiSvc.connect(nr.modelData, text)
                            Keys.onEscapePressed: WifiSvc.askFor = ""
                            Text { visible: pf.text === ""; text: Tr.t("Password"); color: wi.bp.dim; font: pf.font } }
                        MIcon { anchors.right: go.left; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; size: 18; name: pf.see ? "visibility_off" : "visibility"; glyph: ""; color: wi.bp.dim
                            MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: pf.see = !pf.see } }
                        Rectangle { id: go; anchors.right: parent.right; anchors.rightMargin: 5; anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; radius: Look.sq ? 0 : Look.rk * 17; color: pf.text.length >= 8 ? wi.bp.acc : wi.bp.cont; Behavior on color { ColorAnimation { duration: 160 } }
                            MIcon { anchors.centerIn: parent; size: 18; name: "arrow_forward"; glyph: ""; color: pf.text.length >= 8 ? wi.bp.ink : wi.bp.dim }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (pf.text.length >= 8) WifiSvc.connect(nr.modelData, pf.text) } } }
                } }
        }
        CardEmpty { visible: nets.none; anchors.centerIn: undefined; x: (parent.width - width) / 2; y: nets.networksY + 26; bp: wi.bp; icon: "wifi_find"; busy: true; text: Tr.t("Looking for networks…") }
        Text { id: er; visible: WifiSvc.msg !== ""; x: 8; y: nets.networksY + 8; width: parent.width - 16; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight; text: WifiSvc.msg; color: Look.bad; font.family: Fonts.main; font.pixelSize: 12 }
    }
    CardHotspot { id: hot; bp: wi.bp; nth: 3; live: on && wi.bp.open }
    CardVpn { id: vpn; bp: wi.bp; nth: 2; live: on && wi.bp.open }
    CardPage {
        id: det
        bp: wi.bp; nth: 1
        implicitHeight: 126 + Math.ceil(facts.length / 2) * 66 - 8; height: implicitHeight
        readonly property var facts: {
            const i = WifiSvc.info, l = []
            if (i.ip) l.push(["tag", Tr.t("Address"), i.ip])
            if (i.gw) l.push(["router", Tr.t("Router"), i.gw])
            if (i.freq) l.push(["cell_tower", Tr.t("Band"), (i.freq > 5900 ? "6 GHz" : i.freq > 4900 ? "5 GHz" : "2.4 GHz") + (i.rate ? "  ·  " + i.rate : "")])
            if (i.sec) l.push(["lock", Tr.t("Security"), i.sec])
            if (i.dns) l.push(["dns", "DNS", i.dns])
            if (i.mac) l.push(["memory", "MAC", i.mac])
            return l
        }
        function sp(b) { b = b || 0; return b >= 1048576 ? (b / 1048576).toFixed(1) + " MB/s" : Math.round(b / 1024) + " kB/s" }
        Row { spacing: 8
            Repeater { model: 2
                delegate: Rectangle { required property int index; readonly property real b: index === 0 ? (Stats.st.rx || 0) : (Stats.st.tx || 0); width: (det.width - 8) / 2; height: 118; radius: Look.sq ? 0 : Look.rk * 28; color: index === 0 ? wi.bp.cont : wi.bp.chip; clip: true
                    Sparkline { anchors.fill: parent; anchors.topMargin: 56; values: Stats.hist[index === 0 ? "rx" : "tx"] || []; peak: Math.max(65536, Math.max.apply(null, (Stats.hist[index === 0 ? "rx" : "tx"] || [0]).concat([0]))); color: wi.bp.acc }
                    MIcon { x: 16; y: 16; size: 18; name: index === 0 ? "south" : "north"; glyph: ""; color: wi.bp.acc }
                    Text { x: 40; y: 15; text: index === 0 ? Tr.t("Down") : Tr.t("Up"); color: wi.bp.dim; font.family: Fonts.main; font.pixelSize: 12 }
                    Text { x: 16; y: 36; text: det.sp(b); color: wi.bp.fg; font.family: Fonts.numbers; font.pixelSize: 19; font.weight: Font.Bold } } } }
        Grid { y: 126; columns: 2; spacing: 8
            Repeater { model: det.facts
                delegate: Rectangle { required property var modelData; width: (det.width - 8) / 2; height: 58; radius: Look.sq ? 0 : Look.rk * 20; color: wi.bp.chip
                    MIcon { x: 13; y: 11; size: 15; name: modelData[0]; glyph: ""; color: wi.bp.acc }
                    Text { x: 34; y: 10; text: modelData[1]; color: wi.bp.dim; font.family: Fonts.main; font.pixelSize: 11 }
                    Text { x: 13; y: 31; width: parent.width - 22; elide: Text.ElideRight; text: modelData[2]; color: wi.bp.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold } } } }
    }
}
