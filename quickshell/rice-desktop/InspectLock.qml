import QtQuick

// V8.10: Edit mode, the lock screen: what the music and the notifications, your name, and the picture behind can do.
// part: side | user | back ("" too). get / set as in InspectClock.qml, with rice-lock's own names.
Column {
    id: il
    property var pal: null
    property string part: "back"
    property var get: function(k, d) { return d }
    property var set: function(k, v, live) { }
    property int rev: 0
    property bool busy: false                 // rice-depth is getting its models
    signal setup()
    function g(k, d) { rev; return get(k, d) }
    spacing: 10

    component Head: Text { color: il.pal.fg; font.family: Fonts.main; font.pixelSize: 17; font.weight: Font.DemiBold; bottomPadding: 4 }
    component Sw: Rectangle {
        id: sw
        property string name: ""
        property string sub: ""
        property string icon: ""
        property bool on: false
        signal hit()
        width: il.width; height: 64; radius: Look.sq ? 0 : Look.rk * 22; color: swm.containsMouse ? il.pal.cardHi : il.pal.card
        Behavior on color { ColorAnimation { duration: 160 } }
        Rectangle { x: 12; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40; radius: Look.sq ? 0 : Look.rk * (sw.on ? 14 : 20); color: sw.on ? il.pal.primary : il.pal.container; Behavior on radius { NumberAnimation { duration: 280; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 180 } }
            MIcon { anchors.centerIn: parent; size: 19; name: sw.icon; glyph: ""; color: sw.on ? il.pal.inkPrimary : il.pal.inkContainer } }
        Column { x: 64; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 80; spacing: 1
            Text { width: parent.width; elide: Text.ElideRight; text: sw.name; color: il.pal.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
            Text { width: parent.width; elide: Text.ElideRight; text: sw.sub; color: il.pal.dim; font.family: Fonts.main; font.pixelSize: 11 } }
        MouseArea { id: swm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); sw.hit() } }
    }
    function flip(k, d) { il.set(k, !(il.g(k, d) === true), false) }
    function onOff(k, d) { return il.g(k, d) === true ? Tr.t("On") : Tr.t("Off") }

    Head { visible: il.part === "side"; text: Tr.t("Music and notifications") }
    Sw { visible: il.part === "side"; icon: "music_note"; name: Tr.t("Music"); on: il.g("media", true) === true; sub: il.onOff("media", true); onHit: il.flip("media", true) }
    Sw { visible: il.part === "side"; icon: "notifications"; name: Tr.t("Notifications"); on: il.g("notifications", true) === true; sub: Tr.t("Only which app and how many"); onHit: il.flip("notifications", true) }
    Row { visible: il.part === "side"; spacing: 8
        Repeater { model: [["left", Tr.t("On the left")], ["right", Tr.t("On the right")]]
            delegate: Rectangle { required property var modelData; readonly property bool on: il.g("d_side", "left") === modelData[0]
                width: (il.width - 8) / 2; height: 96; radius: Look.sq ? 0 : Look.rk * (on ? 28 : 18); color: on ? il.pal.container : il.pal.card; border.width: on ? 2 : 0; border.color: il.pal.primary
                Behavior on radius { NumberAnimation { duration: 280; easing.type: Easing.OutBack } }
                Rectangle { x: 16; y: 12; width: parent.width - 32; height: 48; radius: 10; color: Qt.rgba(0, 0, 0, 0.3)
                    Column { x: modelData[0] === "left" ? 6 : parent.width - 40; y: 16; spacing: 3
                        Rectangle { width: 34; height: 5; radius: 2.5; color: il.pal.dim } Rectangle { width: 34; height: 18; radius: 5; color: il.pal.primary } } }
                Text { anchors.horizontalCenter: parent.horizontalCenter; y: 68; text: modelData[1]; color: parent.on ? il.pal.inkContainer : il.pal.dim; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); il.set("d_side", modelData[0], false) } } } } }

    Head { visible: il.part === "user"; text: Tr.t("You") }
    Sw { visible: il.part === "user"; icon: "person"; name: Tr.t("Your picture"); on: il.g("avatar", true) === true; sub: il.onOff("avatar", true); onHit: il.flip("avatar", true) }
    Sw { visible: il.part === "user"; icon: "power_settings_new"; name: Tr.t("Power button"); on: il.g("power", true) === true; sub: Tr.t("Sleep, restart and shut down"); onHit: il.flip("power", true) }
    Sw { visible: il.part === "user"; icon: "waving_hand"; name: Tr.t("Greeting"); on: il.g("greeting", true) === true; sub: Tr.t("Above the password"); onHit: il.flip("greeting", true) }

    Head { visible: il.part === "back"; text: Tr.t("Picture") }
    Sw { visible: il.part === "back"; icon: "layers"; name: Tr.t("Depth"); on: il.g("depth", true) === true && Depth.why !== "setup"
        sub: il.busy ? Tr.t("Getting it (about 300 MB) ...") : Depth.why === "setup" ? Tr.t("Click to get it (about 300 MB, once)") : (Depth.on ? Tr.t("The clock stands behind what is in front") : Tr.t("This wallpaper has nothing in front"))
        onHit: { if (Depth.why === "setup") { if (!il.busy) il.setup() } else il.flip("depth", true) } }
    Sw { visible: il.part === "back"; icon: "calendar_today"; name: Tr.t("Day and weather"); on: il.g("date", true) === true; sub: il.onOff("date", true); onHit: il.flip("date", true) }
    Item { visible: il.part === "back"; width: il.width; height: 66
        Text { x: 4; y: 2; text: Tr.t("Darker"); color: il.pal.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
        Rectangle { y: 26; width: parent.width; height: 34; radius: Look.sq ? 0 : Look.rk * 17; color: il.pal.card
            property real v: Number(il.g("d_dim", 0.08))
            Rectangle { height: parent.height; radius: parent.radius; color: il.pal.primary; width: 34 + (parent.width - 34) * Math.min(1, parent.v / 0.6) }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; preventStealing: true
                function go(x, l) { il.set("d_dim", Math.round(0.6 * Math.max(0, Math.min(1, (x - 17) / (width - 34))) * 100) / 100, l) }
                onPressed: function(m) { go(m.x, true) } onPositionChanged: function(m) { if (pressed) go(m.x, true) } onReleased: function(m) { go(m.x, false) } } } }
}
