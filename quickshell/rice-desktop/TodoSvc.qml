pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// V10.02: your tasks (~/.config/rice/todo.json: [{ "t": text, "done": false, "star": false }, ...], the file the To-do widget had before
// V8.50, so an old list is back). Every To-do on the desktop shows this one list.
Singleton {
    id: td
    property var items: []
    readonly property int count: items.length
    readonly property int left: items.filter(function(x) { return !x.done }).length
    readonly property int done: count - left
    readonly property int most: 200
    // how they stand: the starred ones, the others, the done ones. order[i]: the place of task i
    readonly property var line: items.map(function(x, i) { return i }).sort(function(a, b) { const k = function(i) { const x = td.items[i]; return x.done ? 2 : x.star ? 0 : 1 }; return k(a) - k(b) || a - b })
    readonly property var order: { const o = []; for (let i = 0; i < line.length; i++) o[line[i]] = i; return o }
    readonly property var next: left > 0 ? items[line[0]] : null
    // taken away a moment ago: [[place, task], ...]
    property var gone: []
    Timer { id: goneT; interval: 7000; onTriggered: td.gone = [] }
    property bool shift: false                 // the numbers of the tasks move (one is gone): nothing flies through the list
    function clean(j) {
        return (Array.isArray(j) ? j : []).filter(function(x) { return x && typeof x.t === "string" && x.t.trim() !== "" }).slice(0, most)
            .map(function(x) { return { t: x.t.trim().slice(0, 200), done: x.done === true, star: x.star === true } })
    }
    FileView { id: f; path: Quickshell.env("HOME") + "/.config/rice/todo.json"; watchChanges: true; printErrors: false; atomicWrites: true
        onFileChanged: reload()
        onLoaded: { try { const n = td.clean(JSON.parse(text())); if (JSON.stringify(n) !== JSON.stringify(td.items)) { td.shift = true; td.items = n; td.shift = false } } catch (e) { } } }
    function put(l) { items = l; f.setText(JSON.stringify(l, null, 1) + "\n") }
    function with_(i, o) { const l = items.slice(); l[i] = Object.assign({}, l[i], o); put(l) }
    function toggle(i) { if (!items[i]) return; const d = !items[i].done; Sfx.play(d ? "switch-on" : "switch-off"); with_(i, { done: d }) }
    function star(i) { if (!items[i]) return; Sfx.play("click"); with_(i, { star: !items[i].star }) }
    // "!" in front: a starred one
    function add(t) { let s = t.trim(); const st = s[0] === "!"; if (st) s = s.slice(1).trim(); if (s === "" || count >= most) return false; Sfx.play("add"); put(items.concat([{ t: s.slice(0, 200), done: false, star: st }])); return true }
    function rename(i, t) { const s = t.trim(); if (!items[i]) return; if (s === "") remove([i]); else with_(i, { t: s.slice(0, 200) }) }
    function remove(l) {
        if (!l.length) return
        Sfx.play("remove"); gone = l.slice().sort(function(a, b) { return a - b }).map(function(i) { return [i, td.items[i]] }); goneT.restart()
        shift = true; put(items.filter(function(x, i) { return l.indexOf(i) < 0 })); shift = false
    }
    function clear() { remove(items.map(function(x, i) { return x.done ? i : -1 }).filter(function(i) { return i >= 0 })) }
    function back() { const l = items.slice(); for (const g of gone) l.splice(g[0], 0, g[1]); gone = []; goneT.stop(); Sfx.play("add"); shift = true; put(l); shift = false }
}
