import Quickshell
import QtQuick

// The looks of the lock screen from before the scenes, in small (Depth, Cards, Glance, Classic): the pictures of Settings > Lock & login.
// (V9.8.0: this was the preview at the top of the page)
Rectangle {
    id: frame
    property var page: null
    property string style: "depth"
    clip: true
    color: "#0c0c0e"
    readonly property real s: height / 1080
    readonly property color acc: M3.primary
    readonly property bool cards: style === "cards"
    readonly property bool glance: style === "glance"
    readonly property bool dynamic: style === "dynamic"
    readonly property string bg: page.v("background", "screenshot")

    // the background: your wallpaper, the screen (a stand-in here) or a plain color; blurred and dimmed
    Image {
        id: wallImg
        anchors.fill: parent
        visible: frame.bg === "wallpaper" && page.wall.length > 0
        source: visible ? "file://" + page.wall : ""
        fillMode: Image.PreserveAspectCrop; sourceSize.width: 640; asynchronous: true
    }
    Rectangle {
        anchors.fill: parent
        visible: frame.bg !== "wallpaper" || page.wall.length === 0
        gradient: Gradient { GradientStop { position: 0; color: frame.bg === "color" ? M3.surface : M3.stageTop } GradientStop { position: 1; color: frame.bg === "color" ? M3.surface : M3.stageBottom } }
    }
    Rectangle { anchors.fill: parent; color: "black"; opacity: frame.bg === "color" ? 0 : Math.max(0, Math.min(0.85, 1 - page.v("dim", 0.5))) * 0.9 }

    // ---- Depth: the wallpaper itself, the drawn clock, the person in front of it
    Item {
        anchors.fill: parent; visible: (frame.style === "depth")
        readonly property bool cut: page.dep.ok === true && page.dep.wall === page.wall && page.v("depth", true) === true
        Image { anchors.fill: parent; source: (frame.style === "depth") && page.wall !== "" ? "file://" + page.wall : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 900; asynchronous: true }
        Digits { id: base; visible: false; live: false; points: 2; text: page.hh() + page.mm(); look: dmini.look; stack: dmini.stack; size: Math.round(frame.height * page.v("d_size", 0.32)); tall: dmini.tall }
        Digits {
            id: dmini
            readonly property bool own: page.v("d_x", -1) >= 0
            // the place it gets on the real one (LockFace.qml: the person covers only a little of it)
            readonly property var spot: own ? { x: page.v("d_x", 0.5), y: page.v("d_y", 0.32), f: 1 } : !parent.cut ? { x: 0.5, y: 0.32, f: 1 }
                                      : Depth.place(base.implicitWidth / Math.max(1, frame.width), base.implicitHeight / Math.max(1, frame.height), base.boxes, frame.width, frame.height)
            text: base.text; live: false
            look: page.v("d_look", "line") === "glass" ? "bubble" : page.v("d_look", "line"); opacity: page.v("d_look", "line") === "glass" ? 0.55 : 1; layer.enabled: opacity < 1; stack: page.v("d_stack", false) === true; size: Math.round(base.size * spot.f); tall: page.v("d_tall", 2)
            colA: page.v("d_color", "accent") === "white" ? "white" : frame.acc; colB: page.v("d_color", "accent") === "full" ? frame.acc : "white"
            x: spot.x * frame.width - width / 2; y: spot.y * frame.height - height / 2
        }
        Image { anchors.fill: parent; visible: parent.cut; source: visible ? "file://" + page.dep.cut : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 900; asynchronous: true }
        Rectangle { x: page.v("d_side", "left") === "right" ? parent.width - width - 36 * frame.s : 36 * frame.s; y: parent.height - height - 36 * frame.s; width: 372 * frame.s; height: 138 * frame.s; radius: M3.sq ? 0 : M3.rk * 30 * frame.s; color: M3.alpha(M3.surface, 0.9); visible: page.v("media", true) === true
            Rectangle { x: 14 * frame.s; y: 14 * frame.s; width: 110 * frame.s; height: width; radius: M3.sq ? 0 : M3.rk * 20 * frame.s; color: M3.primaryContainer }
            Rectangle { x: 142 * frame.s; y: 26 * frame.s; width: 130 * frame.s; height: 14 * frame.s; radius: height / 2; color: M3.ink }
            Rectangle { x: 142 * frame.s; y: 54 * frame.s; width: 190 * frame.s; height: 6 * frame.s; radius: height / 2; color: frame.acc } }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - height - 40 * frame.s; width: 190 * frame.s; height: 58 * frame.s; radius: M3.sq ? 0 : M3.rk * height / 2; color: M3.alpha(M3.surface, 0.86)
            Blob { x: 8 * frame.s; anchors.verticalCenter: parent.verticalCenter; width: 42 * frame.s; height: width; kind: Prefs.accentShape; color: M3.primaryContainer }
            Rectangle { x: 64 * frame.s; anchors.verticalCenter: parent.verticalCenter; width: 66 * frame.s; height: 13 * frame.s; radius: height / 2; color: M3.ink } }
    }

    // ---- Cards: the month, the time, the music, and the bar at the bottom
    Row {
        visible: frame.cards
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round((frame.height - 540 * frame.s) / 2 - frame.height * 0.04)
        spacing: 19 * frame.s
        // the month
        Rectangle {
            width: 270 * frame.s; height: 540 * frame.s; radius: M3.sq ? 0 : M3.rk * (32 * frame.s); clip: true
            gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(frame.acc.r * 0.45, frame.acc.g * 0.45, frame.acc.b * 0.45, 0.85) } GradientStop { position: 1; color: Qt.rgba(0.06, 0.06, 0.07, 0.8) } }
            Text { x: 24 * frame.s; y: 10 * frame.s; text: page.now.toLocaleDateString(I18n.loc, "MMM").replace(".", "").toUpperCase(); color: frame.acc
                font.family: page.clockFam(); font.pixelSize: 104 * frame.s; font.weight: Font.Black }
            Text { x: 26 * frame.s; y: 140 * frame.s; text: page.now.toLocaleDateString(I18n.loc, "dddd d"); color: "#F6F5F4"
                font.family: Fonts.family("main"); font.pixelSize: 22 * frame.s; font.weight: Font.DemiBold; font.capitalization: Font.Capitalize }
            Grid {
                x: 18 * frame.s; anchors.bottom: parent.bottom; anchors.bottomMargin: 20 * frame.s
                columns: 7; rowSpacing: 10 * frame.s
                Repeater { model: 35
                    delegate: Item { width: (270 - 36) / 7 * frame.s; height: 18 * frame.s
                        readonly property bool today: index === page.now.getDate() + 2
                        Blob { anchors.centerIn: parent; visible: parent.today; width: 24 * frame.s; height: width; kind: "cookie"; color: frame.acc }
                        Rectangle { anchors.centerIn: parent; visible: !parent.today && index > 2 && index < 33; width: 8 * frame.s; height: 3 * frame.s; radius: M3.sq ? 0 : M3.rk * (height / 2); color: "#F6F5F4"; opacity: 0.5 } } }
            }
        }
        // the time
        Rectangle {
            width: 270 * frame.s; height: 540 * frame.s; radius: M3.sq ? 0 : M3.rk * (32 * frame.s); clip: true
            gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(frame.acc.r * 0.45, frame.acc.g * 0.45, frame.acc.b * 0.45, 0.85) } GradientStop { position: 1; color: Qt.rgba(0.06, 0.06, 0.07, 0.8) } }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter; y: 40 * frame.s; spacing: -66 * frame.s
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: page.hh(); color: "#F6F5F4"
                    font.family: page.clockFam(); font.pixelSize: 162 * frame.s; font.weight: Font.Bold }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: page.mm(); color: frame.acc
                    font.family: page.clockFam(); font.pixelSize: 162 * frame.s; font.weight: Font.Bold }
            }
            Blob { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 30 * frame.s
                width: 130 * frame.s; height: width; kind: Prefs.accentShape; color: Qt.rgba(frame.acc.r, frame.acc.g, frame.acc.b, 0.18) }
        }
        // the music
        Rectangle {
            visible: page.v("media", true) === true
            width: 270 * frame.s; height: 540 * frame.s; radius: M3.sq ? 0 : M3.rk * (32 * frame.s); clip: true
            gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(frame.acc.r * 0.45, frame.acc.g * 0.45, frame.acc.b * 0.45, 0.85) } GradientStop { position: 1; color: Qt.rgba(0.06, 0.06, 0.07, 0.8) } }
            Text { x: 24 * frame.s; y: 18 * frame.s; text: I18n.t("Song"); color: "#F6F5F4"; font.family: Fonts.family("main"); font.pixelSize: 32 * frame.s; font.weight: Font.Black }
            Rectangle { x: 22 * frame.s; y: 150 * frame.s; width: 110 * frame.s; height: 28 * frame.s; radius: M3.sq ? 0 : M3.rk * (height / 2); color: frame.acc }
            Rectangle { x: 11 * frame.s; y: 195 * frame.s; width: parent.width - 22 * frame.s; height: parent.height - 195 * frame.s - 90 * frame.s; radius: M3.sq ? 0 : M3.rk * (20 * frame.s); color: Qt.rgba(1, 1, 1, 0.08) }
            Row { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 16 * frame.s; spacing: 9 * frame.s
                Repeater { model: [58, 76, 58]
                    delegate: Rectangle { width: modelData * frame.s; height: 50 * frame.s; radius: M3.sq ? 0 : M3.rk * (height / 2); color: index === 1 ? frame.acc : Qt.rgba(frame.acc.r, frame.acc.g, frame.acc.b, 0.28) } } }
        }
    }
    Row {
        visible: frame.cards
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 36 * frame.s
        spacing: 11 * frame.s
        Rectangle { width: 120 * frame.s; height: 56 * frame.s; radius: M3.sq ? 0 : M3.rk * (height / 2); color: M3.surfaceC }
        Rectangle { width: 430 * frame.s; height: 56 * frame.s; radius: M3.sq ? 0 : M3.rk * (height / 2); color: M3.surfaceC; border.width: 2; border.color: frame.acc
            Blob { x: 8 * frame.s; anchors.verticalCenter: parent.verticalCenter; width: 40 * frame.s; height: width; kind: Prefs.accentShape; color: frame.acc } }
        Rectangle { visible: page.v("power", true) === true; width: 150 * frame.s; height: 56 * frame.s; radius: M3.sq ? 0 : M3.rk * (height / 2); color: M3.surfaceC
            Rectangle { anchors.right: parent.right; anchors.rightMargin: 9 * frame.s; anchors.verticalCenter: parent.verticalCenter; width: 40 * frame.s; height: width; radius: M3.sq ? 0 : M3.rk * (width / 2); color: Qt.rgba(1, 0.42, 0.42, 0.3) } }
    }

    // ---- Glance: the big clock on the left in your shape, the music and the week on the right
    Item {
        visible: frame.glance
        anchors.fill: parent
        Blob { x: -60 * frame.s; y: 170 * frame.s; width: 580 * frame.s; height: width; kind: Prefs.accentShape; color: frame.acc; opacity: 0.12 }
        Column {
            x: frame.width * 0.08; y: frame.height * 0.16
            spacing: 14 * frame.s
            T { scaled: false; visible: page.v("date", true) === true; text: page.now.toLocaleDateString(I18n.loc, "dddd, d MMMM"); font.pixelSize: 26 * frame.s; color: "#F6F5F4" }
            Column { spacing: -70 * frame.s
                T { scaled: false; text: page.hh(); font.family: page.clockFam(); font.pixelSize: 230 * frame.s; font.bold: true; color: frame.acc }
                T { scaled: false; text: page.mm(); font.family: page.clockFam(); font.pixelSize: 230 * frame.s; font.bold: true; color: "#F6F5F4" } }
            Row { visible: page.v("notifications", true) === true; spacing: 10 * frame.s
                Repeater { model: 3; delegate: Blob { width: 46 * frame.s; height: width; kind: index === 1 ? "circle" : Prefs.accentShape; color: M3.primaryContainer } } }
        }
        Column {
            x: frame.width * 0.92 - width; y: frame.height * 0.24
            width: 440 * frame.s; spacing: 14 * frame.s
            Rectangle { visible: page.v("media", true) === true; width: parent.width; height: 170 * frame.s; radius: M3.sq ? 0 : M3.rk * (32 * frame.s); color: M3.surfaceC
                Blob { x: 18 * frame.s; anchors.verticalCenter: parent.verticalCenter; width: 134 * frame.s; height: width; kind: Prefs.accentShape; color: M3.primaryContainer }
                Rectangle { x: 172 * frame.s; y: 40 * frame.s; width: 150 * frame.s; height: 16 * frame.s; radius: M3.sq ? 0 : M3.rk * (8 * frame.s); color: "#F6F5F4"; opacity: 0.8 }
                Rectangle { x: 172 * frame.s; y: 108 * frame.s; width: 64 * frame.s; height: 40 * frame.s; radius: M3.sq ? 0 : M3.rk * (14 * frame.s); color: frame.acc } }
            Rectangle { width: parent.width; height: 110 * frame.s; radius: M3.sq ? 0 : M3.rk * (28 * frame.s); color: M3.surfaceC
                Row { anchors.centerIn: parent; spacing: 22 * frame.s
                    Repeater { model: 7; delegate: Item { width: 36 * frame.s; height: width
                        Blob { anchors.fill: parent; visible: index === (page.now.getDay() + 6) % 7; kind: Prefs.accentShape; color: frame.acc }
                        Rectangle { anchors.centerIn: parent; visible: index !== (page.now.getDay() + 6) % 7; width: 12 * frame.s; height: 4 * frame.s; radius: M3.sq ? 0 : M3.rk * (2 * frame.s); color: "#F6F5F4"; opacity: 0.6 } } } } }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 64 * frame.s
            spacing: 10 * frame.s
            Rectangle { width: 420 * frame.s; height: 58 * frame.s; radius: M3.sq ? 0 : M3.rk * (height / 2); color: M3.surfaceC; border.width: 2; border.color: frame.acc
                Blob { x: 9 * frame.s; anchors.verticalCenter: parent.verticalCenter; width: 40 * frame.s; height: width; kind: Prefs.accentShape; color: frame.acc } }
            Rectangle { visible: page.v("fingerprint", false) === true; width: 58 * frame.s; height: width; radius: M3.sq ? 0 : M3.rk * (width / 2); color: M3.surfaceC; border.width: 2; border.color: frame.acc }
        }
    }
    // ---- Dynamic: the song in its ring, the big clock, one row along the bottom
    Item {
        visible: frame.dynamic; anchors.fill: parent
        Rectangle { x: 115 * frame.s; y: 300 * frame.s; width: 390 * frame.s; height: width; radius: width / 2; color: "transparent"; border.width: Math.max(1, 8 * frame.s); border.color: Qt.rgba(1, 1, 1, 0.2)
            Blob { anchors.centerIn: parent; width: parent.width * 0.86; height: width; kind: "cookie"; color: M3.primaryContainer }
            Rectangle { x: parent.width * 0.44; y: 0; width: 60 * frame.s; height: Math.max(1, 10 * frame.s); radius: height / 2; color: frame.acc } }
        Column { x: 570 * frame.s; y: 390 * frame.s; spacing: 16 * frame.s
            Rectangle { width: 180 * frame.s; height: 10 * frame.s; radius: height / 2; color: frame.acc }
            Rectangle { width: 420 * frame.s; height: 44 * frame.s; radius: height / 2; color: "#F6F5F4" }
            Rectangle { width: 240 * frame.s; height: 16 * frame.s; radius: height / 2; color: "#F6F5F4"; opacity: 0.6 }
            Row { spacing: 16 * frame.s
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 66 * frame.s; height: width; radius: width / 2; color: M3.surfaceC }
                Blob { width: 100 * frame.s; height: width; kind: "cookie"; color: frame.acc }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 66 * frame.s; height: width; radius: width / 2; color: M3.surfaceC } } }
        Column { x: frame.width - 400 * frame.s; y: 280 * frame.s; spacing: -50 * frame.s
            T { scaled: false; text: page.hh(); font.family: page.clockFam(); font.pixelSize: 200 * frame.s; font.bold: true; color: "#F6F5F4" }
            T { scaled: false; text: page.mm(); font.family: page.clockFam(); font.pixelSize: 200 * frame.s; font.bold: true; color: frame.acc } }
        Row { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 70 * frame.s; anchors.bottomMargin: 62 * frame.s; spacing: 12 * frame.s
            Repeater { model: 3; Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 46 * frame.s; height: width; radius: width / 2; color: index === 2 ? "#8a4b46" : M3.surfaceC } }
            Blob { width: 56 * frame.s; height: width; kind: Prefs.accentShape; color: M3.primaryContainer }
            Rectangle { width: 330 * frame.s; height: 58 * frame.s; radius: height / 2; color: M3.surfaceC } }
    }
    // ---- Classic: one column (the clock in your style, the greeting, the password)
    Column {
        visible: (frame.style === "classic")
        readonly property bool isLeft: page.v("layout", "center") === "left"
        readonly property string st: page.v("clock", "big")
        x: isLeft ? frame.width * 0.08 : (frame.width - width) / 2
        y: frame.height * 0.12
        width: frame.width * 0.5
        spacing: 10 * frame.s
        T { scaled: false; anchors.horizontalCenter: parent.isLeft ? undefined : parent.horizontalCenter; visible: page.v("date", true) === true
            text: page.now.toLocaleDateString(I18n.loc, "dddd, d MMMM"); font.pixelSize: 26 * frame.s; color: "#F6F5F4" }
        Item {
            width: parent.width; height: parent.st === "minimal" ? 96 * frame.s : (parent.st === "big" ? 190 * frame.s : 300 * frame.s)
            T { scaled: false; visible: parent.parent.st === "big" || parent.parent.st === "minimal"; anchors.horizontalCenter: parent.parent.isLeft ? undefined : parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter; text: page.hh() + ":" + page.mm(); font.family: page.clockFam()
                font.pixelSize: (parent.parent.st === "minimal" ? 80 : 168) * frame.s; font.bold: parent.parent.st !== "minimal"; color: page.v("accent_clock", false) ? frame.acc : "#F6F5F4" }
            Column { visible: parent.parent.st === "stacked"; anchors.horizontalCenter: parent.parent.isLeft ? undefined : parent.horizontalCenter; spacing: -36 * frame.s
                T { scaled: false; text: page.hh(); font.family: page.clockFam(); font.pixelSize: 160 * frame.s; font.bold: true; color: "#F6F5F4" }
                T { scaled: false; text: page.mm(); font.family: page.clockFam(); font.pixelSize: 160 * frame.s; font.bold: true; color: page.v("accent_clock", false) ? frame.acc : "#9a9a9a" } }
            Item { visible: parent.parent.st === "shape"; width: 300 * frame.s; height: width; anchors.horizontalCenter: parent.parent.isLeft ? undefined : parent.horizontalCenter
                Blob { anchors.fill: parent; kind: Prefs.accentShape; color: frame.acc }
                Column { anchors.centerIn: parent; spacing: -22 * frame.s
                    T { scaled: false; anchors.horizontalCenter: parent.horizontalCenter; text: page.hh(); font.family: page.clockFam(); font.pixelSize: 104 * frame.s; font.bold: true; color: M3.inkPrimary }
                    T { scaled: false; anchors.horizontalCenter: parent.horizontalCenter; text: page.mm(); font.family: page.clockFam(); font.pixelSize: 104 * frame.s; font.bold: true; color: M3.inkPrimary } } }
        }
        Row { anchors.horizontalCenter: parent.isLeft ? undefined : parent.horizontalCenter; spacing: 12 * frame.s
            Blob { visible: page.v("avatar", true) === true; width: 52 * frame.s; height: width; kind: Prefs.accentShape; color: M3.primaryContainer; anchors.verticalCenter: parent.verticalCenter }
            T { scaled: false; visible: page.v("greeting", true) === true; text: page.greeting(); font.pixelSize: 20 * frame.s; color: "#F6F5F4"; anchors.verticalCenter: parent.verticalCenter } }
    }
    Rectangle {
        visible: (frame.style === "classic")
        readonly property string kind: page.v("input", "pill")
        readonly property bool isLeft: page.v("layout", "center") === "left"
        width: 380 * frame.s; height: 56 * frame.s
        x: isLeft ? frame.width * 0.08 : (frame.width - width) / 2
        y: frame.height * 0.66
        radius: M3.sq ? 0 : M3.rk * (kind === "pill" ? height / 2 : (kind === "box" ? 18 * frame.s : 0))
        color: kind === "line" ? "transparent" : M3.surfaceHigh
        border.width: kind === "line" ? 0 : 2; border.color: frame.acc
        Rectangle { visible: parent.kind === "line"; anchors.bottom: parent.bottom; width: parent.width; height: 2; color: frame.acc }
        Blob { x: 8 * frame.s; anchors.verticalCenter: parent.verticalCenter; width: 40 * frame.s; height: width; kind: Prefs.accentShape; color: frame.acc }
    }
}
