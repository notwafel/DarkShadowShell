.pragma library
// V9.1.3: how a card pours out of the bar and goes back into it (BarPop.qml, Pour.qml, LauncherM3.qml): one feel for all of
// them. `t` runs evenly, 0 the card is in the bar, 1 it is all there; every function gives a part of the full size.
// Island cards reveal their content at its final size. Other cards can scale it with fit() and seen().
function clamp(x) { return Math.max(0, Math.min(1, x)) }
function smooth(x) { const t = clamp(x); return t * t * (3 - 2 * t) }
// The card starts to grow while its host rounds into it. Widen only once the corners have met.
function joinProgress(t, span) { return clamp(t / span) }
function joinHeight(t, span) { return span > 0 ? t * (0.25 + 0.75 * smooth(joinProgress(t, span))) : t }
function joinWidth(t, span) { return clamp((t - span) / (1 - span)) }
function joinInset(host, t, span) { return host && span > 0 ? host.hr * (1 - smooth(joinProgress(t, span))) : 0 }
// Island width settles before height, with no overshoot or change of curve on close.
// Leave room for sideways growth when a group on the bar is wider than its menu.
function islandPart(width, hostWidth, sourceWidth) {
    return Math.min(0.97, Math.min(hostWidth, Math.max(sourceWidth, width * 0.55)) / Math.max(1, width))
}
function islandWidth(t, part) { return part + (1 - part) * smooth(t / 0.66) }
function islandHeight(t) { return smooth(t) }
// The player and joined bar cards use the same path from the host to their resting rectangle.
function islandBox(t, width, height, area, startCenter, targetCenter, part, inset, hostWidth = 0) {
    const depth = height * islandHeight(t)
    const limit = hostWidth > 0 ? hostWidth + depth * Math.max(2, (width - hostWidth) / Math.max(1, height)) : area
    const w = Math.min(area, limit, Math.max(20, width * islandWidth(t, part) - 2 * inset))
    const center = startCenter + (targetCenter - startCenter) * smooth(t / 0.66)
    return { x: Math.max(0, Math.min(area - w, center - w / 2)), width: w, height: depth }
}

// Keep a shoulder on each edge when the screen allows it. Center near-equal widths.
function trayLeft(left, width, area, hostX, hostWidth) {
    const center = hostX + (hostWidth - width) / 2
    const travel = Math.max(0, Math.abs(hostWidth - width) / 2 - 22)
    return Math.max(8, Math.min(area - width - 8,
        Math.max(center - travel, Math.min(center + travel, left))))
}

function back(x, s) { const p = clamp(x) - 1; return 1 + (s + 1) * p * p * p + s * p * p }
// the height: quickly out, with a little give; on the way back slowly off and then into the bar
function high(t, out, give) { return out ? back(t / 0.88, give) : 1 - Math.pow(1 - clamp(t), 2.2) }
// the width: from `part` of it to all of it, a moment after the height
function wide(t, out, give, part) { return part + (1 - part) * (out ? back((t - 0.05) / 0.95, give * 0.6) : 1 - Math.pow(1 - clamp(t), 2.6)) }
// (a style whose cards start wide, `broad`, does not shrink the inside with the height: it would lie small in a wide card. There it
// is seen a little later instead)
function fit(w, h, broad) { return Math.max(0.01, Math.min(1, w, h + (1 - h) * broad * 0.95)) }
function seen(w, h, out, broad) { const k = Math.min(1, w, h) - 0.2 * broad; return clamp(out ? (k - 0.32) / (0.36 - 0.1 * broad) : (k - 0.24) / (0.46 - 0.12 * broad)) }
// it turns round on its way: the t of the other direction with the same height, so nothing jumps
function turn(t, out, give) {
    const h = clamp(high(t, !out, give))
    if (!out) return 1 - Math.pow(1 - h, 1 / 2.2)
    let a = 0, b = 0.6
    for (let i = 0; i < 18; i++) { const m = (a + b) / 2; if (high(m, true, give) < h) a = m; else b = m }
    return a
}
