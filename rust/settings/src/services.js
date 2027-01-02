// The services Quickshell brings along, for the files that ask for them: the players (Mpris), the battery (UPower), the sound
// (Pipewire), the tray, the notifications, the windows and Hyprland. Each one starts when a file first says its name.
(function(g) {
"use strict"
const props = {}, hooks = g.__hooks = {}, about = {}
const bus = __qt.bus, thing = __qt.thing, soon = __qt.soon, DBUS = "org.freedesktop.DBus", PROPS = "org.freedesktop.DBus.Properties", made = {}
const S = 0, SYS = 1
function list(l) { return thing({ values: l || [] }) }
function call(sys, to, path, iface, member, sig, args, cb) { bus.call(sys, to, path, iface, member, sig || "", args || [], cb) }
function all(sys, to, path, iface, cb) { call(sys, to, path, PROPS, "GetAll", "s", [iface], (a, e) => cb(a ? a[0] : null, e)) }
function set(o, v) { for (const k in v) if (o[k] !== v[k]) o[k] = v[k] }
function start(name, make) { Object.defineProperty(g, name, { configurable: true, get() { if (!made[name]) { made[name] = true; __qt.quiet(() => { made[name] = make() }) } return made[name] === true ? undefined : made[name] } }) }
// who has a name on the bus, and who takes it
const named = []
function watch(sys, f) { if (!named.some(n => n[0] === sys)) bus.on(sys, "sender='org.freedesktop.DBus',interface='org.freedesktop.DBus',member='NameOwnerChanged'", m => { for (const n of named.slice()) if (n[0] === sys) n[1](m.args[0], m.args[1], m.args[2]) }); named.push([sys, f]) }

// ---------- the players ----------
start("Mpris", () => {
    const P = "org.mpris.MediaPlayer2.", PI = "org.mpris.MediaPlayer2.Player", PATH = "/org/mpris/MediaPlayer2", box = list(), known = {}
    const states = { Playing: 1, Paused: 2, Stopped: 0 }
    function join(name, owner) {
        if (known[name] || name === P + "playerctld") return
        const p = known[name] = thing({ dbusName: name, uniqueId: 0 }, "MprisPlayer"); p.__x = { owner: owner, pos: 0, at: 0, rate: 1, can: {}, here: false, url: "", track: "" }
        const go = (m, sig, a) => call(S, name, PATH, PI, m, sig, a)
        p.__do = (m, v) => { if (m === "seek") go("Seek", "x", [Math.round(v * 1e6)]); else if (m === "raise") call(S, name, PATH, "org.mpris.MediaPlayer2", "Raise"); else go({ togglePlaying: "PlayPause", play: "Play", pause: "Pause", next: "Next", previous: "Previous", stop: "Stop" }[m], "", []) }
        p.__now = () => p.__x.pos + (p.isPlaying ? (Date.now() - p.__x.at) / 1000 * p.__x.rate : 0)
        p.__jump = v => { p.__x.pos = v; p.__x.at = Date.now(); call(S, name, PATH, PI, "SetPosition", "ox", [p.__x.track || "/", Math.round(v * 1e6)]) }
        p.__mode = (k, v) => call(S, name, PATH, PROPS, "Set", "ssv", [PI, k, v])
        p.__loud = v => call(S, name, PATH, PROPS, "Set", "ssv", [PI, "Volume", ["d", v]])
        all(S, name, PATH, "org.mpris.MediaPlayer2", r => { if (r) set(p, { identity: r.Identity || "", desktopEntry: r.DesktopEntry || "", canRaise: r.CanRaise === true }) })
        all(S, name, PATH, PI, r => { if (!r || known[name] !== p) return; take(p, r); if (!p.__x.here) { p.__x.here = true; box.values = box.values.concat([p]) } })
    }
    function where(p) { call(S, p.dbusName, PATH, PROPS, "Get", "ss", [PI, "Position"], a => { if (a) at(p, a[0]) }) }
    function at(p, us) { p.__x.pos = Number(us) / 1e6; p.__x.at = Date.now(); p.__srv = p.__x.pos; p.position = p.__x.pos }
    function take(p, r) {
        const x = p.__x
        if (r.Metadata) {
            const m = r.Metadata, title = String(m["xesam:title"] || ""), url = String(m["xesam:url"] || ""), id = String(m["mpris:trackid"] || ""), art = m["xesam:artist"], len = m["mpris:length"], by = m["xesam:albumArtist"]
            const other = id !== x.track || url !== x.url || title !== p.trackTitle
            x.track = id; x.url = url
            set(p, { trackTitle: title, trackArtist: Array.isArray(art) ? art.join(", ") : String(art || ""), trackAlbum: String(m["xesam:album"] || ""), trackAlbumArtist: Array.isArray(by) ? by.join(", ") : String(by || ""), trackArtUrl: String(m["mpris:artUrl"] || ""), length: len !== undefined ? Number(len) / 1e6 : -1, lengthSupported: len !== undefined, metadata: m })
            p.trackArtists = p.trackArtist
            if (other) { p.uniqueId = p.uniqueId + 1; if (x.here) where(p) }
        }
        if (r.Rate !== undefined) x.rate = Number(r.Rate) || 1
        if (r.Position !== undefined) at(p, r.Position)
        if (r.PlaybackStatus !== undefined) { const was = p.isPlaying, on = r.PlaybackStatus === "Playing"; if (was && !on) { x.pos = p.__now() } x.at = Date.now(); set(p, { playbackState: states[r.PlaybackStatus] || 0, isPlaying: on }); if (x.here) where(p) }
        if (r.Volume !== undefined) { p.__vol = Number(r.Volume); p.volume = p.__vol; p.volumeSupported = true }
        for (const k of ["CanPlay", "CanPause", "CanGoNext", "CanGoPrevious", "CanSeek", "CanControl"]) if (r[k] !== undefined) x.can[k] = r[k]
        const c = k => x.can.CanControl !== false && x.can[k] === true
        set(p, { canPlay: c("CanPlay"), canPause: c("CanPause"), canGoNext: c("CanGoNext"), canGoPrevious: c("CanGoPrevious"), canSeek: c("CanSeek"), canControl: x.can.CanControl !== false, positionSupported: true }); p.canTogglePlaying = p.isPlaying ? p.canPause : p.canPlay
        if (r.Shuffle !== undefined) set(p, { shuffle: r.Shuffle === true, shuffleSupported: true }); if (r.LoopStatus !== undefined) set(p, { loopState: { None: 0, Track: 1, Playlist: 2 }[r.LoopStatus] || 0, loopSupported: true }); p.__loop = p.loopState; p.__shuf = p.shuffle
    }
    function leave(name) { const p = known[name]; if (!p) return; delete known[name]; box.values = box.values.filter(x => x !== p); soon(1000, () => __qt.drop(p)) }
    const of = m => { for (const n in known) if (known[n].__x.owner === m.from) return known[n]; return null }
    bus.on(S, "interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',path='" + PATH + "'", m => { const p = of(m); if (!p || m.args[0] !== PI) return; take(p, m.args[1]); if ((m.args[2] || []).length) all(S, p.dbusName, PATH, PI, r => { if (r) take(p, r) }) })
    bus.on(S, "interface='" + PI + "',member='Seeked'", m => { const p = of(m); if (p) at(p, m.args[0]) })
    watch(S, (n, old, now) => { if (n.indexOf(P) !== 0) return; if (old !== "" || now === "") leave(n); if (now !== "") join(n, now) })
    call(S, DBUS, "/org/freedesktop/DBus", DBUS, "ListNames", "", [], a => { for (const n of a ? a[0].filter(x => x.indexOf(P) === 0).sort() : []) call(S, DBUS, "/org/freedesktop/DBus", DBUS, "GetNameOwner", "s", [n], o => { if (o) join(n, o[0]) }) })
    return { players: box }
})

// ---------- the battery ----------
start("UPower", () => {
    const U = "org.freedesktop.UPower", dev = thing({ ready: false }, "Battery"), up = thing({ onBattery: false, displayDevice: dev, devices: list([dev]) }), DD = "/org/freedesktop/UPower/devices/DisplayDevice"
    const num = { Percentage: ["percentage", 0.01], State: ["state", 1], TimeToEmpty: ["timeToEmpty", 1], TimeToFull: ["timeToFull", 1], EnergyRate: ["changeRate", 1], Energy: ["energy", 1], EnergyFull: ["energyCapacity", 1], Type: ["type", 1], Capacity: ["healthPercentage", 1] }
    let kind = { Type: 0, PowerSupply: false }
    function take(r) { for (const k in num) if (r[k] !== undefined) dev[num[k][0]] = Number(r[k]) * num[k][1]; if (r.IsPresent !== undefined) dev.isPresent = r.IsPresent; if (r.Model !== undefined) dev.model = r.Model; if (r.IconName !== undefined) dev.iconName = r.IconName; if (r.NativePath !== undefined) dev.nativePath = r.NativePath
        for (const k in kind) if (r[k] !== undefined) kind[k] = r[k]; dev.powerSupply = kind.PowerSupply; dev.isLaptopBattery = kind.Type === 2 && kind.PowerSupply === true; dev.healthSupported = dev.healthPercentage !== 0 }
    function ask() { all(SYS, U, "/org/freedesktop/UPower", U, r => { if (r) up.onBattery = r.OnBattery === true }); all(SYS, U, DD, U + ".Device", r => { if (r) { take(r); dev.ready = true } }) }
    bus.on(SYS, "sender='" + U + "',interface='" + PROPS + "',member='PropertiesChanged'", m => { const r = m.args[1]; if (m.path === DD) take(r); else if (m.path === "/org/freedesktop/UPower" && r.OnBattery !== undefined) up.onBattery = r.OnBattery })
    watch(SYS, (n, old, now) => { if (n === U) { if (now !== "") ask(); else dev.ready = false } }); ask(); return up
})
start("PowerProfiles", () => {
    const name = ["power-saver", "balanced", "performance"], pp = thing({ profile: 1, hasPerformanceProfile: false, degradationReason: 0 }); let at = null
    function take(r) { if (r.ActiveProfile !== undefined) { const i = name.indexOf(r.ActiveProfile); if (i >= 0) pp.profile = i } if (Array.isArray(r.Profiles)) pp.hasPerformanceProfile = r.Profiles.some(p => p.Profile === "performance") }
    const ways = [["org.freedesktop.UPower.PowerProfiles", "/org/freedesktop/UPower/PowerProfiles"], ["net.hadess.PowerProfiles", "/net/hadess/PowerProfiles"]]
    function ask(i) { if (i >= ways.length) return; all(SYS, ways[i][0], ways[i][1], ways[i][0], r => { if (r) { at = ways[i]; take(r) } else ask(i + 1) }) }
    for (const w of ways) bus.on(SYS, "interface='" + PROPS + "',member='PropertiesChanged',path='" + w[1] + "'", m => take(m.args[1]))
    watch(SYS, (n, old, now) => { if (now !== "" && ways.some(w => w[0] === n)) ask(0) }); ask(0); pp.set = v => { if (at) call(SYS, at[0], at[1], PROPS, "Set", "ssv", [at[0], "ActiveProfile", ["s", name[v]]]) }; return pp
})

// ---------- the sound: pw-dump says what there is, wpctl turns it ----------
start("Pipewire", () => {
    const nodes = {}, devs = {}, meta = {}, box = list(), pw = thing({ nodes: box, defaultAudioSink: null, defaultAudioSource: null, links: list(), linkGroups: list(), ready: false })
    const what = { "Audio/Sink": [1, true, false], "Audio/Source": [2, false, false], "Audio/Duplex": [3, true, false], "Stream/Output/Audio": [5, true, true], "Stream/Input/Audio": [6, false, true] }, text = v => typeof v === "string" ? v : v === null || v === undefined ? "" : String(v)
    // the volume of a card's output is the one of its route, like in every mixer
    function loud(n) { const d = devs[n.x.dev]; if (d && n.x.route >= 0) { const r = d.find(r => r.device === n.x.route); if (r && r.props && r.props.channelVolumes) return r.props } return n.x.props }
    function level(n) {
        const a = n.it.audio, p = loud(n); if (!a || !p) return
        const wait = (n.x.hold || 0) - Date.now(); if (wait > 0) { if (!n.x.later) { n.x.later = true; soon(wait + 20, () => { n.x.later = false; if (nodes[n.x.id] === n) level(n) }) } return }
        const c = (p.channelVolumes || []).map(v => Math.cbrt(v)), v = c.length ? c.reduce((x, y) => x + y, 0) / c.length : 0
        a.__vol = v; a.__mut = p.mute === true; a.volume = v; a.muted = a.__mut; a.volumes = c
    }
    function seen(o) {
        if (!o.info) { const n = nodes[o.id]; delete devs[o.id]; if (meta[o.id]) delete meta[o.id]; if (n) { delete nodes[o.id]; box.values = box.values.filter(x => x !== n.it); soon(500, () => __qt.drop(n.it)) } return n ? 1 : 0 }
        const pr = o.info.props || {}, par = o.info.params || {}
        if (/Device$/.test(o.type)) { if (par.Route) { devs[o.id] = par.Route; for (const k in nodes) if (nodes[k].x.dev === o.id) level(nodes[k]) } return 0 }
        if (!/Node$/.test(o.type)) return 0
        let n = nodes[o.id]; const w = what[pr["media.class"]]
        if (!n) { n = nodes[o.id] = { x: { id: o.id }, it: thing({ id: o.id, name: "", description: "", nickname: "", isSink: false, isStream: false, type: 0, properties: {}, audio: null, ready: true }) }; if (w) { n.it.audio = thing({ volume: 0, muted: false, volumes: [], channels: [] }, "PwAudio"); n.it.audio.__node = n.x } box.values = box.values.concat([n.it]) }
        const str = {}; for (const k in pr) str[k] = text(pr[k])
        set(n.it, { name: text(pr["node.name"]), description: text(pr["node.description"]), nickname: text(pr["node.nick"]), isSink: !!w && w[1], isStream: !!w && w[2], type: w ? w[0] : 0 }); n.it.properties = str
        n.x.dev = pr["device.id"] !== undefined ? Number(pr["device.id"]) : -1; n.x.route = pr["card.profile.device"] !== undefined ? Number(pr["card.profile.device"]) : -1
        const p = (par.Props || []).find(x => x.channelVolumes) ; if (p) n.x.props = p; level(n); return 1
    }
    function first() { for (const k of ["sink", "source"]) { let name = ""; for (const m in meta) { const v = meta[m]["default.audio." + k]; if (v) name = v } const n = name !== "" ? Object.values(nodes).find(n => n.it.name === name && n.it.audio) : null, p = k === "sink" ? "defaultAudioSink" : "defaultAudioSource", it = n ? n.it : null; if (pw[p] !== it) pw[p] = it } }
    function said(t) { let l; try { l = JSON.parse(t) } catch (e) { return } for (const o of l) if (o && /Device$/.test(o.type || "")) seen(o); for (const o of l) { if (!o) continue; if (o.metadata || /Metadata$/.test(o.type || "")) { if (o.props && o.props["metadata.name"] === "default" || meta[o.id]) { const m = meta[o.id] = meta[o.id] || {}; for (const e of o.metadata || []) m[e.key] = e.value && typeof e.value === "object" ? e.value.name : e.value === null || e.value === undefined ? "" : String(e.value).replace(/^.*"name" *: *"([^"]*)".*$/, "$1") } } else if (!/Device$/.test(o.type || "")) seen(o) } first(); pw.ready = true }
    let fails = 0
    function run() { const t = Date.now(); __qt.dump(["pw-dump", "-m"], said, () => { for (const k in nodes) __qt.drop(nodes[k].it); for (const o of [nodes, devs, meta]) for (const k in o) delete o[k]; box.values = []; first(); fails = Date.now() - t > 20000 ? 0 : fails + 1; soon(Math.min(60000, 1500 * (fails + 1)), run) }) }
    run()
    // a slider says it many times a second: one program at a time, and the last word counts
    const jobs = {}
    function turn(x, k, v) { const j = jobs[x.id + k] || (jobs[x.id + k] = { on: false, v: null }); x.hold = Date.now() + 350; j.v = v; if (!j.on) next(x, k, j) }
    function next(x, k, j) { if (j.v === null) { j.on = false; return } const v = j.v; j.v = null; j.on = true; __qt.done(k === "v" ? ["wpctl", "set-volume", String(x.id), v.toFixed(4)] : ["wpctl", "set-mute", String(x.id), v ? "1" : "0"], () => next(x, k, j)) }
    hooks.PwAudio = (a, k) => { const x = a.__node; if (!x) return; if (k === "volume" && a.__vol !== undefined && Math.abs(a.volume - a.__vol) > 1e-6) { a.__vol = a.volume; turn(x, "v", Math.max(0, a.volume)) } else if (k === "muted" && a.__mut !== undefined && a.muted !== a.__mut) { a.__mut = a.muted; turn(x, "m", a.muted) } }
    return pw
})

// a player's place and its volume, when a slider writes them
hooks.MprisPlayer = (p, k) => { if (k === "position") { if (p.__jump && p.__srv !== undefined && Math.abs(p.position - p.__srv) > 1e-4) { p.__srv = p.position; p.__jump(p.position) } } else if (k === "volume" && p.__loud && p.__vol !== undefined && Math.abs(p.volume - p.__vol) > 1e-6) { p.__vol = p.volume; p.__loud(p.volume) }
    else if (k === "loopState" && p.__mode && p.__loop !== undefined && p.loopState !== p.__loop) { p.__loop = p.loopState; p.__mode("LoopStatus", ["s", ["None", "Track", "Playlist"][p.loopState] || "None"]) } else if (k === "shuffle" && p.__mode && p.__shuf !== undefined && p.shuffle !== p.__shuf) { p.__shuf = p.shuffle; p.__mode("Shuffle", ["b", p.shuffle]) } }

// ---------- the tray ----------
start("SystemTray", () => {
    const W = "org.kde.StatusNotifierWatcher", I = "org.kde.StatusNotifierItem", box = list(), items = {}; let own = false, count = 0
    const order = []
    function join(id) {
        if (items[id]) return; const i = id.indexOf("/"), to = i < 0 ? id : id.substring(0, i), path = i < 0 ? "/StatusNotifierItem" : id.substring(i); if (to === "") return
        const nth = count++; const t = items[id] = thing({ id: "", title: "", status: 1, category: 0, icon: "", tooltipTitle: "", tooltipDescription: "", hasMenu: false, onlyMenu: false, menu: null }); t.__x = { nth: nth, to: to, path: path, here: false, owner: to, pic: 0 }
        if (to[0] !== ":") call(S, DBUS, "/org/freedesktop/DBus", DBUS, "GetNameOwner", "s", [to], a => { if (a) t.__x.owner = a[0] })
        const go = (m, x, y) => call(S, to, path, I, m, "ii", [x || 0, y || 0])
        t.activate = () => go("Activate"); t.secondaryActivate = () => go("SecondaryActivate"); t.scroll = (d, h) => call(S, to, path, I, "Scroll", "is", [d, h ? "horizontal" : "vertical"]); t.display = () => { }
        ask(id, t)
    }
    function ask(id, t) { all(S, t.__x.to, t.__x.path, I, (r, e) => { if (items[id] !== t) return; if (!r) { if (!t.__x.here) leave(id); return } take(t, r); if (!t.__x.here) { t.__x.here = true; box.values = box.values.concat([t]).sort((a, b) => a.__x.nth - b.__x.nth) } }) }
    function best(l) { let b = null; for (const p of l || []) { if (!b) { b = p; continue } const ok = b[0] >= 48 && b[1] >= 48, ok2 = p[0] >= 48 && p[1] >= 48, less = p[0] < b[0] || p[1] < b[1]; if ((ok && ok2 && less) || (!ok && !less)) b = p } return b }
    function take(t, r) {
        const st = { Passive: 0, Active: 1, NeedsAttention: 2 }[r.Status], urgent = st === 2, x = t.__x
        const name = String((urgent ? r.AttentionIconName : r.IconName) || ""); let icon = ""
        if (name !== "" && (urgent || !r.OverlayIconName)) icon = "image://icon/" + name + (r.IconThemePath ? "?path=" + r.IconThemePath : "")
        else { const p = best(urgent ? r.AttentionIconPixmap : r.IconPixmap); const old = x.pic; if (p && p[2] && p[2].byteLength >= p[0] * p[1] * 4) { x.pic = __qt.pic(p[2], p[0], p[1], p[0] * 4, 0); icon = "image://rs/" + x.pic } else x.pic = 0; if (old) soon(3000, () => __qt.unpic(old)) }
        const tip = r.ToolTip || [], m = String(r.Menu || "")
        set(t, { id: String(r.Id || ""), title: String(r.Title || ""), status: st === undefined ? 1 : st, category: { ApplicationStatus: 0, Communications: 1, SystemServices: 2, Hardware: 3 }[r.Category] || 0, icon: icon, tooltipTitle: String(tip[2] || ""), tooltipDescription: String(tip[3] || ""), onlyMenu: r.ItemIsMenu === true, hasMenu: m !== "" && m !== "/NO_DBUSMENU" })
        if (t.hasMenu) { if (!t.menu || t.menu.__path !== m) t.menu = menu(x.to, m) } else if (t.menu) t.menu = null
    }
    function leave(id) { const t = items[id]; if (!t) return; delete items[id]; if (t.__x.here) box.values = box.values.filter(x => x !== t); soon(1000, () => { if (t.__x.pic) __qt.unpic(t.__x.pic); __qt.drop(t) }); const i = order.indexOf(id); if (i >= 0) { order.splice(i, 1); if (own) bus.emit(S, "/StatusNotifierWatcher", W, "StatusNotifierItemUnregistered", "s", [id]) } }
    for (const s of ["NewTitle", "NewIcon", "NewOverlayIcon", "NewAttentionIcon", "NewToolTip", "NewStatus", "NewMenu"]) bus.on(S, "interface='" + I + "',member='" + s + "'", m => { for (const id in items) { const t = items[id]; if ((t.__x.owner === m.from || t.__x.to === m.from) && t.__x.path === m.path && !t.__x.soon) { t.__x.soon = true; soon(15, () => { t.__x.soon = false; if (items[id] === t) ask(id, t) }) } } })
    // the one who keeps the list: this program when nobody else does
    about["/StatusNotifierWatcher"] = "<node><interface name='" + W + "'><method name='RegisterStatusNotifierItem'><arg type='s' direction='in'/></method><method name='RegisterStatusNotifierHost'><arg type='s' direction='in'/></method><property name='RegisteredStatusNotifierItems' type='as' access='read'/><property name='IsStatusNotifierHostRegistered' type='b' access='read'/><property name='ProtocolVersion' type='i' access='read'/><signal name='StatusNotifierItemRegistered'><arg type='s'/></signal><signal name='StatusNotifierItemUnregistered'><arg type='s'/></signal><signal name='StatusNotifierHostRegistered'/></interface></node>"
    bus.serve(S, W, m => {
        if (m.member === "RegisterStatusNotifierItem") { let s = String(m.args[0]); const id = s[0] === "/" ? m.from + s : s.indexOf("/") < 0 ? s + "/StatusNotifierItem" : s; if (order.indexOf(id) < 0) { order.push(id); bus.emit(S, "/StatusNotifierWatcher", W, "StatusNotifierItemRegistered", "s", [id]) } join(id); return ["", []] }
        if (m.member === "RegisterStatusNotifierHost") { bus.emit(S, "/StatusNotifierWatcher", W, "StatusNotifierHostRegistered", "", []); return ["", []] } return null
    })
    const has = { RegisteredStatusNotifierItems: () => ["as", order], IsStatusNotifierHostRegistered: () => ["b", true], ProtocolVersion: () => ["i", 0] }
    props[W] = has
    bus.on(S, "interface='" + W + "',member='StatusNotifierItemRegistered'", m => { if (!own) join(String(m.args[0])) }); bus.on(S, "interface='" + W + "',member='StatusNotifierItemUnregistered'", m => { if (!own) leave(String(m.args[0])) })
    watch(S, (n, old, now) => { if (now === "") { for (const id in items) { const t = items[id]; if (t.__x.to === n || t.__x.owner === n) leave(id) } if (n === W && !own) take_() } })
    function look() { call(S, W, "/StatusNotifierWatcher", W, "RegisterStatusNotifierHost", "s", ["org.kde.StatusNotifierHost-" + Quickshell.processId]); call(S, W, "/StatusNotifierWatcher", PROPS, "Get", "ss", [W, "RegisteredStatusNotifierItems"], a => { for (const i of a ? a[0] : []) join(String(i)) }) }
    function take_() { call(S, DBUS, "/org/freedesktop/DBus", DBUS, "RequestName", "su", [W, 4], a => { own = !!a && (a[0] === 1 || a[0] === 4); if (own) bus.emit(S, "/StatusNotifierWatcher", W, "StatusNotifierHostRegistered", "", []); else look() }) }
    call(S, DBUS, "/org/freedesktop/DBus", DBUS, "RequestName", "su", ["org.kde.StatusNotifierHost-" + Quickshell.processId, 4]); take_(); return { items: box }
})
// a menu another program says over D-Bus
const MENU = "com.canonical.dbusmenu", menus = []
function menu(to, path) {
    const root = thing({ values: [], __path: path }); const m = { to: to, path: path, root: root, by: {}, open: 0, asked: false }; root.__menu = m; root.__id = 0; menus.push(m); return root
}
function entry(m, id, p) {
    const e = m.by[id] || (m.by[id] = thing({ text: "", enabled: true, icon: "", isSeparator: false, buttonType: 0, checkState: 0, hasChildren: false, values: [] })); e.__menu = m; e.__id = id
    e.triggered = () => call(S, m.to, m.path, MENU, "Event", "isvu", [id, "clicked", ["s", ""], 0])
    const tt = p["toggle-type"] || "", ts = p["toggle-state"]; let icon = p["icon-name"] ? "image://icon/" + p["icon-name"] : ""
    if (icon === "" && p["icon-data"] && p["icon-data"].byteLength > 8) { if (e.__len !== p["icon-data"].byteLength) { if (e.__pic) __qt.unpic(e.__pic); e.__len = p["icon-data"].byteLength; e.__pic = __qt.pic(p["icon-data"], 0, 0, 0, 9) } icon = "image://rs/" + e.__pic }
    const raw = String(p.label || ""); let t = ""; for (let i = 0; i < raw.length; i++) { if (raw[i] === "_" && i < raw.length - 1) { t += raw[++i]; continue } t += raw[i] }
    set(e, { text: t, enabled: p.enabled !== false, icon: icon, isSeparator: p.type === "separator", buttonType: tt === "checkmark" ? 1 : tt === "radio" ? 2 : 0, checkState: ts === 1 ? 2 : ts === 0 || ts === undefined ? 0 : 1, hasChildren: p["children-display"] === "submenu" }); return e
}
function fill(m, node, into) { const l = []; for (const c of node[2] || []) { const e = entry(m, c[0], c[1]); fill(m, c, e); if (c[1].visible !== false) l.push(e) } into.values = l }
function ask(m, id) { call(S, m.to, m.path, MENU, "GetLayout", "iias", [0, -1, []], a => { if (a && m.open > 0) fill(m, a[1], m.root) }) }
bus.serve(S, "org.freedesktop.DBus.Introspectable", m => ["s", [about[m.path] || "<node/>"]])
bus.serve(S, PROPS, m => { const p = props[m.args[0]]; if (!p) return null; if (m.member === "Get" && p[m.args[1]]) return ["v", [p[m.args[1]]()]]; if (m.member === "GetAll") { const o = {}; for (const k in p) o[k] = p[k](); return ["a{sv}", [o]] } return null })
hooks.QsMenuOpener = (o, k) => {
    const was = o.__now, now = k === "gone" ? null : o.menu; if (was === now) return
    if (was && was.__menu) { const m = was.__menu; m.open--; call(S, m.to, m.path, MENU, "Event", "isvu", [was.__id, "closed", ["s", ""], 0]) } if (k === "gone") return
    o.__now = now; if (now && now.__menu) { const m = now.__menu; m.open++; if (!m.asked) { m.asked = true; bus.on(S, "interface='" + MENU + "',member='LayoutUpdated'", x => { if (x.path === m.path && m.open > 0) ask(m, 0) }); bus.on(S, "interface='" + MENU + "',member='ItemsPropertiesUpdated'", x => { if (x.path === m.path && m.open > 0) ask(m, 0) }) }
        call(S, m.to, m.path, MENU, "AboutToShow", "i", [now.__id], () => ask(m, 0)); call(S, m.to, m.path, MENU, "Event", "isvu", [now.__id, "opened", ["s", ""], 0]) } o.children = now || null
}

// ---------- notifications ----------
hooks.NotificationServer = (srv, k) => {
    const N = "org.freedesktop.Notifications"; if (k === "gone") { bus.serve(S, N, null); call(S, DBUS, "/org/freedesktop/DBus", DBUS, "ReleaseName", "s", [N]); return } if (srv.__on) return; srv.__on = true
    const by = {}, box = list(); let last = 0; srv.trackedNotifications = box
    function signal() { const l = []; return { connect(f) { l.push(f) }, disconnect(f) { const i = l.indexOf(f); if (i >= 0) l.splice(i, 1) }, __say(a) { for (const f of l.slice()) f(a) } } }
    function close(n, why) { const id = n.id; if (by[id] !== n) return; delete by[id]; n.tracked = false; n.__gone = true; n.closed.__say(why); box.values = box.values.filter(x => x !== n); bus.emit(S, "/org/freedesktop/Notifications", N, "NotificationClosed", "uu", [id, why]); const p = n.__pic; soon(3000, () => { if (p) __qt.unpic(p); __qt.drop(n) }) }
    function say(a) {
        const [app, rep, icon, sum, body, acts, hints, life] = a, old = rep && by[rep], id = old ? rep : ++last, n = old || thing({ id: id, tracked: false, lastGeneration: false })
        if (!old) { n.closed = signal(); n.dismiss = () => close(n, 2); n.expire = () => close(n, 1) }
        const data = hints["image-data"] || hints.image_data || hints.icon_data; let pic = ""; const was = n.__pic || 0; n.__pic = 0
        if (data && data[6]) { const q = __qt.pic(data[6], data[0], data[1], data[2], data[3] ? 4 : 3); n.__pic = q; pic = q ? "image://rs/" + q : "" } if (was) soon(1000, () => __qt.unpic(was)); delete hints["image-data"]; delete hints.image_data; delete hints.icon_data
        if (pic === "") { const p = hints["image-path"] || hints.image_path; if (p) pic = String(p).indexOf("file:") === 0 ? String(p) : "image://icon/" + p }
        const l = []; for (let i = 0; i + 1 < acts.length; i += 2) { const k = acts[i]; l.push({ identifier: k, text: acts[i + 1], invoke() { if (by[id] !== n) return; bus.emit(S, "/org/freedesktop/Notifications", N, "ActionInvoked", "us", [id, k]); if (!n.resident) close(n, 2) } }) }
        let ic = String(icon || ""); const de = String(hints["desktop-entry"] || ""); if (ic === "" && de !== "") { const e = DesktopEntries.byId(de); if (e) ic = e.icon }
        set(n, { appName: app, appIcon: ic, summary: sum, body: body, desktopEntry: de, image: pic, urgency: hints.urgency !== undefined ? Number(hints.urgency) : 1, expireTimeout: life, resident: hints.resident === true, transient: hints.transient === true, hasActionIcons: hints["action-icons"] === true }); n.actions = l; n.hints = hints
        if (!old) { by[id] = n; box.values = box.values.concat([n]); soon(0, () => { srv.notification(n); if (!n.tracked && !n.__gone) close(n, 1) }) } return id
    }
    about["/org/freedesktop/Notifications"] = "<node><interface name='" + N + "'><method name='Notify'><arg type='s' direction='in'/><arg type='u' direction='in'/><arg type='s' direction='in'/><arg type='s' direction='in'/><arg type='s' direction='in'/><arg type='as' direction='in'/><arg type='a{sv}' direction='in'/><arg type='i' direction='in'/><arg type='u' direction='out'/></method><method name='CloseNotification'><arg type='u' direction='in'/></method><method name='GetCapabilities'><arg type='as' direction='out'/></method><method name='GetServerInformation'><arg type='s' direction='out'/><arg type='s' direction='out'/><arg type='s' direction='out'/><arg type='s' direction='out'/></method><signal name='NotificationClosed'><arg type='u'/><arg type='u'/></signal><signal name='ActionInvoked'><arg type='u'/><arg type='s'/></signal></interface></node>"
    bus.serve(S, N, m => {
        if (m.member === "Notify") return ["u", [say(m.args)]]
        if (m.member === "CloseNotification") { const n = by[m.args[0]]; if (n) close(n, 3); return ["", []] }
        if (m.member === "GetCapabilities") return ["as", [["body", "body-markup", "body-hyperlinks", "icon-static", "actions", "persistence"].filter(x => x !== "persistence" || srv.persistenceSupported)]]
        if (m.member === "GetServerInformation") return ["ssss", ["quickshell", "quickshell", "", "1.2"]]; return null
    })
    call(S, DBUS, "/org/freedesktop/DBus", DBUS, "RequestName", "su", [N, 2])
}

// ---------- the password window (polkit): what wants it comes over the bus, the password goes to polkit's own helper ----------
hooks.PolkitAgent = (ag, k) => {
    const A = "org.freedesktop.PolicyKit1.AuthenticationAgent", P = "org.freedesktop.PolicyKit1", AU = "/org/freedesktop/PolicyKit1/Authority", PA = P + ".Authority"; let st = ag.__st
    if (k === "gone") { if (st && st.on) call(SYS, P, AU, PA, "UnregisterAuthenticationAgent", "(sa{sv})s", [st.who, st.path]); bus.serve(SYS, A, null); return } if (st) return; st = ag.__st = { on: false, all: [] }
    st.path = ag.path || "/org/quickshell/PolkitAgent"
    function join(id) { if (!id) return; st.who = ["unix-session", { "session-id": ["s", id] }]; call(SYS, P, AU, PA, "RegisterAuthenticationAgent", "(sa{sv})ss", [st.who, Quickshell.env("LANG") || "C", st.path], (a, e) => { st.on = !!a; ag.isRegistered = !!a; if (e) console.warn("polkit: " + e) }) }
    const L = "org.freedesktop.login1", own = Quickshell.env("XDG_SESSION_ID")
    if (own) join(own); else call(SYS, L, "/org/freedesktop/login1", L + ".Manager", "GetSessionByPID", "u", [0], a => { if (a) call(SYS, L, a[0], PROPS, "Get", "ss", [L + ".Session", "Id"], b => join(b ? b[0] : "")); else call(SYS, L, "/org/freedesktop/login1/user/self", PROPS, "Get", "ss", [L + ".User", "Display"], b => join(b && b[0] ? b[0][0] : "")) })
    function next() {
        const q = st.all[0]; if (!q) { ag.isActive = false; ag.flow = null; return } const m = q.args, ids = []
        for (const i of m[5]) { if (i[0] === "unix-user") { const w = __qt.who(i[1].uid); ids.push({ id: i[1].uid, string: w[0], displayName: w[1] || w[0], isGroup: false }) } else if (i[0] === "unix-group") ids.push({ id: i[1].gid, string: String(i[1].gid), displayName: String(i[1].gid), isGroup: true }) }
        const f = thing({ message: m[1], iconName: m[2], actionId: m[0], cookie: m[4], identities: ids, isResponseRequired: false, inputPrompt: "", responseVisible: false, supplementaryMessage: "", supplementaryIsError: false, isCompleted: false, isSuccessful: false, isCancelled: false, failed: false }), good = []
        __qt.sigs(f, "authenticationFailed authenticationRequestCancelled"); f.authenticationSucceeded = { connect(g) { good.push(g) } }; q.flow = f; let run = 0, turn = 0
        function begin() {
            const me = ++turn, who = f.__who; if (run) __qt.authSay(run); f.isResponseRequired = false; if (!who) return; let ended = false
            run = __qt.auth(who.string, f.cookie, l => {
                if (me !== turn || f.isCompleted) return; if (l === null) { if (!ended) { ended = true; run = 0; bad() } return } const t = s => l.substring(s.length).replace(/\\n/g, "\n").replace(/\\(.)/g, "$1"), at = s => l.indexOf(s) === 0
                if (at("PAM_PROMPT_ECHO_OFF ") || at("PAM_PROMPT_ECHO_ON ")) { const on = at("PAM_PROMPT_ECHO_ON "); f.inputPrompt = t(on ? "PAM_PROMPT_ECHO_ON " : "PAM_PROMPT_ECHO_OFF "); f.responseVisible = on; f.isResponseRequired = true }
                else if (at("PAM_ERROR_MSG ")) { f.supplementaryIsError = true; f.supplementaryMessage = t("PAM_ERROR_MSG ") } else if (at("PAM_TEXT_INFO ")) { f.supplementaryIsError = false; f.supplementaryMessage = t("PAM_TEXT_INFO ") }
                else if (at("SUCCESS")) { ended = true; f.isSuccessful = true; for (const g of good) g(); over(null) } else if (at("FAILURE")) { ended = true; run = 0; bad() }
            })
        }
        // (a wrong password: the same question again)
        let quick = 0, last = 0
        function bad() { f.failed = true; f.isResponseRequired = false; f.authenticationFailed(); quick = Date.now() - last < 400 ? quick + 1 : 0; last = Date.now(); if (quick > 4) over("Failed"); else begin() }
        function over(err) { if (f.isCompleted) return; f.isCompleted = true; turn++; if (run && err) __qt.authSay(run); run = 0; if (err) bus.answer(SYS, q.from, q.serial, "s", [err], P + ".Error." + err); else bus.answer(SYS, q.from, q.serial, "", []); st.all = st.all.filter(x => x !== q); if (err === "Cancelled") { f.isCancelled = true; f.authenticationRequestCancelled() } next(); soon(4000, () => __qt.drop(f)) }
        q.stop = () => over("Cancelled"); f.submit = v => { if (!f.isResponseRequired) return; f.isResponseRequired = false; if (run) __qt.authSay(run, v) }; f.cancelAuthenticationRequest = () => over("Cancelled")
        f.__who = null; f.selectedIdentity = ids.find(i => !i.isGroup) || null
        f.__pick = () => { if (f.__who !== f.selectedIdentity) { f.__who = f.selectedIdentity; begin() } }; ag.flow = f; ag.isActive = true; ag.authenticationRequestStarted(); f.__pick()
    }
    bus.serve(SYS, A, m => {
        if (m.member === "BeginAuthentication") { st.all.push(m); if (st.all.length === 1) next(); return "later" }
        if (m.member === "CancelAuthentication") { const q = st.all.find(x => x.args[4] === m.args[0]); if (q) { if (q.stop) q.stop(); else { st.all = st.all.filter(x => x !== q); bus.answer(SYS, q.from, q.serial, "s", ["Cancelled"], P + ".Error.Cancelled") } } return ["", []] } return null
    })
}

// ---------- PAM (the lock screen) ----------
g.PamResult = { Success: 0, Failed: 1, Error: 2, MaxTries: 3, toString: r => ["Success", "Failed", "Error", "MaxTries"][r] }; g.PamError = { StartFailed: 1, TryAuthFailed: 2, InternalError: 3 }
hooks.PamContext = (p, k) => {
    if (k === "gone") { if (p.__do) p.__do("abort"); return } if (p.__do) return; let run = 0, turn = 0
    function over(r, err) { turn++; run = 0; p.responseRequired = false; p.active = false; if (err) p.error(err); p.completed(r) }
    p.__do = (m, v) => {
        if (m === "abort") { turn++; if (run) __qt.authSay(run); run = 0; p.responseRequired = false; p.active = false; return }
        if (m === "respond") { if (run && p.responseRequired) { p.responseRequired = false; __qt.authSay(run, String(v)) } return } if (m !== "start" || p.active) return false
        const me = ++turn; run = __qt.pam(p.config || "login", p.configDirectory || "/etc/pam.d", p.user || "", l => {
            if (me !== turn) return; if (l === null) { over(2, 3); return } const at = s => l.indexOf(s) === 0, t = s => l.substring(s.length).replace(/\\n/g, "\n").replace(/\\(.)/g, "$1")
            if (at("END ")) { const r = Number(l.substring(4)); over(r, r === 2 ? 2 : 0); return } const ask = at("PAM_PROMPT_ECHO_OFF ") || at("PAM_PROMPT_ECHO_ON "), bad = at("PAM_ERROR_MSG "); if (!ask && !bad && !at("PAM_TEXT_INFO ")) return
            p.message = t(l.split(" ", 1)[0] + " "); p.messageIsError = bad; p.responseVisible = at("PAM_PROMPT_ECHO_ON "); p.pamMessage(); if (ask && me === turn) p.responseRequired = true
        }); if (!run) return false; p.active = true; return true
    }
}

g.SystemClock = { Hours: 1, Minutes: 2, Seconds: 3 }
hooks.SystemClock = (c, k) => {
    if (k === "gone") { c.__n = -1; return } const me = c.__n = (c.__n || 0) + 1
    function tick() { if (c.__n !== me) return; const d = new Date(), p = c.precision; if (p < 3) d.setSeconds(0, 0); if (p < 2) d.setMinutes(0); c.date = d; c.hours = d.getHours(); c.minutes = d.getMinutes(); c.seconds = d.getSeconds(); if (c.enabled) { const n = Date.now(), e = p === 3 ? 1000 : p === 2 ? 60000 : 3600000; soon(e - n % e + 5, tick) } }
    tick()
}

// ---------- the windows ----------
start("ToplevelManager", () => {
    const tm = thing({ activeToplevel: null, toplevels: list() }), by = {}
    __qt.tops((id, title, app, st, on) => {
        let t = by[id]; if (title === null) { if (!t) return; delete by[id]; if (tm.activeToplevel === t) tm.activeToplevel = null; tm.toplevels.values = tm.toplevels.values.filter(x => x !== t); soon(1000, () => __qt.drop(t)); return }
        const v = { title: title, appId: app, maximized: (st & 1) !== 0, minimized: (st & 2) !== 0, activated: (st & 4) !== 0, fullscreen: (st & 8) !== 0, screens: on ? on.split("\n").map(n => ({ name: n })) : [] }
        if (!t) { t = by[id] = thing(v); t.__id = id; const go = w => () => __qt.top(id, w); t.activate = go("activate"); t.close = go("close"); t.setRectangle = () => { }; tm.toplevels.values = tm.toplevels.values.concat([t]) } else set(t, v)
        if (v.activated) { if (tm.activeToplevel !== t) tm.activeToplevel = t } else if (tm.activeToplevel === t) tm.activeToplevel = null
    }); return tm
})
hooks.IdleMonitor = (o, k) => { __qt.idle(o, k !== "gone" && o.enabled ? Math.max(1, Math.round(o.timeout * 1000)) : 0, o.respectInhibitors, v => { o.isIdle = v }) }

// ---------- Hyprland ----------
start("Hyprland", () => {
    const h = thing({ focusedMonitor: null, focusedWorkspace: null, activeToplevel: null, monitors: list(), workspaces: list(), toplevels: list(), usingLua: false }), mon = {}, ws = {}, win = {}; let busy = false, again = false, due = false
    function of(map, id, v) { let o = map[id]; if (!o) { o = map[id] = thing(v); o.__new = true } else set(o, v); return o }
    function values(box, l) { const a = box.values; if (a.length !== l.length || l.some((x, i) => x !== a[i])) box.values = l }
    function trim(map, ids) { for (const k in map) if (ids.indexOf(k) < 0) { const o = map[k]; delete map[k]; soon(500, () => __qt.drop(o)) } }
    function look() {
        if (busy) { again = true; return } busy = true
        __qt.hypr(["j/monitors", "j/workspaces", "j/clients", "j/activewindow"], r => {
            busy = false; if (r) try { take(r.map(t => JSON.parse(t))) } catch (e) { } if (again) { again = false; look() }
        })
    }
    function later(ms) { if (due) return; due = true; soon(ms, () => { due = false; look() }) }
    function take(r) {
        const [ms, wl, cl, act] = r
        for (const w of wl) { const o = of(ws, w.id, { id: w.id, name: w.name, active: false, focused: false, urgent: false }); if (!o.toplevels) o.toplevels = list() ; o.lastIpcObject = w }
        for (const m of ms) { const o = of(mon, m.name, { id: m.id, name: m.name, focused: m.focused, x: m.x, y: m.y, width: m.width, height: m.height, scale: m.scale }); let a = ws[m.activeWorkspace.id]; if (!a) { a = of(ws, m.activeWorkspace.id, { id: m.activeWorkspace.id, name: m.activeWorkspace.name, active: true, focused: false, urgent: false }); a.toplevels = list() } if (o.activeWorkspace !== a) o.activeWorkspace = a; o.lastIpcObject = m }
        for (const c of cl) { const o = of(win, c.address, { address: String(c.address).replace(/^0x/, ""), title: c.title }); if (o.workspace !== (ws[c.workspace.id] || null)) o.workspace = ws[c.workspace.id] || null; o.lastIpcObject = c }
        trim(win, cl.map(c => String(c.address))); trim(mon, ms.map(m => m.name)); const shown = ms.map(m => String(m.activeWorkspace.id)); trim(ws, wl.map(w => String(w.id)).concat(shown))
        const on = ms.find(m => m.focused)
        for (const k in ws) { const w = ws[k], of_ = wl.find(x => String(x.id) === k), mn = ms.find(m => String(m.activeWorkspace.id) === k) || (of_ ? ms.find(m => m.name === of_.monitor) : null); set(w, { active: shown.indexOf(k) >= 0, focused: !!on && String(on.activeWorkspace.id) === k, monitor: mn ? mon[mn.name] : null }); values(w.toplevels, cl.filter(c => String(c.workspace.id) === k).map(c => win[c.address])) }
        values(h.workspaces, Object.values(ws).sort((a, b) => a.id - b.id)); values(h.monitors, ms.map(m => mon[m.name])); values(h.toplevels, cl.map(c => win[c.address]))
        const f = on ? mon[on.name] : null, w = on ? ws[on.activeWorkspace.id] : null, a = act && act.address ? win[act.address] || null : null
        if (h.focusedMonitor !== f) h.focusedMonitor = f; if (h.focusedWorkspace !== w) h.focusedWorkspace = w; if (h.activeToplevel !== a) h.activeToplevel = a
    }
    // going to another workspace is seen at once; the whole picture follows a moment later
    function went(name, id) { const m = mon[name], w = ws[id]; if (m) { if (w && m.activeWorkspace !== w) { if (m.activeWorkspace) m.activeWorkspace.active = false; m.activeWorkspace = w; w.active = true } if (h.focusedMonitor !== m) { if (h.focusedMonitor) h.focusedMonitor.focused = false; m.focused = true; h.focusedMonitor = m } } if (w && h.focusedWorkspace !== w) { if (h.focusedWorkspace) h.focusedWorkspace.focused = false; w.focused = true; h.focusedWorkspace = w } }
    __qt.hyprEvents(l => {
        if (l === null) { look(); return } const i = l.indexOf(">>"), k = l.substring(0, i), d = l.substring(i + 2), p = d.split(",")
        switch (k) {
        case "workspacev2": went(h.focusedMonitor ? h.focusedMonitor.name : "", p[0]); later(12); break
        case "focusedmonv2": went(p[0], p[1]); later(12); break
        case "focusedmon": went(p[0], h.focusedMonitor && mon[p[0]] && mon[p[0]].activeWorkspace ? mon[p[0]].activeWorkspace.id : ""); later(12); break
        case "activewindowv2": { const w = win["0x" + d] || null; if (d === "" || d === "," || w) { if (h.activeToplevel !== w) h.activeToplevel = w } else later(8); break }
        case "windowtitlev2": { const w = win["0x" + p[0]]; if (w) w.title = d.substring(p[0].length + 1); break }
        case "workspace": case "activewindow": case "windowtitle": case "activelayout": case "openlayer": case "closelayer": case "submap": case "screencast": case "createworkspace": case "destroyworkspace": case "moveworkspace": case "movewindow": case "monitoradded": case "monitorremoved": break
        default: later(12)
        }
    }); return h
})
})(globalThis)
