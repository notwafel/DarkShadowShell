.pragma library

// Match windows by address. When a window moves over the widget, cover those pixels
// immediately. Let the receding edges reveal the widget over the next few frames.
function sameRects(a, b) {
    return a.length === b.length && a.every((box, i) =>
        box.length === b[i].length && box.every((value, j) => value === b[i][j]))
}

function recedingEdges(previous, current) {
    const byId = new Map(previous.filter(box => box[4]).map(box => [box[4], box]))
    return current.map(box => {
        const old = byId.get(box[4])
        const [x, y, w, h] = box
        const rect = [x, y, x + w, y + h]
        const from = old ? [Math.min(x, old[0]), Math.min(y, old[1]),
            Math.max(rect[2], old[0] + old[2]), Math.max(rect[3], old[1] + old[3])] : rect
        return { id: box[4], rect, from, moves: from.some((edge, i) => edge !== rect[i]) }
    })
}

function sample(edges, progress) {
    return edges.map(({ id, rect, from, moves }) => {
        const [l, t, r, b] = moves ? rect.map((edge, i) => from[i] + (edge - from[i]) * progress) : rect
        return [l, t, r - l, b - t, id]
    })
}
