.pragma library
// What you draw on a screenshot (Snip.qml): every shape is { t, c (color), w (width) } with points p or two corners x1 y1 x2 y2, in the
// pixels of the screen. Ends are round, a line bends softly through its points, an arrow thins out to its tail.
function lum(hex) { const h = String(hex).slice(-6); const n = parseInt(h, 16); return (0.299 * (n >> 16 & 255) + 0.587 * (n >> 8 & 255) + 0.114 * (n & 255)) / 255 }
function radius(w) { return w * 2.4 + 9 }
function fontPx(w) { return Math.round(w * 4 + 14) }
function path(c, p) {
    c.beginPath(); c.moveTo(p[0].x, p[0].y)
    for (let i = 1; i < p.length - 1; i++) c.quadraticCurveTo(p[i].x, p[i].y, (p[i].x + p[i + 1].x) / 2, (p[i].y + p[i + 1].y) / 2)
    c.lineTo(p[p.length - 1].x, p[p.length - 1].y)
}
function arrow(c, s) {
    const a = Math.atan2(s.y2 - s.y1, s.x2 - s.x1), len = Math.hypot(s.x2 - s.x1, s.y2 - s.y1), h = Math.min(len, Math.max(18, s.w * 4.8)), d = Math.max(0, len - h * 0.8)
    const nx = -Math.sin(a), ny = Math.cos(a), bx = s.x1 + Math.cos(a) * d, by = s.y1 + Math.sin(a) * d, t = s.w * 0.28, e = s.w * 0.62
    c.beginPath()
    c.moveTo(s.x1 + nx * t, s.y1 + ny * t); c.lineTo(bx + nx * e, by + ny * e); c.lineTo(bx - nx * e, by - ny * e); c.lineTo(s.x1 - nx * t, s.y1 - ny * t)
    c.closePath(); c.fill()
    c.beginPath(); c.arc(s.x1, s.y1, t, 0, Math.PI * 2); c.fill()
    // (its head has soft corners: the same color goes round it once more)
    const k = Math.max(1.5, s.w * 0.5), q = len - k
    const q1 = len - h + k * 0.5
    function at(l, o) { return [s.x1 + Math.cos(a) * l + nx * o, s.y1 + Math.sin(a) * l + ny * o] }
    const A = at(q, 0), B = at(q1, h * 0.46), C = at(len - h * 0.72, 0), E = at(q1, -h * 0.46)
    c.beginPath(); c.moveTo(A[0], A[1]); c.lineTo(B[0], B[1]); c.lineTo(C[0], C[1]); c.lineTo(E[0], E[1]); c.closePath()
    c.lineWidth = k; c.lineJoin = "round"; c.fill(); c.stroke()
}
function draw(c, s, family, square) {
    c.save()
    c.strokeStyle = s.c; c.fillStyle = s.c; c.lineWidth = s.w; c.lineCap = square ? "butt" : "round"; c.lineJoin = square ? "miter" : "round"
    const x = Math.min(s.x1, s.x2), y = Math.min(s.y1, s.y2), w = Math.abs(s.x2 - s.x1), h = Math.abs(s.y2 - s.y1)
    if (s.t === "pen") { path(c, s.p); c.stroke() }
    else if (s.t === "mark") { c.globalAlpha = 0.42; c.lineWidth = s.w * 3.4 + 6; c.lineCap = "butt"; path(c, s.p); c.stroke() }
    else if (s.t === "arrow") arrow(c, s)
    else if (s.t === "box") { const r = square ? 0 : Math.min(w / 2, h / 2, s.w * 1.6 + 4); c.beginPath(); if (r > 0) c.roundedRect(x, y, w, h, r, r); else c.rect(x, y, w, h); c.stroke() }
    else if (s.t === "oval") { c.beginPath(); c.ellipse(x, y, w, h); c.stroke() }
    else if (s.t === "step") {
        const r = radius(s.w)
        c.beginPath(); c.arc(s.x, s.y, r + 2.5, 0, Math.PI * 2); c.fillStyle = "rgba(255,255,255,0.92)"; c.fill()
        c.beginPath(); c.arc(s.x, s.y, r, 0, Math.PI * 2); c.fillStyle = s.c; c.fill()
        c.fillStyle = lum(s.c) > 0.6 ? "#101010" : "#ffffff"
        c.font = "bold " + Math.round(r * 1.15) + "px " + family
        c.textAlign = "center"; c.textBaseline = "middle"; c.fillText(String(s.n), s.x, s.y + r * 0.06)
    } else if (s.t === "text") {
        const px = fontPx(s.w)
        c.font = "bold " + px + "px " + family; c.textBaseline = "top"; c.textAlign = "left"
        c.lineWidth = Math.max(3, px * 0.14); c.lineJoin = "round"; c.strokeStyle = lum(s.c) > 0.45 ? "rgba(0,0,0,0.6)" : "rgba(255,255,255,0.75)"
        c.strokeText(s.s, s.x, s.y); c.fillText(s.s, s.x, s.y)
    }
    c.restore()
}
