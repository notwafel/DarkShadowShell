import Quickshell
import QtQuick

// V10.02: the widgets To-do and Note (Looks.js has their names; TodoSvc.qml and NoteSvc.qml what stands in them). A click into a field
// gives the widget the keyboard, Esc or a click somewhere else gives it back.
LookBase {
    id: w
    parts: ({ "todo-card": tcard, "todo-next": tnext, "todo-ring": tring, "todo-plain": tplain, "note-sheet": nsheet, "note-stack": nstack, "note-card": ncard, "note-plain": nplain })
    readonly property bool still: !win || !!Look.editHost || Look.locked          // a picture of it (the gallery, Edit mode): nothing to type or to click
    readonly property var curve: Look.spatial
    component Btn: LookBtn { of: w; width: 34; height: 34 }
    component Glide: NumberAnimation { duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: w.curve }
    component Snap: NumberAnimation { duration: Look.ms(320); easing.type: Easing.BezierSpline; easing.bezierCurve: Look.quick }

    // ================= to-do =================
    // (the gallery shows what it is like with something in it)
    readonly property bool sample: still && !Look.locked && wid === "todo" && TodoSvc.count === 0
    readonly property var some: [{ t: Tr.t("Water the plants"), star: true, done: false }, { t: Tr.t("Call grandma"), star: false, done: false }, { t: Tr.t("Buy milk"), star: false, done: true }]
    readonly property var items: sample ? some : TodoSvc.items
    readonly property int rest: sample ? 2 : TodoSvc.left
    readonly property int total: items.length
    readonly property real share: total ? (total - rest) / total : 0
    readonly property var nextUp: sample ? some[0] : TodoSvc.next
    function place(i) { return sample ? i : TodoSvc.order[i] === undefined ? i : TodoSvc.order[i] }
    readonly property string leftText: total === 0 ? Tr.t("Nothing to do") : rest === 0 ? Tr.t("All done") : Tr.t("%1 to do").replace("%1", rest)

    // the sign in front of a task: a ring, and your shape with a check once it is done
    component Tick: Item { id: tk; property bool on: false; property bool star: false; signal hit(); width: 28; height: 28
        Rectangle { anchors.centerIn: parent; width: 24; height: 24; radius: Look.sq ? 0 : Look.rk * 12; color: tkm.containsMouse ? w.a(w.acc, 0.22) : "transparent"; border.width: 2.5; border.color: tk.star ? w.acc2 : tkm.containsMouse ? w.acc : w.dim; opacity: tk.on ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Look.ms(160) } } Behavior on color { ColorAnimation { duration: 160 } } }
        Item { anchors.fill: parent; scale: tk.on ? 1 : 0.2; opacity: tk.on ? 1 : 0; rotation: tk.on ? 0 : -90
            Behavior on scale { Snap { } } Behavior on rotation { Glide { } } Behavior on opacity { NumberAnimation { duration: Look.ms(140) } }
            Blob { anchors.fill: parent; kind: Look.shape; color: w.acc } MIcon { anchors.centerIn: parent; size: 17; name: "check"; glyph: ""; color: w.ink } }
        scale: tkm.pressed ? 0.85 : 1; Behavior on scale { Snap { } }
        MouseArea { id: tkm; anchors.fill: parent; anchors.margins: -6; enabled: !w.still; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tk.hit() } }
    // a line to write in
    component Field: Rectangle { id: fd
        property alias text: inp.text; property string hint: ""; property bool small: false; property int edit: -1                 // the task that is changed (-1: a new one)
        readonly property alias busy: inp.activeFocus
        function start(t) { if (w.still) return; inp.text = t || ""; inp.forceActiveFocus(); w.win.typing = true; inp.cursorPosition = inp.text.length }
        function done() { if (edit >= 0) { TodoSvc.rename(edit, inp.text); edit = -1; inp.text = ""; w.win.releaseKeys() } else if (TodoSvc.add(inp.text)) inp.text = "" }
        height: small ? 38 : 46; radius: Look.sq ? 0 : Look.rk * (busy ? 16 : height / 2); color: busy ? w.a(w.acc, 0.2) : fdm.containsMouse ? (w.pal ? w.pal.chipHover : w.chip) : w.chip
        Behavior on radius { Glide { } } Behavior on color { ColorAnimation { duration: 180 } }
        Rectangle { id: plus; x: fd.small ? 5 : 7; anchors.verticalCenter: parent.verticalCenter; width: fd.small ? 28 : 32; height: width; radius: Look.sq ? 0 : Look.rk * (fd.busy ? 10 : width / 2); color: fd.busy ? w.acc : "transparent"
            Behavior on radius { Glide { } } Behavior on color { ColorAnimation { duration: 180 } }
            MIcon { anchors.centerIn: parent; size: 20; name: fd.edit >= 0 ? "edit" : "add"; glyph: ""; color: fd.busy ? w.ink : w.dim } }
        T { x: 48; width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter; visible: inp.text === ""; elide: Text.ElideRight; text: fd.busy ? Tr.t("Enter adds it, ! in front: important") : fd.hint; font.pixelSize: 14; color: w.dim }
        MouseArea { id: fdm; anchors.fill: parent; enabled: !w.still; hoverEnabled: true; cursorShape: Qt.IBeamCursor; onPressed: if (!fd.busy) fd.start(inp.text) }
        TextInput { id: inp; x: 48; width: parent.width - 62; anchors.verticalCenter: parent.verticalCenter; clip: true; maximumLength: 200; enabled: !w.still; color: w.fg; selectionColor: w.acc; selectedTextColor: w.ink; selectByMouse: true; font.family: Fonts.main; font.pixelSize: 14; font.weight: Font.Medium
            onActiveFocusChanged: { if (!activeFocus) { if (fd.edit >= 0) { TodoSvc.rename(fd.edit, text); fd.edit = -1; text = "" } if (w.win) w.win.typing = false } else if (w.win) w.win.typing = true }
            Keys.onReturnPressed: fd.done(); Keys.onEnterPressed: fd.done(); Keys.onEscapePressed: { fd.edit = -1; text = ""; w.win.releaseKeys() } }
        // the window took the keyboard away (a click somewhere else)
        Connections { target: w.win; function onTypingChanged() { if (!w.win.typing && inp.activeFocus) w.win.releaseKeys() } } }
    // the tasks. rowH: a line; most: so many are there before it scrolls
    component List: Flickable { id: li
        property real rowH: 44; property int most: 6; property bool bare: false; property Item field: null
        readonly property int lines: w.total
        height: Math.min(lines, most) * rowH; contentHeight: lines * rowH; clip: lines > most; boundsBehavior: Flickable.StopAtBounds; interactive: !w.still && lines > most
        Repeater { model: w.items.length
            Item { id: r; required property int index; readonly property var d: w.items[index] || ({ t: "", done: false, star: false }); width: li.width; height: li.rowH; y: w.place(index) * li.rowH
                property real born: 0; Component.onCompleted: { born = 1 } Behavior on born { NumberAnimation { duration: Look.ms(260) } } opacity: born
                Behavior on y { enabled: !TodoSvc.shift && r.born >= 1; Glide { } }
                Rectangle { anchors.fill: parent; anchors.topMargin: 2; anchors.bottomMargin: 2; radius: Look.sq ? 0 : Look.rk * 15; color: w.chip; opacity: rh.hovered && !w.still || li.field && li.field.edit === r.index ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 140 } } }
                Tick { id: tc; x: 8; anchors.verticalCenter: parent.verticalCenter; on: r.d.done; star: r.d.star; onHit: TodoSvc.toggle(r.index) }
                T { id: tx; x: 48; width: parent.width - 56 - (rh.hovered && !w.still ? 62 : r.d.star && !r.d.done ? 24 : 0); anchors.verticalCenter: parent.verticalCenter; text: r.d.t; elide: Text.ElideRight; wrapMode: li.bare ? Text.NoWrap : Text.Wrap; maximumLineCount: li.bare ? 1 : 2; lineHeight: 0.95
                    font.pixelSize: li.bare ? 19 : 14; font.weight: r.d.star && !r.d.done ? Font.Bold : Font.Medium; color: r.d.done ? w.dim : w.fg; opacity: r.d.done ? 0.75 : 1; Behavior on color { ColorAnimation { duration: 240 } }
                    Rectangle { visible: tx.lineCount === 1; y: tx.height / 2; height: 2; color: w.dim; width: r.d.done ? Math.min(tx.width, tx.implicitWidth) : 0; Behavior on width { NumberAnimation { duration: Look.ms(300); easing.type: Easing.OutCubic } } } }
                MIcon { visible: r.d.star && !r.d.done && !rh.hovered; anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; size: 17; name: "star"; glyph: ""; color: w.acc2 }
                MouseArea { anchors.fill: tx; enabled: !w.still; cursorShape: Qt.IBeamCursor; onClicked: if (li.field) { li.field.edit = r.index; li.field.start(r.d.t) } }
                Row { visible: rh.hovered && !w.still; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                    Btn { width: 28; height: 28; sign: "star"; tint: "transparent"; paint: r.d.star ? w.acc2 : w.dim; onHit: TodoSvc.star(r.index) } Btn { width: 28; height: 28; sign: "close"; tint: "transparent"; paint: w.dim; onHit: TodoSvc.remove([r.index]) } }
                HoverHandler { id: rh; enabled: !w.still } } } }
    // "Undo" for a few seconds, or "clear the done ones"
    component Extra: Item { id: ex; readonly property bool undo: TodoSvc.gone.length > 0; readonly property bool there: !w.still && (undo || TodoSvc.done > 0); width: 34; height: 34; scale: there ? 1 : 0; opacity: there ? 1 : 0; visible: opacity > 0.01
        Behavior on scale { Snap { } } Behavior on opacity { NumberAnimation { duration: 160 } }
        Btn { sign: ex.undo ? "undo" : "delete_sweep"; main: ex.undo; onHit: ex.undo ? TodoSvc.back() : TodoSvc.clear() } }

    Component { id: tcard; Item { id: tcI; implicitWidth: 340; implicitHeight: 76 + Math.max(tcL.height, w.total ? 0 : 74) + 64
        Card { anchors.fill: parent; k: w.bg; pal: w.pal }
        Item { x: 18; y: 16; width: 46; height: 46; WavyArc { anchors.fill: parent; thick: 4; waves: 9; moving: false; value: Math.max(0.01, w.share); color: w.acc; track: w.track }
            T { anchors.centerIn: parent; visible: w.rest > 0; kind: "number"; text: w.rest; font.pixelSize: 17; font.weight: Font.Bold; color: w.fg } MIcon { anchors.centerIn: parent; visible: w.rest === 0; size: 20; name: w.total ? "done_all" : "checklist"; glyph: ""; color: w.acc } }
        Column { x: 76; y: 18; width: 200; T { text: Tr.t("To-do"); kind: "title"; font.pixelSize: 18; font.weight: Font.Bold; color: w.fg } T { text: w.leftText; font.pixelSize: 12; font.weight: Font.Medium; color: w.dim } }
        Extra { x: 340 - 18 - 34; y: 21 }
        List { id: tcL; x: 10; y: 74; width: 320; field: tcF }
        Row { visible: w.total === 0; x: 24; y: 88; spacing: 14; Blob { width: 44; height: 44; kind: Look.shape; color: w.soft; MIcon { anchors.centerIn: parent; size: 22; name: "celebration"; glyph: ""; color: w.acc } } T { anchors.verticalCenter: parent.verticalCenter; width: 230; wrapMode: Text.Wrap; text: Tr.t("The day is yours. Write down what should not be forgotten."); font.pixelSize: 13; color: w.fg2 } }
        Field { id: tcF; x: 14; width: 312; y: parent.height - 60; hint: Tr.t("Add a task") } } }

    // the one that is next, and nothing else: tick it and the next one comes up
    Component { id: tnext; Item { id: tn; implicitWidth: 400; implicitHeight: 84
        property bool adds: false; property string shown: w.nextUp ? w.nextUp.t : ""; property real go: 0
        readonly property string want: w.nextUp ? w.nextUp.t : ""; onWantChanged: if (w.still) shown = want; else swap.restart()
        SequentialAnimation { id: swap; NumberAnimation { target: tn; property: "go"; to: -1; duration: Look.ms(170); easing.type: Easing.InCubic } ScriptAction { script: { tn.shown = tn.want; tn.go = 1 } } NumberAnimation { target: tn; property: "go"; to: 0; duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: w.curve } }
        Rectangle { anchors.fill: parent; radius: Look.sq ? 0 : Look.rk * 42; color: w.soft }
        Item { x: 12; y: 12; width: 60; height: 60; scale: nm.pressed ? 0.9 : 1; Behavior on scale { Snap { } }
            Blob { anchors.fill: parent; kind: Look.shape; color: w.rest ? w.acc : w.track } MIcon { anchors.centerIn: parent; size: 28; name: w.rest ? "check" : "done_all"; glyph: ""; color: w.rest ? w.ink : w.acc; scale: nm.containsMouse && w.rest ? 1.15 : 1; Behavior on scale { Snap { } } }
            MouseArea { id: nm; anchors.fill: parent; enabled: !w.still && w.rest > 0; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: TodoSvc.toggle(TodoSvc.line[0]) } }
        Item { x: 86; y: 0; width: 250; height: 84; clip: true; visible: !tn.adds
            Column { width: parent.width; y: (84 - height) / 2 + tn.go * 34; opacity: 1 - Math.abs(tn.go); spacing: 1
                T { width: parent.width; elide: Text.ElideRight; text: tn.shown !== "" ? tn.shown : w.leftText; font.pixelSize: 18; font.weight: Font.Bold; color: w.fg }
                T { text: w.rest > 1 ? Tr.t("Next, and %1 more").replace("%1", w.rest - 1) : w.rest === 1 ? Tr.t("The last one") : Tr.t("The day is yours"); font.pixelSize: 12; font.weight: Font.Medium; color: w.dim } } }
        Field { id: nf; visible: tn.adds; x: 82; y: 19; width: 304; onBusyChanged: if (!busy && text === "") tn.adds = false }
        Btn { visible: !tn.adds; x: 400 - 16 - 42; y: 21; width: 42; height: 42; can: !w.still; opacity: 1; sign: "add"; onHit: { tn.adds = true; nf.start("") } } } }

    // your shape, a ring that closes, and what is next
    Component { id: tring; Item { implicitWidth: 240; implicitHeight: 240
        WavyArc { anchors.fill: parent; thick: 6; waves: 20; moving: false; value: Math.max(0.01, w.share); color: w.acc; track: w.track }
        Blob { id: rb; anchors.centerIn: parent; width: 196; height: 196; kind: Look.shape; color: w.soft; SlowSpin { turn: 360; period: 180000; running: w.live && rb.kind !== "circle" && rb.kind !== "square" } }
        Column { anchors.centerIn: parent; width: 136; spacing: 0
            T { visible: w.rest > 0; anchors.horizontalCenter: parent.horizontalCenter; kind: "number"; text: w.rest; font.pixelSize: 50; font.weight: Font.Bold; color: w.fg; height: 54 }
            MIcon { visible: w.rest === 0; anchors.horizontalCenter: parent.horizontalCenter; size: 46; name: "done_all"; glyph: ""; color: w.acc }
            T { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; lineHeight: 0.95; text: w.nextUp ? w.nextUp.t : w.leftText; font.pixelSize: 13; font.weight: Font.DemiBold; color: w.fg2 }
            Item { width: 1; height: 8 }
            Btn { visible: w.rest > 0; anchors.horizontalCenter: parent.horizontalCenter; main: true; sign: "check"; can: !w.still; opacity: 1; onHit: TodoSvc.toggle(TodoSvc.line[0]) } } } }

    // right on the wallpaper
    Component { id: tplain; Item { implicitWidth: 380; implicitHeight: 62 + Math.max(tpL.height, 8) + 46
        T { x: 8; y: 2; text: w.leftText; kind: "title"; font.pixelSize: 34; font.weight: Font.Bold; color: w.fg }
        Extra { x: 380 - 40; y: 8 }
        List { id: tpL; y: 56; width: 380; most: 7; bare: true; field: tpF }
        Field { id: tpF; x: 4; width: 300; small: true; y: parent.height - 42; hint: Tr.t("Add a task") } } }

    // ================= note =================
    readonly property string note: still && !Look.locked && wid === "note" && NoteSvc.full().length === 0 ? Tr.t("Ideas, a shopping list, the Wi-Fi password of a friend. Click and write.") : NoteSvc.now
    readonly property int pages: NoteSvc.notes.length
    // the text: click and write, it is kept by itself
    component Pad: Item { id: pd; property real px: 15; property color ink: w.fg; property color pale: w.dim; property int weight: Font.Medium; property string fam: Fonts.reading; readonly property alias busy: ta.activeFocus; property bool filling: false
        function fill() { if (ta.text === w.note) return; filling = true; ta.text = w.note; filling = false; fl.contentY = 0 }
        Component.onCompleted: fill()
        Connections { target: NoteSvc; function onTurned() { pd.fill() } } Connections { target: w; function onNoteChanged() { if (!ta.activeFocus) pd.fill() } }
        Flickable { id: fl; anchors.fill: parent; clip: true; contentHeight: ta.implicitHeight; boundsBehavior: Flickable.StopAtBounds; interactive: !w.still && contentHeight > height
            TextEdit { id: ta; width: fl.width; height: Math.max(fl.height, implicitHeight); wrapMode: TextEdit.Wrap; readOnly: w.still; enabled: !w.still; selectByMouse: true; color: pd.ink; selectionColor: w.acc; selectedTextColor: w.ink; font.family: pd.fam; font.pixelSize: pd.px; font.weight: pd.weight
                onCursorRectangleChanged: if (activeFocus) { if (cursorRectangle.y < fl.contentY) fl.contentY = cursorRectangle.y; else if (cursorRectangle.y + cursorRectangle.height > fl.contentY + fl.height) fl.contentY = cursorRectangle.y + cursorRectangle.height - fl.height }
                onTextChanged: if (!pd.filling && !w.still) NoteSvc.set(NoteSvc.at, text)
                onActiveFocusChanged: if (w.win) w.win.typing = activeFocus
                Keys.onEscapePressed: w.win.releaseKeys()
                Text { visible: ta.text === ""; width: parent.width; wrapMode: Text.Wrap; text: Tr.t("Write something. It is kept by itself."); color: pd.pale; font: ta.font } } }
        Connections { target: w.win; function onTypingChanged() { if (!w.win.typing && ta.activeFocus) w.win.releaseKeys() } } }
    // which note of how many, and what you can do with it
    component Foot: Item { id: ft; property color ink: w.fg; property color bed: w.chip; property bool open: true; height: 32
        Row { anchors.verticalCenter: parent.verticalCenter; spacing: 5
            Repeater { model: Math.min(9, w.pages); Rectangle { required property int index; readonly property bool on: index === NoteSvc.at; width: on ? 20 : 8; height: 8; radius: Look.sq ? 0 : Look.rk * 4; color: w.a(ft.ink, on ? 0.9 : 0.3); Behavior on width { Glide { } }
                MouseArea { anchors.fill: parent; anchors.margins: -7; anchors.leftMargin: -2; anchors.rightMargin: -3; enabled: !w.still; cursorShape: Qt.PointingHandCursor; onClicked: { Sfx.play("select"); NoteSvc.show(parent.index) } } } } }
        Row { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 4; opacity: ft.open && !w.still ? 1 : 0; visible: opacity > 0.01; Behavior on opacity { NumberAnimation { duration: 180 } }
            Btn { width: 32; height: 32; tint: ft.bed; paint: ft.ink; sign: NoteSvc.gone ? "undo" : "delete"; onHit: NoteSvc.gone ? NoteSvc.back() : NoteSvc.remove(NoteSvc.at) }
            Btn { width: 32; height: 32; tint: ft.bed; paint: ft.ink; sign: "content_copy"; onHit: Quickshell.execDetached(["wl-copy", "--", NoteSvc.now]) }
            Btn { width: 32; height: 32; tint: ft.bed; paint: ft.ink; sign: "add"; onHit: NoteSvc.add() } } }
    // a sheet of paper in your color, its corner folded over
    component Sheet: Canvas { id: sh; property color c: w.acc; property color fold: Qt.darker(c, 1.22); property real cut: 46; property real r: Look.sq ? 0 : Look.rk * 30; onCChanged: requestPaint(); onRChanged: requestPaint(); onCutChanged: requestPaint(); onWidthChanged: requestPaint(); onHeightChanged: requestPaint()
        onPaint: { const x = getContext("2d"), W = width, H = height; x.reset(); x.fillStyle = w.rgb(c); x.beginPath(); x.moveTo(r, 0); x.lineTo(W - r, 0); x.arcTo(W, 0, W, r, r); x.lineTo(W, H - cut); x.lineTo(W - cut, H); x.lineTo(r, H); x.arcTo(0, H, 0, H - r, r); x.lineTo(0, r); x.arcTo(0, 0, r, 0, r); x.closePath(); x.fill()
            const q = Math.min(r * 0.5, cut * 0.4); x.fillStyle = w.rgb(fold); x.beginPath(); x.moveTo(W, H - cut); x.lineTo(W - cut + q, H - cut); x.arcTo(W - cut, H - cut, W - cut, H - cut + q, q); x.lineTo(W - cut, H); x.closePath(); x.fill() } }
    Component { id: nsheet; Item { id: ns; implicitWidth: 290; implicitHeight: 290
        Sheet { anchors.fill: parent; cut: ns.up ? 62 : 46; Behavior on cut { Glide { } } } readonly property bool up: nh.hovered && !w.still; HoverHandler { id: nh }
        Pad { x: 24; y: 22; width: 242; height: 206; ink: w.ink; pale: w.a(w.ink, 0.6); px: 17; weight: Font.DemiBold }
        Foot { x: 22; y: 290 - 48; width: 196; ink: w.ink; bed: w.a(w.ink, 0.1); open: ns.up } } }
    // a few sheets on each other; a click on the ones behind brings the next note up
    Component { id: nstack; Item { id: st; implicitWidth: 320; implicitHeight: 320; property real flip: 0
        SequentialAnimation { id: flA; NumberAnimation { target: st; property: "flip"; to: 1; duration: Look.ms(210); easing.type: Easing.InCubic } ScriptAction { script: NoteSvc.show((NoteSvc.at + 1) % NoteSvc.notes.length) } NumberAnimation { target: st; property: "flip"; to: 0; duration: Look.ms(420); easing.type: Easing.BezierSpline; easing.bezierCurve: w.curve } }
        Repeater { model: [[w.acc2, 7], [w.acc, -5]]; Rectangle { required property var modelData; required property int index; x: 30; y: 30; width: 260; height: 260; radius: Look.sq ? 0 : Look.rk * 30; color: modelData[0]; opacity: 0.85; rotation: modelData[1] * (1 - 0.6 * st.flip) }  }
        MouseArea { anchors.fill: parent; enabled: !w.still && w.pages > 1; cursorShape: Qt.PointingHandCursor; onClicked: if (!flA.running) { Sfx.play("page-next"); flA.start() } }
        Rectangle { x: 30 + 120 * st.flip; y: 30 - 14 * st.flip; width: 260; height: 260; radius: Look.sq ? 0 : Look.rk * 30; rotation: 14 * st.flip; opacity: 1 - 0.9 * st.flip; color: w.pal ? Qt.alpha(w.soft, 1) : w.soft; HoverHandler { id: sh2 }
            MouseArea { anchors.fill: parent }
            Pad { x: 22; y: 20; width: 216; height: 180; px: 16 }
            Foot { x: 20; y: 260 - 46; width: 222; open: sh2.hovered } } } }
    Component { id: ncard; Item { implicitWidth: 380; implicitHeight: 236
        Card { anchors.fill: parent; k: w.bg; pal: w.pal } HoverHandler { id: ch }
        Rectangle { x: 20; y: 24; width: 4; height: 150; radius: Look.sq ? 0 : Look.rk * 2; color: ncP.busy ? w.acc : w.track; Behavior on color { ColorAnimation { duration: 200 } } }
        Pad { id: ncP; x: 40; y: 20; width: 318; height: 158 }
        Foot { x: 20; y: 236 - 46; width: 342; open: ch.hovered } } }
    // right on the wallpaper, big
    Component { id: nplain; Item { implicitWidth: 460; implicitHeight: 210
        HoverHandler { id: ph } Pad { x: 8; y: 4; width: 444; height: 162; px: 28; weight: Font.Bold; fam: Fonts.title } Foot { x: 8; y: 172; width: 444; open: ph.hovered } } }
}
