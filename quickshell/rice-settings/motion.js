.pragma library
// V9.1.4: the motion styles (Settings > Motion), so that the pictures play exactly what Hyprland does. DATA comes from
// bin/hypr-set: `python3 tests/motion.py --write` puts it here again after a change there.
const DATA = {"springs":{"ds-spatial":[1,380,31],"ds-spatial-slow":[1,260,27],"ds-place":[1,420,41],"ds-drop":[1,260,25],"ds-rail":[1,300,32],"ds-jelly":[1,320,20],"ds-jelly-ws":[1,280,26],"ds-swift":[1,900,60]},"beziers":{"ds-stream":[[0.16,1.0],[0.3,1.0]],"ds-petal":[[0.22,0.9],[0.2,1.0]],"ds-comet":[[0.08,0.9],[0.1,1.0]],"ds-leave":[[0.4,0.0],[0.9,0.5]],"ds-fade":[[0.3,0.0],[0.4,1.0]],"ds-emph":[[0.05,0.7],[0.1,1.0]],"ds-emph-out":[[0.3,0.0],[0.8,0.15]]},"styles":{"material":{"windows":[5,"spring","ds-spatial","popin 80%"],"windowsIn":[5,"spring","ds-spatial","popin 80%"],"windowsOut":[2,"bezier","ds-emph-out","popin 88%"],"windowsMove":[5,"spring","ds-spatial",null],"workspaces":[5,"spring","ds-spatial-slow","slidefade 30%"],"specialWorkspace":[5,"spring","ds-spatial-slow","slidefadevert 25%"],"fadeIn":[1.5,"bezier","ds-fade",null],"fadeOut":[1.6,"bezier","ds-fade",null],"layersIn":[4,"bezier","ds-emph","popin 90%"],"layersOut":[2,"bezier","ds-emph-out","popin 93%"]},"stream":{"windows":[4,"bezier","ds-stream","popin 88%"],"windowsIn":[4,"bezier","ds-stream","popin 88%"],"windowsOut":[1.8,"bezier","ds-leave","popin 92%"],"windowsMove":[4,"spring","ds-place",null],"workspaces":[4.5,"bezier","ds-stream","slidefade 35%"],"specialWorkspace":[4,"bezier","ds-stream","slidefadevert 20%"],"fadeIn":[1.8,"bezier","ds-fade",null],"fadeOut":[1.6,"bezier","ds-fade",null],"layersIn":[3,"bezier","ds-stream","popin 94%"],"layersOut":[1.6,"bezier","ds-leave","popin 95%"]},"drop":{"windows":[5,"spring","ds-drop","slide top"],"windowsIn":[5,"spring","ds-drop","slide top"],"windowsOut":[2.4,"bezier","ds-leave","slide bottom"],"windowsMove":[4,"spring","ds-drop",null],"workspaces":[5,"spring","ds-rail","slidevert"],"specialWorkspace":[5,"spring","ds-rail","slidevert"],"fadeIn":[1.4,"bezier","ds-fade",null],"fadeOut":[2.2,"bezier","ds-fade",null],"layersIn":[4,"bezier","ds-stream","slide"],"layersOut":[2,"bezier","ds-leave","slide"]},"bloom":{"windows":[4.2,"bezier","ds-petal","gnomed"],"windowsIn":[4.2,"bezier","ds-petal","gnomed"],"windowsOut":[2.2,"bezier","ds-leave","gnomed"],"windowsMove":[4.2,"bezier","ds-petal",null],"workspaces":[4.5,"bezier","ds-petal","slidefadevert 25%"],"specialWorkspace":[4.2,"bezier","ds-petal","slidefadevert 15%"],"fadeIn":[2.4,"bezier","ds-fade",null],"fadeOut":[2.2,"bezier","ds-fade",null],"layersIn":[3.2,"bezier","ds-petal","popin 90%"],"layersOut":[1.8,"bezier","ds-leave","popin 94%"]},"comet":{"windows":[3.2,"bezier","ds-comet","slide"],"windowsIn":[3.2,"bezier","ds-comet","slide"],"windowsOut":[1.7,"bezier","ds-leave","slide"],"windowsMove":[3,"spring","ds-swift",null],"workspaces":[3.4,"bezier","ds-comet","slide"],"specialWorkspace":[3.2,"bezier","ds-comet","slidevert"],"fadeIn":[1,"bezier","ds-fade",null],"fadeOut":[1.6,"bezier","ds-fade",null],"layersIn":[2.6,"bezier","ds-comet","slide"],"layersOut":[1.5,"bezier","ds-leave","slide"]},"jelly":{"windows":[6,"spring","ds-jelly","popin 72%"],"windowsIn":[6,"spring","ds-jelly","popin 72%"],"windowsOut":[1.8,"bezier","ds-leave","popin 78%"],"windowsMove":[6,"spring","ds-jelly",null],"workspaces":[6,"spring","ds-jelly-ws","slide"],"specialWorkspace":[6,"spring","ds-jelly-ws","slidevert"],"fadeIn":[1.6,"bezier","ds-fade",null],"fadeOut":[1.6,"bezier","ds-fade",null],"layersIn":[3.4,"bezier","ds-stream","popin 85%"],"layersOut":[1.6,"bezier","ds-leave","popin 90%"]},"feather":{"windows":[2,"bezier","ds-stream","popin 97%"],"windowsIn":[2,"bezier","ds-stream","popin 97%"],"windowsOut":[1.3,"bezier","ds-leave","popin 98%"],"windowsMove":[2,"bezier","ds-stream",null],"workspaces":[2,"bezier","ds-fade","fade"],"specialWorkspace":[2,"bezier","ds-fade","fade"],"fadeIn":[1.6,"bezier","ds-fade",null],"fadeOut":[1.3,"bezier","ds-fade",null],"layersIn":[1.6,"bezier","ds-stream","fade"],"layersOut":[1.2,"bezier","ds-leave","fade"]}}}

// how a leaf (windowsIn, workspaces ...) is on its way: ms after its start, with the speed in percent. 0 .. 1, a spring goes past 1
const tables = {}
function bez(name, x) {
    if (x <= 0) return 0
    if (x >= 1) return 1
    let t = tables[name]
    if (!t) {
        const p = DATA.beziers[name], N = 128
        t = []
        // even steps on x, read off a fine walk along the curve
        let j = 0, px = 0, py = 0
        for (let i = 0; i <= 1024 && j <= N; i++) {
            const u = i / 1024, v = 1 - u
            const cx = 3 * v * v * u * p[0][0] + 3 * v * u * u * p[1][0] + u * u * u, cy = 3 * v * v * u * p[0][1] + 3 * v * u * u * p[1][1] + u * u * u
            while (j <= N && j / N <= cx + 1e-9) { const w = cx - px; t.push(w > 1e-9 ? py + (cy - py) * (j / N - px) / w : cy); j++ }
            px = cx; py = cy
        }
        while (t.length <= N) t.push(1)
        tables[name] = t
    }
    const f = x * 128, i = Math.floor(f)
    return t[i] + (t[Math.min(128, i + 1)] - t[i]) * (f - i)
}
function spring(name, s) {
    if (s <= 0) return 0
    const p = DATA.springs[name], w = Math.sqrt(p[1] / p[0]), z = p[2] / (2 * Math.sqrt(p[1] * p[0]))
    if (z < 0.999) { const d = w * Math.sqrt(1 - z * z); return 1 - Math.exp(-z * w * s) * (Math.cos(d * s) + z * w / d * Math.sin(d * s)) }
    return 1 - Math.exp(-w * s) * (1 + w * s)
}
function at(style, leaf, ms, pct) {
    const l = DATA.styles[style][leaf], t = ms * (pct || 100) / 100
    return l[1] === "spring" ? spring(l[2], t / 1000) : bez(l[2], t / (l[0] * 100))
}
function kind(style, leaf) { return DATA.styles[style][leaf][3] || "" }
// a window on its way (k: 0 not there .. 1 in its place): its rect inside the screen W x H
function windowAt(st, k, r, W, H) {
    if (st.indexOf("popin") === 0) { const m = parseInt(st.split(" ")[1]) / 100, q = m + (1 - m) * k; return { x: r.x + r.w * (1 - q) / 2, y: r.y + r.h * (1 - q) / 2, w: r.w * q, h: r.h * q } }
    if (st === "gnomed") return { x: r.x, y: r.y + r.h * (1 - k) / 2, w: r.w, h: Math.max(0, r.h * k) }
    // slide: from the side it says, else from the nearest edge
    let side = st.split(" ")[1] || ""
    if (side === "") {
        const mx = r.x + r.w / 2, my = r.y + r.h / 2, d = { bottom: H - my, left: mx, right: W - mx, top: my }
        side = "bottom"
        for (const n of ["left", "right", "top"]) if (d[n] < d[side] - 0.5) side = n
    }
    const f = side === "bottom" ? { x: r.x, y: H } : side === "left" ? { x: r.x - r.w, y: r.y } : side === "right" ? { x: r.x + r.w, y: r.y } : { x: r.x, y: -r.h }
    return { x: f.x + (r.x - f.x) * k, y: f.y + (r.y - f.y) * k, w: r.w, h: r.h }
}
// a workspace on its way: where it is moved to and how much of it is seen. dir 1: it comes from the right (or below), and the old
// one leaves to the other side
function workspaceAt(st, k, dir, leaving, W, H) {
    if (st === "fade") return { x: 0, y: 0, a: leaving ? 1 - k : k }
    const vert = st.indexOf("vert") > 0, soft = st.indexOf("slidefade") === 0, n = soft ? parseInt(st.split(" ")[1]) / 100 : 1
    const off = (vert ? H : W) * n * dir * (leaving ? -k : 1 - k)
    return { x: vert ? 0 : off, y: vert ? off : 0, a: soft ? Math.max(0, Math.min(1, leaving ? 1 - k : k)) : 1 }
}
