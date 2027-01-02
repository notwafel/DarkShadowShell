import QtQuick

// A section: a tonal circle with a symbol for it, its name and a short line under it (V4.88). The symbol comes from
// the words of the name (in English, also when Settings speaks another language); `sym` and `icon` pick one.
// V9.2.7: the arrow at its end folds it: what belongs to it (everything up to the next title) goes away until you open it again.
// It stays the way you left it.
Item {
    id: st
    property string text: ""
    property string sub: ""
    property string sym: ""
    property string icon: ""
    property real topPadding: 22
    property bool fixed: false                    // true: this one cannot be folded
    readonly property string pick: sym.length ? sym : Symbols.of(I18n.en(text))
    readonly property bool plain: Prefs.winLook === "dynamic"      // V10, the Material window: only the words
    onPlainChanged: nameT.basePx = plain ? 15 : 19          // (T.qml keeps the size it began with)
    property bool any: false                      // something stands under it (a title alone has nothing to fold)
    function count() { any = members().some(function(x) { return x.visible || st.folded }) }
    readonly property bool can: !fixed && any && !!parent && parent.foldable === true && text !== ""
    readonly property string key: can ? parent.foldId + "|" + I18n.en(text) : ""
    readonly property bool folded: can && Prefs.folds[key] === true
    width: parent ? parent.width : 400
    height: topPadding + (folded ? 44 : Math.max(44, col.implicitHeight)) + 6

    // ---------- folding ----------
    // every item of the section gets a Binding that hides it; when it goes, the item's own `visible` is back as it was
    property var held: []
    Component { id: hideC; Binding { property: "visible"; value: false; when: true; restoreMode: Binding.RestoreBindingOrValue } }
    function members() {
        const c = parent ? parent.children : [], out = []
        let i = 0
        while (i < c.length && c[i] !== st) i++
        for (i++; i < c.length; i++) {
            if (c[i].sub !== undefined && c[i].topPadding !== undefined && c[i].pick !== undefined) break
            out.push(c[i])
        }
        return out
    }
    function sync() {
        if (!can) return
        const m = folded ? members() : []
        const stay = []
        for (const h of held) {
            if (m.indexOf(h.item) >= 0) { stay.push(h); continue }
            try { h.b.when = false; h.b.destroy() } catch (e) { }       // (the item may be gone with its page)
        }
        for (const it of m) if (!stay.some(function(h) { return h.item === it })) stay.push({ item: it, b: hideC.createObject(st, { target: it }) })
        held = stay
    }
    onFoldedChanged: { if (parent && parent.fold) parent.fold(); sync() }
    Component.onCompleted: Qt.callLater(count)
    Connections { target: st.parent; ignoreUnknownSignals: true
        function onChildrenChanged() { Qt.callLater(st.count); if (st.folded) Qt.callLater(st.sync) }
        function onVisibleChildrenChanged() { if (!st.any) Qt.callLater(st.count) } }
    function toggle() { if (!can) return; Sfx.play("click"); Prefs.setFold(key, !folded) }
    function open() { if (folded) Prefs.setFold(key, false) }

    // the symbol in a tonal circle; one with no symbol of its own gets a spark, never an empty circle (V8.30)
    Rectangle {
        id: badge
        visible: !st.plain
        x: 4; y: st.topPadding
        width: 44; height: 44; radius: M3.sq ? 0 : M3.rk * (15 * M3.shapeK)
        color: M3.tone.box
        Icon { anchors.centerIn: parent; name: st.pick !== "" ? st.pick : (st.icon !== "" ? "" : "auto_awesome"); glyph: st.icon; size: 21; color: M3.tone.inkBox }
    }
    Column {
        id: col
        x: st.plain ? 18 : badge.x + badge.width + 14
        y: st.topPadding + (st.sub.length && !st.folded ? 0 : st.plain ? 14 : 10)
        width: st.width - x - (st.can ? 56 : 4)
        spacing: 2
        T { id: nameT; kind: "title"; text: st.text; font.pixelSize: st.plain ? 15 : 19; font.weight: Font.DemiBold; color: st.plain ? M3.inkDim : M3.ink; width: parent.width; elide: Text.ElideRight }
        T { kind: "reading"; visible: st.sub.length > 0 && !st.folded; text: st.sub; color: M3.inkDim; font.pixelSize: 12; width: parent.width; wrapMode: Text.WordWrap }
    }
    Rectangle {
        visible: st.can
        anchors.right: parent.right; anchors.rightMargin: 8; y: st.topPadding + 4
        width: 36; height: 36; radius: M3.sq ? 0 : M3.rk * (fm.pressed ? 12 : 18)
        color: fm.containsMouse ? M3.surfaceHighest : M3.alpha(M3.surfaceHighest, st.folded ? 0.7 : 0)
        Behavior on radius { NumberAnimation { duration: 150 } }
        Behavior on color { ColorAnimation { duration: 140 } }
        Icon { anchors.centerIn: parent; name: "expand_more"; glyph: "\uf078"; size: 22; color: M3.inkDim
            rotation: st.folded ? -90 : 0; Behavior on rotation { NumberAnimation { duration: M3.d(320); easing.type: M3.springy; easing.overshoot: 1.3 * Prefs.bounce } } }
    }
    MouseArea { id: fm; y: st.topPadding - 4; width: parent.width; height: parent.height - y; enabled: st.can; hoverEnabled: st.can; cursorShape: st.can ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: st.toggle() }
}
