const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

const source = path.join(__dirname, "../quickshell/rice-desktop/widget-coverage.js")
const { recedingEdges, sample, sameRects } = vm.runInNewContext(
    fs.readFileSync(source, "utf8").replace(/^\.pragma library/, "") +
    "\n;({ recedingEdges, sample, sameRects })",
)
const box = (x, y, w, h, id = "0x1") => [x, y, w, h, id]
const rects = (edges, progress) => JSON.parse(JSON.stringify(sample(edges, progress)))

const start = box(0, 0, 200, 200)
const moved = box(150, 100, 200, 200)
const edges = recedingEdges([start], [moved])
assert.deepEqual(rects(edges, 0), [box(0, 0, 350, 300)])
assert.deepEqual(rects(edges, 0.5), [box(75, 50, 275, 250)])
assert.deepEqual(rects(edges, 1), [moved])

const reversed = box(-50, 25, 200, 200)
const reverse = recedingEdges(rects(edges, 0.5), [reversed])
assert.deepEqual(rects(reverse, 0), [box(-50, 25, 400, 275)])
assert.deepEqual(rects(reverse, 1), [reversed])

const next = box(300, 100, 200, 200)
const continued = recedingEdges(rects(edges, 0.5), [next])
assert.deepEqual(rects(continued, 0), [box(75, 50, 425, 250)])
assert.deepEqual(rects(continued, 1), [next])

const replacement = box(150, 100, 200, 200, "0x2")
assert.deepEqual(rects(recedingEdges([start], [replacement]), 0), [replacement])
assert.deepEqual(rects(recedingEdges([start], []), 0), [])
assert.ok(sameRects([start], [box(0, 0, 200, 200)]))
assert.ok(!sameRects([start], [moved]))
console.log("widget-coverage: smooth reveal, immediate occlusion, direction changes and window replacement")
