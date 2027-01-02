import QtQuick

// The background of a desktop widget; its colors come from the widget's palette (WPal.qml).
//   DarkShadow: frosted glass over your blurred wallpaper (or a plain dark card, or solid when blur is off / Light mode)
//   Google:     a soft card tinted with your theme color, rounder corners
//   Outline:    no fill, only a thin line; the text sits right on the wallpaper
Rectangle {
    id: cd
    property real k: 1     // 0 = no background, 1 = normal
    property var pal: null
    readonly property bool glass: Look.blur && !Look.flat
    radius: Look.sq ? 0 : Look.rk * (pal ? pal.radius : 26)
    // tell the widget's window about this card (niri blurs behind the cards only)
    property var holderItem: null
    Component.onCompleted: {
        for (let p = parent; p; p = p.parent) if (p.widgetHolder === true) { holderItem = p; p.cards = p.cards.concat([this]); break }
    }
    Component.onDestruction: if (holderItem) { const me = this; holderItem.cards = holderItem.cards.filter(c => c !== me) }
    color: pal ? pal.cardColor : Qt.rgba(0.10, 0.10, 0.115, 0.46 * k)
    border.width: pal ? pal.edgeWidth : 1
    border.color: pal ? pal.edge : Look.veil(0.10 * k)
    // V10: what the style draws on it (Skin.qml). Clear glass bends the piece of the wallpaper that lies under it
    Loader { anchors.fill: parent; active: Look.skin !== "material"; sourceComponent: Skin {
        r: cd.radius; k: cd.pal ? cd.pal.k : cd.k; live: true
        tint: cd.pal && cd.pal.light ? Qt.rgba(1, 1, 1, 0.38) : Qt.rgba(0.04, 0.045, 0.06, 0.3)
        spot: {
            const h = cd.holderItem, w = h ? h.win : null
            if (!Look.clear || !w || !w.bw || !w.bh) return null
            const e = [h.width, h.height, cd.x, cd.y, cd.width, cd.height, w.sc], p = cd.mapToItem(h, 0, 0), q = w.free ? 1 : w.sc
            return { x: (w.px + p.x * q) / w.bw, y: (w.py + p.y * q) / w.bh, w: cd.width * q / w.bw, h: cd.height * q / w.bh, a: w.bw / w.bh }
        } } }
    Frame { opacity: parent.k > 0.02 && Look.skin !== "manga" && Look.skin !== "terminal" ? 1 : 0 }      // V4.98 Minimal mode
    // a soft shadow under the card (Settings > Desktop > Windows > Shell shadows)
    Shadow { keep: true; z: -1; anchors.fill: parent; radius: Look.sq ? 0 : (parent.radius); on: Look.shadows && Look.shadowWidgets && parent.k > 0.02 && parent.color.a > 0.05
        size: Look.shadowSize * 0.8; strength: Look.shadowStrength * 0.8 }
    // a soft light along the top edge of the glass
    Rectangle {
        visible: (pal ? pal.shine : parent.glass) && parent.k > 0.02
        anchors.fill: parent
        radius: Look.sq ? 0 : (parent.radius)
        opacity: 0.6 * parent.k
        gradient: Gradient {
            GradientStop { position: 0; color: Look.veil(0.07) }
            GradientStop { position: 0.45; color: Look.veil(0.0) }
        }
    }
    // Christmas: fresh snow on it (Fest.qml)
    Loader { active: Fest.caps && !(Fest.onWids && !Fest.calm && !Look.locked) && !Look.sq && parent.k > 0.02 && parent.color.a > 0.05 && parent.width > 110; width: parent.width; sourceComponent: SnowCap { r: cd.radius; size: 0.86 } }
}
