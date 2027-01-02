import QtQuick
import "Looks.js" as Looks

// V8.10: Edit mode, a clock is chosen (the desktop's or the lock screen's): its styles as live little clocks, its colors, its
// size. The panel only asks (get) and tells (set): the editor knows which clock it is.
Item {
    id: ic
    property var pal: null
    property bool lock: false                 // the lock screen's clock: only the drawn digits
    property string hh: "10"
    property string mm: "22"
    property var get: function(k, d) { return d }
    property var set: function(k, v, live) { }
    property int rev: 0                        // changes with every change: get() is asked again
    property int tab: 0
    readonly property var drawn: ["pen", "bubble", "glass", "fine", "rail", "beads"]
    readonly property string sty: { rev; return String(get("style", lock ? "pen" : "expressive")) }
    readonly property bool isDrawn: drawn.indexOf(sty) >= 0
    function g(k, d) { rev; return get(k, d) }
    implicitHeight: tabsRow.height + 18 + [st.implicitHeight, cl.implicitHeight, sz.implicitHeight][tab]
    Tabs { id: tabsRow; width: parent.width; tabs: [["style", Tr.t("Style")], ["palette", Tr.t("Color")], ["open_in_full", Tr.t("Size")]]; at: ic.tab; acc: ic.pal.primary; ink: ic.pal.inkPrimary; chip: ic.pal.card; dim: ic.pal.dim; onPicked: function(i) { ic.tab = i } }

    component Head: Text { color: ic.pal.dim; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.DemiBold; topPadding: 4 }
    component Tile: Rectangle {
        id: tl
        property bool on: false
        property string name: ""
        default property alias inside: box.data
        signal hit()
        width: 148; height: 104; radius: Look.sq ? 0 : Look.rk * (on ? 28 : 18); color: on ? ic.pal.container : (tm.containsMouse ? ic.pal.cardHi : ic.pal.card)
        border.width: on ? 2 : 0; border.color: ic.pal.primary
        Behavior on radius { NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.6 } } Behavior on color { ColorAnimation { duration: 160 } }
        scale: tm.pressed ? 0.95 : 1; Behavior on scale { NumberAnimation { duration: 120 } }
        Item { id: box; width: parent.width; height: parent.height - 28 }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 27; text: tl.name; color: tl.on ? ic.pal.inkContainer : ic.pal.dim; font.family: Fonts.main; font.pixelSize: 12; font.weight: Font.Medium }
        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); tl.hit() } }
    }
    component Pick: Row {
        id: pk
        property var options: []
        property string cur: ""
        signal chosen(string v)
        spacing: 6
        Repeater { model: pk.options
            delegate: Rectangle { required property var modelData; readonly property bool on: pk.cur === modelData[0]
                width: (ic.width - 6 * (pk.options.length - 1)) / pk.options.length; height: 42; radius: Look.sq ? 0 : Look.rk * (on ? 21 : 13); color: on ? ic.pal.primary : (pm.containsMouse ? ic.pal.cardHi : ic.pal.card)
                Behavior on radius { NumberAnimation { duration: 280; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                Text { anchors.centerIn: parent; text: modelData[1]; color: parent.on ? ic.pal.inkPrimary : ic.pal.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold }
                MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); pk.chosen(modelData[0]) } } } }
    }
    component Sw: Rectangle {
        id: sw
        property string name: ""
        property string sub: ""
        property bool on: false
        property bool can: true
        signal hit()
        width: ic.width; height: 62; radius: Look.sq ? 0 : Look.rk * 20; color: ic.pal.card; opacity: can ? 1 : 0.5
        Column { x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 92; spacing: 1
            Text { width: parent.width; elide: Text.ElideRight; text: sw.name; color: ic.pal.fg; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.DemiBold }
            Text { width: parent.width; elide: Text.ElideRight; text: sw.sub; color: ic.pal.dim; font.family: Fonts.main; font.pixelSize: 11 } }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; width: 52; height: 32; radius: Look.sq ? 0 : Look.rk * 16; color: sw.on ? ic.pal.primary : ic.pal.cardHi; Behavior on color { ColorAnimation { duration: 180 } }
            Rectangle { width: sw.on ? 24 : 16; height: width; radius: Look.sq ? 0 : Look.rk * width / 2; anchors.verticalCenter: parent.verticalCenter; x: sw.on ? 24 : 8; color: sw.on ? ic.pal.inkPrimary : ic.pal.dim
                Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutBack } } Behavior on width { NumberAnimation { duration: 200 } } } }
        MouseArea { anchors.fill: parent; enabled: sw.can; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); sw.hit() } }
    }
    component Slide: Item {
        id: sl
        property string name: ""
        property real lo: 0
        property real hi: 1
        property real v: 0
        property var show: function(x) { return Math.round(x * 100) + "%" }
        signal moved(real x, bool live)
        width: ic.width; height: 66
        property real live: v
        onVChanged: if (!sm.pressed) live = v
        Text { x: 4; y: 2; text: sl.name; color: ic.pal.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
        Text { anchors.right: parent.right; anchors.rightMargin: 4; y: 2; text: sl.show(sl.live); color: ic.pal.dim; font.family: Fonts.numbers; font.pixelSize: 13; font.weight: Font.DemiBold }
        Rectangle { y: 26; width: parent.width; height: 34; radius: Look.sq ? 0 : Look.rk * 17; color: ic.pal.card; clip: true
            Rectangle { height: parent.height; radius: Look.sq ? 0 : Look.rk * (sm.pressed ? 11 : 17); color: ic.pal.primary; width: 34 + (parent.width - 34) * Math.max(0, Math.min(1, (sl.live - sl.lo) / (sl.hi - sl.lo))); Behavior on radius { NumberAnimation { duration: 180 } }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; width: 4; height: 14; radius: 2; color: ic.pal.inkPrimary; opacity: 0.6 } }
            MouseArea { id: sm; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; preventStealing: true
                function at(x) { return sl.lo + (sl.hi - sl.lo) * Math.max(0, Math.min(1, (x - 17) / (width - 34))) }
                onPressed: function(m) { sl.live = at(m.x); sl.moved(sl.live, true) }
                onPositionChanged: function(m) { if (pressed) { sl.live = at(m.x); sl.moved(sl.live, true) } }
                onReleased: sl.moved(sl.live, false) } }
    }

    Column {
        id: st
        visible: ic.tab === 0
        y: tabsRow.height + 18; width: parent.width; spacing: 10
        Head { text: Tr.t("Drawn digits") }
        Grid { columns: 2; spacing: 8
            Repeater { model: [["pen", Tr.t("Line")], ["bubble", Tr.t("Bubble")], ["glass", Tr.t("Glass")], ["fine", Tr.t("Hair")], ["rail", Tr.t("Rail")], ["beads", Tr.t("Beads")]]
                delegate: Tile { required property var modelData; width: (ic.width - 8) / 2; on: ic.sty === modelData[0]; name: modelData[1]; onHit: ic.set("style", modelData[0], false)
                    Digits { anchors.centerIn: parent; live: false; text: ic.hh + ic.mm; opacity: modelData[0] === "glass" ? 0.4 : 1; layer.enabled: modelData[0] === "glass"; look: modelData[0] === "pen" ? "line" : modelData[0] === "glass" ? "bubble" : modelData[0]; size: 44; tall: 1.7; points: 36; colA: ic.pal.primary; colB: ic.pal.fg } } } }
        Head { visible: !ic.lock; text: Tr.t("Letters") }
        Grid { visible: !ic.lock; columns: 2; spacing: 8
            Repeater { model: ic.lock ? [] : [["expressive", Tr.t("Expressive")], ["stacked", Tr.t("Stacked")], ["shape", Tr.t("Shape")], ["analog", Tr.t("Analog")]]
                delegate: Tile { id: tt; required property var modelData; width: (ic.width - 8) / 2; on: ic.sty === modelData[0]; name: modelData[1]; onHit: ic.set("style", modelData[0], false)
                    readonly property string k: modelData[0]
                    Blob { visible: tt.k === "shape" || tt.k === "analog"; anchors.centerIn: parent; width: 60; height: 60; kind: tt.k === "shape" ? "cookie" : "cookie12"; color: tt.k === "shape" ? ic.pal.primary : ic.pal.cardHi
                        Rectangle { visible: tt.k === "analog"; x: 28; y: 14; width: 4; height: 18; radius: 2; color: ic.pal.primary }
                        Rectangle { visible: tt.k === "analog"; x: 28; y: 28; width: 16; height: 4; radius: 2; color: ic.pal.fg } }
                    Row { visible: tt.k === "expressive"; anchors.centerIn: parent; spacing: 4
                        Text { text: ic.hh; color: ic.pal.primary; font.family: Fonts.numbers; font.pixelSize: 38; font.weight: Font.Black }
                        Text { text: ic.mm; color: ic.pal.fg; font.family: Fonts.numbers; font.pixelSize: 38; font.weight: Font.Black } }
                    Column { visible: tt.k === "stacked" || tt.k === "shape"; anchors.centerIn: parent; spacing: tt.k === "shape" ? -7 : -12
                        Text { text: ic.hh; color: tt.k === "shape" ? ic.pal.inkPrimary : ic.pal.primary; font.family: Fonts.numbers; font.pixelSize: tt.k === "shape" ? 20 : 34; font.weight: Font.Black }
                        Text { text: ic.mm; color: tt.k === "shape" ? ic.pal.inkPrimary : ic.pal.fg; font.family: Fonts.numbers; font.pixelSize: tt.k === "shape" ? 20 : 34; font.weight: Font.Black } } } } }
        Head { visible: !ic.lock; text: Tr.t("Shapes and rings") }
        WPal { id: wp }
        Grid { visible: !ic.lock; columns: 2; spacing: 8
            Repeater { model: ic.lock || !ic.visible ? [] : Looks.more("clock")
                delegate: Tile { id: nt; required property var modelData; width: (ic.width - 8) / 2; on: ic.sty === modelData[0]; name: Tr.t(modelData[1]); onHit: ic.set("style", modelData[0], false)
                    Loader { anchors.centerIn: parent; anchors.verticalCenterOffset: 4; asynchronous: true; scale: item ? Math.min(66 / Math.max(1, item.natH), (nt.width - 26) / Math.max(1, item.natW)) : 1; width: item ? item.natW : 0; height: item ? item.natH : 0
                        sourceComponent: ClockWidget { clockStyle: nt.modelData[0]; pal: wp; behind: false; bw: 1920; bh: 1080 } } } } }
    }
    Column {
        id: cl
        visible: ic.tab === 1
        y: tabsRow.height + 18; width: parent.width; spacing: 10
        Head { text: Tr.t("Color of the digits") }
        Repeater { model: [["accent", Tr.t("Hours in your color")], ["full", Tr.t("All in your color")], ["white", Tr.t("White")]]
            delegate: Rectangle { required property var modelData; readonly property bool on: ic.g("tint", "accent") === modelData[0]
                width: ic.width; height: 64; radius: Look.sq ? 0 : Look.rk * (on ? 32 : 20); color: on ? ic.pal.container : (cm.containsMouse ? ic.pal.cardHi : ic.pal.card); border.width: on ? 2 : 0; border.color: ic.pal.primary; opacity: ic.isDrawn ? 1 : 0.5
                Behavior on radius { NumberAnimation { duration: 280; easing.type: Easing.OutBack } } Behavior on color { ColorAnimation { duration: 160 } }
                Digits { x: 20; anchors.verticalCenter: parent.verticalCenter; live: false; text: ic.hh + ic.mm; look: ic.sty === "glass" ? "bubble" : ic.isDrawn && ic.sty !== "pen" ? ic.sty : "line"; size: 32; tall: 1.6; points: 30; colA: modelData[0] === "white" ? ic.pal.fg : ic.pal.primary; colB: modelData[0] === "full" ? ic.pal.primary : ic.pal.fg }
                Text { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; color: on ? ic.pal.inkContainer : ic.pal.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.Medium }
                MouseArea { id: cm; anchors.fill: parent; enabled: ic.isDrawn; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); ic.set("tint", modelData[0], false) } } } }
        Text { visible: !ic.isDrawn; width: parent.width; wrapMode: Text.WordWrap; text: Tr.t("The drawn digits have these; the others follow your theme"); color: ic.pal.dim; font.family: Fonts.main; font.pixelSize: 12 }
        Item { width: 1; height: 2 }
        // behind the person in the wallpaper
        Sw { name: Tr.t("Behind the person"); can: ic.isDrawn && Depth.why !== "setup"; on: can && ic.g("depth", true) === true; onHit: ic.set("depth", !on, false)
            sub: Depth.why === "setup" ? Tr.t("Turn it on in Settings > Lock screen first") : (Depth.on ? Tr.t("The clock stands behind what is in front") : Tr.t("This wallpaper has nothing in front")) }
    }
    Column {
        id: sz
        visible: ic.tab === 2
        y: tabsRow.height + 18; width: parent.width; spacing: 10
        Head { text: Tr.t("Layout") }
        Pick { visible: ic.isDrawn; options: [["row", Tr.t("In a row")], ["stack", Tr.t("Hours on top")]]; cur: ic.g("stack", false) === true ? "stack" : "row"; onChosen: function(v) { ic.set("stack", v === "stack", false) } }
        Slide { name: Tr.t("Size"); lo: ic.lock ? 0.1 : 0.4; hi: ic.lock ? 0.8 : 3; v: Number(ic.g("size", ic.lock ? 0.32 : 1)); onMoved: function(x, l) { ic.set("size", Math.round(x * 1000) / 1000, l) } }
        Slide { visible: ic.isDrawn; name: ic.lock ? Tr.t("Stretch") : Tr.t("Height"); lo: 0.9; hi: ic.lock ? 3.6 : 6; v: Number(ic.g("tall", 2)); show: function(x) { return x.toFixed(1) + "×" } onMoved: function(x, l) { ic.set("tall", Math.round(x * 100) / 100, l) } }
        Slide { visible: !ic.lock && ["expressive", "stacked", "digital", "line", "pixel"].indexOf(ic.sty) >= 0; name: Tr.t("Height"); lo: 1; hi: 3; v: Number(ic.g("lift", 1)); show: function(x) { return x.toFixed(1) + "×" } onMoved: function(x, l) { ic.set("lift", Math.round(x * 100) / 100, l) } }
        Rectangle { visible: ic.lock || (ic.isDrawn && Depth.on); width: parent.width; height: 48; radius: Look.sq ? 0 : Look.rk * 24; color: am.containsMouse ? ic.pal.cardHi : ic.pal.card
            Row { anchors.centerIn: parent; spacing: 8
                MIcon { anchors.verticalCenter: parent.verticalCenter; size: 18; name: "auto_awesome"; glyph: ""; color: ic.pal.primary }
                Text { anchors.verticalCenter: parent.verticalCenter; text: Tr.t("Find a good place by itself"); color: ic.pal.fg; font.family: Fonts.main; font.pixelSize: 13; font.weight: Font.DemiBold } }
            MouseArea { id: am; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); ic.set("auto", true, false) } } }
    }
}
