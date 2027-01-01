import QtQuick
import "pets/boxes.js" as Boxes

// V10: the widget Companion (Looks.js has the names). An animal is a handful of pictures (pets/, made by hand, one for every part that
// moves): it breathes, blinks, turns its ears and its tail, looks where your pointer is, nods to your music and sleeps at night.
// A click: it jumps and is glad. Nothing moves while a window covers it.
LookBase {
    id: w
    parts: ({ "pet-cat": cat, "pet-dog": dog, "pet-bunny": bunny, "pet-panda": panda, "pet-penguin": penguin, "pet-ghost": ghost, "pet-fish": fish })
    component Num: T { kind: "number"; color: w.fg; font.weight: Font.Bold }
    // a part, on a sheet of 300 x 300; it turns by `a` on the point px, py of the sheet
    component Part: Image { id: pr; property string of: ""; property real px: 150; property real py: 150; property real a: 0; property real sx: 1; readonly property var b: Boxes.BOX[of] || [0, 0, 1, 1]
        x: b[0]; y: b[1]; width: b[2]; height: b[3]; sourceSize: Qt.size(b[2] * 1.5, b[3] * 1.5); smooth: true; asynchronous: true; source: of !== "" ? Qt.resolvedUrl("pets/" + of + ".svg") : ""
        transform: [Scale { origin.x: pr.px - pr.b[0]; xScale: pr.sx }, Rotation { origin.x: pr.px - pr.b[0]; origin.y: pr.py - pr.b[1]; angle: pr.a }] }
    // an eye that is closed: glad (an arch) or asleep (a bowl)
    component Lid: Canvas { property bool glad: false; property color c: "#2a2024"; width: 30; height: 18; onGladChanged: requestPaint(); onCChanged: requestPaint()
        onPaint: { const x = getContext("2d"); x.reset(); x.strokeStyle = w.rgb(c); x.lineWidth = 5; x.lineCap = "round"; x.beginPath(); if (glad) { x.moveTo(4, 14); x.quadraticCurveTo(15, -4, 26, 14) } else { x.moveTo(4, 5); x.quadraticCurveTo(15, 18, 26, 5) } x.stroke() } }

    component Pet: Item {
        id: p
        property string kind: "cat"
        property real eyeX: 32                      // from the middle
        property real eyeY: 133
        property real eyeW: 18
        property real eyeH: 24
        property bool patch: false                  // the eyes stand on something dark
        property var earAt: [104, 92]               // what an ear turns on
        property var tailAt: null
        property real earK: 7
        property real tailK: 9
        property bool floats: false
        property bool onePiece: false               // head and body are one picture
        implicitWidth: 290; implicitHeight: 290
        property real t: 0                           // runs on: the breath, the tail
        property bool glad: false
        property bool shut: false
        property bool over: false
        readonly property bool sleeps: (w.now.getHours() < 7 || w.now.getHours() >= 23) && !glad && !over && !p.bops
        readonly property bool bops: Player.playing && w.live
        property real lx: 0                          // where it looks, -1 .. 1
        property real ly: 0
        property real tilt: 0
        property real twitch: 0
        property real hop: 0
        Behavior on lx { NumberAnimation { duration: Look.ms(360); easing.type: Easing.OutCubic } }
        Behavior on ly { NumberAnimation { duration: Look.ms(360); easing.type: Easing.OutCubic } }
        Behavior on tilt { NumberAnimation { duration: Look.ms(700); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial } }
        readonly property real breath: Math.sin(t)
        readonly property real nod: bops ? Math.abs(Math.sin(t * 2.2)) * 5 : 0
        Timer { interval: p.sleeps ? 110 : 55; repeat: true; running: w.live; onTriggered: p.t = (p.t + (p.sleeps ? 0.1 : p.glad || p.bops ? 0.16 : 0.085)) % 62.8318 }
        Timer { interval: p.shut ? 140 : 2400 + Math.random() * 3800; repeat: true; running: w.live && !p.sleeps; onTriggered: p.shut = !p.shut }
        // what comes to its mind
        Timer { interval: 3200; repeat: true; running: w.live && !p.sleeps; onTriggered: { const r = Math.random(); if (!p.over) { p.lx = r < 0.45 ? 0 : Math.random() * 2 - 1; p.ly = r < 0.45 ? 0 : Math.random() * 1.2 - 0.5 } if (r > 0.72) p.tilt = (Math.random() * 2 - 1) * 9; else if (r < 0.4) p.tilt = 0; if (r > 0.3 && r < 0.62) tw.restart() } }
        SequentialAnimation { id: tw; NumberAnimation { target: p; property: "twitch"; to: 1; duration: 90 } NumberAnimation { target: p; property: "twitch"; to: -0.4; duration: 120 } NumberAnimation { target: p; property: "twitch"; to: 0; duration: 320; easing.type: Easing.OutBack } }
        SequentialAnimation { id: jump
            NumberAnimation { target: p; property: "hop"; to: -0.12; duration: Look.ms(110); easing.type: Easing.OutCubic } NumberAnimation { target: p; property: "hop"; to: 1; duration: Look.ms(210); easing.type: Easing.OutQuad }
            NumberAnimation { target: p; property: "hop"; to: 0; duration: Look.ms(230); easing.type: Easing.InQuad } NumberAnimation { target: p; property: "hop"; to: -0.1; duration: 70 } NumberAnimation { target: p; property: "hop"; to: 0; duration: Look.ms(260); easing.type: Easing.OutBack } }
        Timer { id: gt; interval: 4200; onTriggered: p.glad = false }
        onSleepsChanged: if (sleeps) { tilt = 7; lx = 0; ly = 0 } else tilt = 0

        // the stage
        Blob { opacity: w.bg; x: 11; y: 8; width: 268; height: 268; kind: "cookie12"; color: w.soft; SlowSpin { turn: 360; period: 260000; running: w.live } }
        Rectangle { readonly property real k: p.floats ? 0.8 + 0.1 * p.breath : 1 - 0.35 * Math.max(0, p.hop); x: 145 - width / 2; y: 255; width: 128 * k; height: 15; radius: 8; color: Qt.rgba(0, 0, 0, 0.17) }
        Item {
            id: all
            width: 300; height: 300; x: -5; y: -14 - 34 * Math.max(0, p.hop) - (p.floats ? 8 + 7 * p.breath : 0)
            transform: Scale { origin.x: 150; origin.y: 276; xScale: 1 - 0.3 * Math.min(0, p.hop); yScale: 1 + 0.9 * Math.min(0, p.hop) + (p.onePiece ? 0 : 0.008 * p.breath) }
            Part { visible: p.tailAt !== null; of: p.tailAt ? p.kind + "-tail" : ""; px: p.tailAt ? p.tailAt[0] : 0; py: p.tailAt ? p.tailAt[1] : 0; a: p.tailK * Math.sin(p.t * (p.glad ? 3 : p.sleeps ? 0.4 : 1.1)) }
            Part { visible: p.onePiece || p.kind === "penguin"; of: visible ? p.kind + "-ear-l" : ""; px: p.earAt[0]; py: p.earAt[1]; a: p.earK * (0.5 + 0.5 * p.breath) * (p.glad ? 3.4 : 1) }
            Part { visible: p.onePiece || p.kind === "penguin"; of: visible ? p.kind + "-ear-r" : ""; px: 300 - p.earAt[0]; py: p.earAt[1]; a: -p.earK * (0.5 + 0.5 * p.breath) * (p.glad ? 3.4 : 1) }
            Part { of: p.kind + "-body" }
            Item {
                id: head
                width: 300; height: 300; y: (p.sleeps ? 15 : 0) + 1.6 * p.breath + p.nod; x: p.lx * 2
                Behavior on y { enabled: false }
                transform: Rotation { origin.x: 150; origin.y: 196; angle: p.onePiece ? 0 : p.tilt }
                readonly property bool ears: !p.onePiece && p.kind !== "penguin"
                Part { visible: head.ears; of: visible ? p.kind + "-ear-l" : ""; px: p.earAt[0]; py: p.earAt[1]; a: -p.earK * (p.twitch + (p.sleeps ? 1.3 : 0)) }
                Part { visible: head.ears; of: visible ? p.kind + "-ear-r" : ""; px: 300 - p.earAt[0]; py: p.earAt[1]; a: p.earK * (p.twitch * 0.3 + (p.sleeps ? 1.3 : 0)) }
                Part { visible: !p.onePiece; of: visible ? p.kind + "-head" : "" }
                Repeater { model: 2
                    Item { id: ey; required property int index; x: 150 + (index ? p.eyeX : -p.eyeX) + p.lx * 5; y: p.eyeY + p.ly * 4
                        Rectangle { visible: !lid.visible; x: -width / 2; y: -height / 2; width: p.eyeW; height: p.eyeH; radius: width / 2; color: p.patch ? "#ffffff" : "#2a2024"
                            Rectangle { visible: p.patch; x: 3 + p.lx * 2; y: 4 + p.ly * 2; width: parent.width - 6; height: parent.height - 7; radius: width / 2; color: "#1b1b22" }
                            Rectangle { x: parent.width * 0.5; y: parent.height * 0.16; width: parent.width * 0.34; height: width; radius: width / 2; color: "white" }
                            Rectangle { visible: !p.patch; x: parent.width * 0.24; y: parent.height * 0.6; width: parent.width * 0.2; height: width; radius: width / 2; color: Qt.rgba(1, 1, 1, 0.65) } }
                        Lid { id: lid; visible: p.sleeps || p.glad || p.shut; x: -15; y: -9; glad: p.glad; c: p.patch ? "#ffffff" : "#2a2024" } } }
            }
        }
        Repeater { model: p.sleeps ? 3 : 0; Num { required property int index; readonly property real f: (p.t / 6.2832 + index / 3) % 1; x: 212 + f * 34; y: 70 - f * 54; text: "z"; font.pixelSize: 16 + f * 18; opacity: Math.min(1, f * 4, (1 - f) * 3); color: w.fg } }
        Repeater { model: p.glad ? 5 : 0; Blob { required property int index; readonly property real f: (p.t / 4.2 + index * 0.21) % 1; x: 44 + index * 46 + 8 * Math.sin(f * 7 + index) - width / 2; y: 96 - f * 84; width: 15 + (index % 3) * 6; height: width; kind: "heart"; color: index % 2 ? "#ff6f8d" : w.acc; opacity: Math.min(1, f * 5, (1 - f) * 3) } }
        Repeater { model: p.bops && !p.glad ? 2 : 0; MIcon { required property int index; readonly property real f: (p.t / 7 + index * 0.5) % 1; x: index ? 228 + f * 22 : 42 - f * 20; y: 92 - f * 62; name: "music_note"; size: 22; color: w.acc; opacity: Math.min(1, f * 5, (1 - f) * 3) } }
        HoverHandler { id: hh; onHoveredChanged: { p.over = hovered; if (!hovered) { p.lx = 0; p.ly = 0 } } onPointChanged: if (hovered) { p.lx = Math.max(-1, Math.min(1, (point.position.x - 145) / 110)); p.ly = Math.max(-1, Math.min(1, (point.position.y - 125) / 110)) } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("pop"); p.glad = true; gt.restart(); jump.restart() } }
    }
    Component { id: cat; Pet { kind: "cat"; tailAt: [200, 262]; earAt: [104, 84] } }
    Component { id: dog; Pet { kind: "dog"; tailAt: [202, 248]; tailK: 13; earAt: [102, 84]; eyeY: 130 } }
    Component { id: bunny; Pet { kind: "bunny"; tailAt: [208, 254]; tailK: 5; earAt: [122, 98]; earK: 10; eyeY: 132 } }
    Component { id: panda; Pet { kind: "panda"; tailAt: [206, 258]; earAt: [96, 86]; earK: 5; eyeX: 39; eyeY: 133; eyeW: 20; eyeH: 23; patch: true } }
    Component { id: penguin; Pet { kind: "penguin"; earAt: [96, 196]; earK: 8; eyeX: 30; eyeY: 130; eyeW: 16; eyeH: 21 } }
    Component { id: ghost; Pet { kind: "ghost"; onePiece: true; floats: true; earAt: [80, 190]; earK: 9; eyeX: 30; eyeY: 130; eyeW: 19; eyeH: 27 } }

    Component { id: fish; Item { id: fi; implicitWidth: 290; implicitHeight: 290; property real a: 0; property real fx: 0.3; property int way: 1; property real turn: 1; property bool fed: false; readonly property real down: 24 * Math.sin(a * 0.37) + 10 * Math.sin(a * 0.9)
        Timer { interval: 50; repeat: true; running: w.live; onTriggered: { fi.a = (fi.a + 0.085) % 62.8318; fi.fx += fi.way * (fi.fed ? 0.016 : 0.0055) * (0.6 + 0.4 * Math.sin(fi.a * 0.5) + 0.4); if (fi.fx > 1) { fi.fx = 1; fi.way = -1 } else if (fi.fx < 0) { fi.fx = 0; fi.way = 1 } } }
        Behavior on turn { NumberAnimation { duration: Look.ms(420); easing.type: Easing.InOutCubic } } onWayChanged: turn = way
        Timer { id: fe; interval: 4200; onTriggered: fi.fed = false }
        Blob { opacity: w.bg; x: 11; y: 8; width: 268; height: 268; kind: "cookie12"; color: w.soft; SlowSpin { turn: 360; period: 260000; running: w.live } }
        Rectangle { x: 75; y: 252; width: 140; height: 14; radius: 7; color: Qt.rgba(0, 0, 0, 0.17) }
        Item { x: 15; y: 4; width: 300; height: 300; scale: 0.88; transformOrigin: Item.Top
            Part { of: "bowl-back" }
            Item { x: 24; y: 6; width: 300; height: 300; scale: 0.66; Part { of: "weed"; px: 160; py: 292; a: 3 * Math.sin(fi.a * 0.8) } }
            Item { x: 100 + fi.fx * 100 - 150; y: 34 + fi.down; width: 300; height: 300; scale: 0.5; transform: Scale { origin.x: 150; xScale: Math.abs(fi.turn) < 0.12 ? 0.12 : fi.turn }
                rotation: fi.way * 4 * Math.cos(fi.a * 0.9)
                Part { of: "fish-tail"; px: 96; py: 137; sx: 0.86 + 0.16 * Math.sin(fi.a * (fi.fed ? 5 : 2.4)); a: 9 * Math.sin(fi.a * (fi.fed ? 5 : 2.4)) }
                Part { of: "fish-body" }
                Rectangle { x: 180; y: 112; width: 21; height: 25; radius: 11; color: "#2a2024"; Rectangle { x: 10; y: 4; width: 8; height: 8; radius: 4; color: "white" } } }
            Repeater { model: 6; Rectangle { required property int index; readonly property real f: (fi.a / 9 + index * 0.17) % 1; x: 88 + index * 24 + 5 * Math.sin(f * 9 + index); y: 240 - f * 118; width: 6 + index % 3 * 3; height: width; radius: width / 2; color: Qt.rgba(1, 1, 1, 0.2); border.width: 1.5; border.color: Qt.rgba(1, 1, 1, 0.7); opacity: Math.min(1, f * 5, (1 - f) * 5) } }
            Repeater { model: fi.fed ? 6 : 0; Rectangle { required property int index; readonly property real f: Math.min(1, (fe.running ? 1 : 0) * ((fi.a * 0.16 + index * 0.13) % 1)); x: 104 + index * 17; y: 124 + f * 50; width: 7; height: 7; radius: 4; color: "#b06b34" } }
            Part { of: "bowl-front" } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("pop"); fi.fed = true; fe.restart() } } } }
}
