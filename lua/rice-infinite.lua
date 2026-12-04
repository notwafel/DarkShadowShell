-- Infinite Desktop is based on the idea of Sarods2D: https://github.com/sarodscommits/hyprland-infinitie-desktop-v2 (MIT)
-- DarkShadow's Shell: Infinite Desktop (Settings > Desktop > Infinite Desktop, or SUPER + F)
-- The windows of a workspace float on an endless canvas. While it is on:
--   CTRL + mouse wheel          zoom out / in around the pointer (the windows get smaller and come together)
--   SUPER + mouse wheel         move the canvas up / down      SUPER + SHIFT + wheel: left / right
--   SUPER + ALT + arrows        move the canvas
--   hold SUPER + ALT            move the mouse: the canvas moves with it, live (no input group: a timer follows the
--                               pointer; before Hyprland 0.56 rice-canvasd reads the mouse, which needs the group)
--   SUPER + drag a window       against the edge of the screen it pushes the others away (rice-canvasd reads the
--                               mouse directly for that, which needs the input group; the rest needs nothing)
--   (these two also work while it is off, on the floating windows of the workspace you are on)
--   SUPER + ALT + 0             back to 100 %
--   SUPER + CTRL + arrows       go to the next window that way: the canvas glides until it is in the middle
-- A new window does not land on top of the others: it gets its own place next to the one you were in, and the
-- canvas glides to it (the pointer follows), so there is always room.
-- Turning it off puts every window back where it was and tiles again the ones that were tiled.
-- Every screen is a part of the same canvas (Settings > Desktop > Infinite Desktop > Screens): the windows of every
-- screen float side by side as the screens are, and a new window gets its room on its own screen. "This workspace"
-- (screens = 1) keeps the canvas on the workspace you turned it on.
-- Everything is guarded: if something is missing in this Hyprland, the rest of the config still loads.

local RI = {}
RiceInfinite = RI

local HOME = os.getenv("HOME") or ""
local STATE = HOME .. "/.config/rice/infinite.state"
local CONF = HOME .. "/.config/rice/infinite.conf"
local LAYOUT = HOME .. "/.config/rice/infinite-layout"
local RUN = os.getenv("XDG_RUNTIME_DIR") or "/tmp"
local LIVE = RUN .. "/rice-infinite.live"      -- what moves while you hold the keys (Infinite.qml reads it)
local MARK = RUN .. "/rice-infinite.poll"      -- "this config follows the pointer itself": rice-infinite state
-- Hyprland 0.56 tells a config which keys are held (hl.is_key_down) and where the pointer is: then the mouse needs no
-- permission at all. Before it, rice-canvasd reads /dev/input, which needs the input group.
local CAN_POLL = type(hl.is_key_down) == "function" and type(hl.timer) == "function"
local CAN_WARP = CAN_POLL and type(hl.dsp) == "table" and type(hl.dsp.cursor) == "table" and type(hl.dsp.cursor.move) == "function"

RI.on = false
RI.ws = nil
RI.z, RI.ox, RI.oy = 1.0, 0, 0
RI.world = {}      -- address -> { x, y, w, h } on the canvas (screen = offset + canvas * zoom)
RI.tiled = {}      -- address -> true: it was tiled before, tile it again when turned off
RI.cfg = { step = 0.12, min = 0.2, max = 1.0, pan = 180, screens = 0, speed = 1.0, dir = 1, push = 1 }   -- V7.16: every screen by default

local function run(d)
    if d then pcall(hl.dispatch, d) end
end

-- every screen is one canvas (screens = 0, the default), or only the workspace it was turned on (screens = 1)
local function shared()
    return tonumber(RI.cfg.screens) ~= 1
end

local function sel(w)
    local a = tostring(w.address or "")
    if a:sub(1, 2) ~= "0x" then a = "0x" .. a end
    return "address:" .. a
end

local bind_keys, unbind_keys

-- your keys (Settings > Desktop > Infinite Desktop > Keys): on / off, the keys you hold (with the mouse or the
-- arrows), the ones for going to the next window, and the one for zooming with the wheel
RI.keys = { key_toggle = "SUPER + F", mod_hold = "SUPER + ALT", mod_go = "SUPER + CTRL", mod_zoom = "CTRL" }

function RI.load_cfg()
    local f = io.open(CONF, "r")
    if not f then return end
    for line in f:lines() do
        local k, v = line:match("^%s*(%w+)%s*=%s*([%d%.]+)%s*$")
        if k and RI.cfg[k] ~= nil and tonumber(v) then RI.cfg[k] = tonumber(v) end
        local kk, kv = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
        if kk and RI.keys[kk] ~= nil and kv ~= "" then RI.keys[kk] = kv end
    end
    f:close()
end

-- a kill or a full disk mid-write must not leave a truncated state file
local function write_atomic(path, text)
    local f = io.open(path .. ".tmp", "w")
    if not f then return end
    f:write(text)
    f:close()
    os.rename(path .. ".tmp", path)
end

local function save()
    local s = string.format("on=%d\nws=%s\nz=%.5f\nox=%.2f\noy=%.2f\nsig=%s\n", RI.on and 1 or 0, shared() and "all" or tostring(RI.ws or ""), RI.z, RI.ox, RI.oy,
        os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or "")
    for a in pairs(RI.tiled) do s = s .. "tiled=" .. a .. "\n" end
    write_atomic(STATE, s)
end

local function active_ws()
    local ws = hl.get_active_workspace()
    return ws and ws.id or nil
end

-- the windows of the canvas workspace that can be moved
-- pop-ups that belong to an app and are not windows of the canvas (Steam's notification toasts and the like): they
-- stay where the app put them, like a pinned window. Moving or focusing them moved the whole canvas instead.
local OVERLAY_TITLE = { "^notificationtoasts_" }
local function overlay(w)
    local t = tostring(w and w.title or "")
    for _, pat in ipairs(OVERLAY_TITLE) do
        if t:match(pat) then return true end
    end
    return false
end

local function each_window(fn)
    local ok, list = pcall(hl.get_windows)
    if ok and type(list) == "table" then for _, w in ipairs(list) do fn(w) end end
end

-- every screen: only the workspace each screen shows (V5.02: the windows of every other workspace were taken too).
-- Hyprland 0.56+ hands a monitor as an object (userdata), not a Lua table, so read it only through its fields: a
-- `type(m) == "table"` test is false for a real monitor and made this take every workspace (only the tests, whose
-- monitors are tables, saw it filter).
-- V7.29: a fullscreen window hides its monitor's real workspace from Hyprland (`active_workspace` reports the
-- fullscreen one), so every other window of that monitor was dropped from the canvas: turning Infinite Desktop on
-- with a stream fullscreen left that screen out. A fullscreen window's own workspace is the monitor's real
-- workspace, so it is used for that monitor.
local function fullscreen_ws()
    local out = {}
    local ok, list = pcall(hl.get_windows)
    if not ok or type(list) ~= "table" then return out end
    for _, w in pairs(list) do
        local m = w.monitor
        if m and m.name and w.workspace and (tonumber(w.fullscreen) or 0) ~= 0 then
            out[m.name] = w.workspace.id
        end
    end
    return out
end

local function shown(w, wsid, fs)
    local m = w.monitor
    if not m then return true end
    local f = fs and fs[m.name]
    if f ~= nil then return tonumber(f) == tonumber(wsid) end
    local aw = m.active_workspace or m.activeWorkspace
    if not aw then return true end
    local id = aw.id
    if id == nil then return true end
    return tonumber(id) == tonumber(wsid)
end

local function wins()
    local out = {}
    local ok, list = pcall(hl.get_windows)
    if not ok or type(list) ~= "table" then return out end
    local all = shared()
    local fs = all and fullscreen_ws() or nil
    for _, w in pairs(list) do
        local wsid = w.workspace and w.workspace.id
        if wsid ~= nil and ((all and shown(w, wsid, fs)) or wsid == RI.ws) and w.mapped ~= false and not w.hidden and (tonumber(w.fullscreen) or 0) == 0
            and not w.pinned and not overlay(w) and w.at and w.size then
            out[#out + 1] = w
        end
    end
    return out
end

-- where a window is on the canvas. Its place always comes from where it is on the screen now (Hyprland gives the
-- place a window is going to), so a window you moved yourself never jumps back; its size is kept
local function canvas(w)
    local s = RI.world[w.address]
    local x, y = (w.at.x - RI.ox) / RI.z, (w.at.y - RI.oy) / RI.z
    if not s then
        s = { x = x, y = y, w = w.size.x / RI.z, h = w.size.y / RI.z }
        RI.world[w.address] = s
    elseif not (s.tx and math.abs(w.at.x - s.tx) <= 2 and math.abs(w.at.y - s.ty) <= 2) then
        -- (where we put it ourselves: keep the exact value, no rounding creeping in)
        s.x, s.y = x, y
    end
    return s
end

local function place(w, s, resize)
    s.tx, s.ty = math.floor(RI.ox + s.x * RI.z + 0.5), math.floor(RI.oy + s.y * RI.z + 0.5)
    if resize then
        run(hl.dsp.window.resize({ x = math.max(60, math.floor(s.w * RI.z + 0.5)), y = math.max(40, math.floor(s.h * RI.z + 0.5)), window = sel(w) }))
    end
    run(hl.dsp.window.move({ x = math.floor(RI.ox + s.x * RI.z + 0.5), y = math.floor(RI.oy + s.y * RI.z + 0.5), window = sel(w) }))
end

-- the usable part of a monitor in screen pixels (logical, without the bar): a monitor is an object, not a table
-- (Hyprland 0.56+), so read it only through its fields
local function screen_box(m)
    if not (m and m.width) then return nil end
    local sc = tonumber(m.scale) or 1
    if sc <= 0 then sc = 1 end
    local W, H = (tonumber(m.width) or 1920) / sc, (tonumber(m.height) or 1080) / sc
    local r = m.reserved or {}
    local l = (tonumber(m.x) or 0) + (tonumber(r.left) or 0)
    local t = (tonumber(m.y) or 0) + (tonumber(r.top) or 0)
    local rr = (tonumber(m.x) or 0) + W - (tonumber(r.right) or 0)
    local bb = (tonumber(m.y) or 0) + H - (tonumber(r.bottom) or 0)
    return l, t, rr, bb
end

-- the usable area of every screen on the view now, as one box (screen pixels). A window that sticks past its own
-- screen is still in sight on the one beside it, so this -- not the window's own screen -- is what "in sight" means
-- (a window just past the left edge of the main monitor is visible on the monitor to its left). Hyprland 0.56+
-- lists the screens (hl.get_monitors); before that, the screens the canvas windows are on plus the active one.
local function desk_box()
    local l, t, rr, bb
    local function add(m)
        local ml, mt, mrr, mbb = screen_box(m)
        if not ml then return end
        if not l or ml < l then l = ml end
        if not t or mt < t then t = mt end
        if not rr or mrr > rr then rr = mrr end
        if not bb or mbb > bb then bb = mbb end
    end
    if type(hl.get_monitors) == "function" then
        local ok, list = pcall(hl.get_monitors)
        if ok and type(list) == "table" and #list > 0 then
            for _, m in ipairs(list) do add(m) end
            return l, t, rr, bb
        end
    end
    local seen = {}
    for _, w in ipairs(wins()) do
        local m = w.monitor
        if m and m.width then
            local k = tostring(m.name or "") .. "@" .. tostring(m.x) .. "," .. tostring(m.y)
            if not seen[k] then seen[k] = true; add(m) end
        end
    end
    add(hl.get_active_monitor())
    return l, t, rr, bb
end

-- a place that would land outside its screen is brought back on it. A window given its place while the canvas was
-- panned has canvas numbers that mean nothing once the view is back at 100 %; without this it was put outside the
-- screen and looked gone after turning Infinite Desktop off. V7.16: a place that only stuck out a little (the usual
-- case for a floating window such as Settings) was left half off the screen and looked gone too, so the whole
-- rectangle is kept inside the monitor now, not just its top-left corner.
-- `used` (turning off): when several windows were left off the screen they all clamped to the same corner and piled
-- up on each other, covering a floating app like Mullvad. With `used` each one takes the next free spot to the left
-- (then a row down), so they come back side by side, right to left, and none hides another.
local function visible_place(w, s, used)
    local m = w.monitor
    if not (m and m.width) then m = hl.get_active_monitor() end
    local l, t, rr, bb = screen_box(m)
    if not l then return s end
    local sw, sh = (tonumber(s.w) or 400) * RI.z, (tonumber(s.h) or 300) * RI.z
    local x, y = RI.ox + s.x * RI.z, RI.oy + s.y * RI.z
    local pad = 24
    local nx, ny = x, y
    if sw > rr - l - 2 * pad then nx = l + (rr - l - sw) / 2
    else nx = math.max(l + pad, math.min(rr - pad - sw, x)) end
    if sh > bb - t - 2 * pad then ny = t + (bb - t - sh) / 2
    else ny = math.max(t + pad, math.min(bb - pad - sh, y)) end
    if used then
        local key = string.format("%d,%d", tonumber(m.x) or 0, tonumber(m.y) or 0)
        local arr = used[key]
        if not arr then arr = {}; used[key] = arr end
        local gap = 8
        local function hits(ax, ay)
            for _, r in ipairs(arr) do
                if ax < r[1] + r[3] + gap and r[1] < ax + sw + gap and ay < r[2] + r[4] + gap and r[2] < ay + sh + gap then return true end
            end
            return false
        end
        local tries = 0
        while hits(nx, ny) and tries < 400 do
            tries = tries + 1
            nx = nx - (sw + gap)
            if nx < l + pad then
                nx = rr - pad - sw
                ny = ny + (sh + gap)
                if ny > bb - pad - sh then ny = t + pad end
            end
        end
        arr[#arr + 1] = { nx, ny, sw, sh }
    end
    if math.abs(nx - x) > 0.5 or math.abs(ny - y) > 0.5 then
        s.x, s.y = (nx - RI.ox) / RI.z, (ny - RI.oy) / RI.z
        s.tx, s.ty = nil, nil
    end
    return s
end

local function here()
    return RI.on and (shared() or active_ws() == RI.ws)
end

function RI.zoom_to(nz, cx, cy)
    if not here() then return end
    local list = wins()
    for _, w in ipairs(list) do canvas(w) end
    nz = math.max(RI.cfg.min, math.min(RI.cfg.max, nz))
    if math.abs(nz - RI.z) < 0.0005 then return end
    if not cx then
        local c = hl.get_cursor_pos()
        cx, cy = c.x, c.y
    end
    -- the point under the pointer stays under the pointer
    local wx, wy = (cx - RI.ox) / RI.z, (cy - RI.oy) / RI.z
    RI.z = nz
    RI.ox, RI.oy = cx - wx * nz, cy - wy * nz
    for _, w in ipairs(list) do place(w, RI.world[w.address], true) end
    save()
end

-- dir > 0: closer (bigger), dir < 0: farther away (smaller)
function RI.zoom(dir)
    local f = 1 + RI.cfg.step
    RI.zoom_to(dir > 0 and RI.z * f or RI.z / f)
end

-- V7.44: the drag keeps Hyprland's windowMove animation on, only very short: each 4 ms target is interpolated over
-- 10 ms, so the windows glide instead of stepping from whole pixel to whole pixel. It is put back when the drag ends.
local liveMove = false
local function live_anim(on)
    pcall(hl.animation, { leaf = "windowsMove", enabled = true, speed = on and 1 or 3, bezier = "quick" })
end

-- live: many small moves in a row (SUPER + ALT + mouse); the place is written down once at the end (RI.save)
function RI.pan(dx, dy, live)
    if not here() then return end
    local list = wins()
    for _, w in ipairs(list) do canvas(w) end
    RI.ox, RI.oy = RI.ox + dx, RI.oy + dy
    for _, w in ipairs(list) do place(w, RI.world[w.address], false) end
    if not live then save() end
end

function RI.save()
    if liveMove then liveMove = false; live_anim(false) end
    save()
end

-- the floating windows of the workspace you are on (for SUPER + ALT while Infinite Desktop is off)
local function floats_here()
    local out, ws = {}, active_ws()
    local ok, list = pcall(hl.get_windows)
    if not ok or type(list) ~= "table" or ws == nil then return out end
    for _, w in pairs(list) do
        if w.floating and w.workspace and w.workspace.id == ws and w.mapped ~= false and not w.hidden
            and (tonumber(w.fullscreen) or 0) == 0 and not w.pinned and not overlay(w) and w.at then
            out[#out + 1] = w
        end
    end
    return out
end

local function nudge(list, dx, dy, skip)
    for _, w in ipairs(list) do
        if w.address ~= skip then
            run(hl.dsp.window.move({ x = math.floor(w.at.x + dx), y = math.floor(w.at.y + dy), window = sel(w) }))
        end
    end
end

-- SUPER + ALT + mouse (the timer below, or rice-canvasd before 0.56): the canvas, or with Infinite Desktop off the
-- floating windows here
function RI.slide(dx, dy)
    if here() then
        if not liveMove then liveMove = true; live_anim(true) end
        RI.pan(dx, dy, true)
    else
        nudge(floats_here(), dx, dy)
    end
end

-- ---------- the mouse without the input group (Hyprland 0.56+) ----------
-- Hyprland cannot hand a config the mouse movement, but it can tell it which keys are held and where the pointer is.
-- A timer reads both: the canvas moves by how far the pointer went, and the wallpaper and the bar follow through
-- a small file in the runtime folder (Infinite.qml reads it; the same state rice-canvasd sends over its socket).
local MODS = {
    SUPER = "SUPER", WIN = "SUPER", LOGO = "SUPER", META = "SUPER", MOD4 = "SUPER",
    ALT = "ALT", MOD1 = "ALT", CTRL = "CTRL", CONTROL = "CTRL", SHIFT = "SHIFT",
}
local SYMS = {
    SUPER = { "Super_L", "Super_R" }, ALT = { "Alt_L", "Alt_R" },
    CTRL = { "Control_L", "Control_R" }, SHIFT = { "Shift_L", "Shift_R" },
}
local HOLD, HOLD_SET = nil, {}   -- the keysyms to check, and the modifiers they are (SHIFT may always come along)

-- "SUPER + ALT" -> { { "Super_L", "Super_R" }, { "Alt_L", "Alt_R" } }; a key this does not know: no pointer
local function hold_parse()
    HOLD, HOLD_SET = nil, {}
    if not CAN_POLL then return end
    local out, seen = {}, {}
    for part in (RI.keys.mod_hold or ""):gmatch("[^+]+") do
        local name = MODS[part:gsub("%s", ""):upper()]
        if not name then return end
        HOLD_SET[name] = true
        if not seen[name] then seen[name] = true; out[#out + 1] = SYMS[name] end
    end
    if #out > 0 then HOLD = out end
end

local function key_down(name)
    for _, s in ipairs(SYMS[name]) do
        local ok, down = pcall(hl.is_key_down, s)
        if ok and down then return true end
    end
    return false
end

-- exactly the hold keys (SHIFT may come along, like rice-canvasd): SUPER, ALT or CTRL stop it when not asked for
local function hold_down()
    if not HOLD then return false end
    for _, list in ipairs(HOLD) do
        local any = false
        for _, s in ipairs(list) do
            local ok, down = pcall(hl.is_key_down, s)
            if ok and down then any = true; break end
        end
        if not any then return false end
    end
    for _, name in ipairs({ "SUPER", "ALT", "CTRL" }) do
        if not HOLD_SET[name] and key_down(name) then return false end
    end
    return true
end

-- the pointer stops at the edge of the screen. 24 px inside it is put back, so the canvas goes on: you keep pushing,
-- the pointer stays near the edge (the movement past the edge is lost, nothing else)
local BAND = 24
local function warp_target(p, dx, dy)
    if not CAN_WARP then return nil end
    local ok, m = pcall(hl.get_monitor_at, p.x, p.y)
    if not ok or not (m and m.width) then return nil end
    local sc = tonumber(m.scale) or 1
    if sc <= 0 then sc = 1 end
    local l, t = tonumber(m.x) or 0, tonumber(m.y) or 0
    local w, h = tonumber(m.width) or 1920, tonumber(m.height) or 1080
    if (tonumber(m.transform) or 0) % 2 == 1 then w, h = h, w end     -- turned by 90°: the sides swap
    local r, b = l + w / sc, t + h / sc
    local x, y = p.x, p.y
    if dx > 0 and x > r - BAND and r - BAND > l then x = r - BAND
    elseif dx < 0 and x < l + BAND and l + BAND < r then x = l + BAND end
    if dy > 0 and y > b - BAND and b - BAND > t then y = b - BAND
    elseif dy < 0 and y < t + BAND and t + BAND < b then y = t + BAND end
    if x ~= p.x or y ~= p.y then return x, y end
    return nil
end

-- hold 1 + where the canvas is (absolute: a write the shell misses loses nothing), or hold 0
local function live_write(held)
    if held and not RI.on then return end
    local f = io.open(LIVE, "w")
    if not f then return end
    if held then
        f:write(string.format("hold 1\nox=%.2f\noy=%.2f\n", RI.ox, RI.oy))
    else
        f:write("hold 0\n")
    end
    f:close()
end

local function live_off()
    live_write(false)
end

local poll = { last = nil, held = false, ax = 0, ay = 0 }

-- The canvas moves on every tick while SUPER + ALT are held, so the windows sit wherever the pointer is at the
-- monitor's own refresh: no step every 16 ms (which read as a stutter on a fast screen), and no counting of ticks
-- that drift when the compositor coalesces the timer. The idle tick only watches the keys. TICK_FAST is 4 ms so even
-- a 165 or 240 Hz screen gets a fresh move on every frame (a still pointer costs nothing: a zero move is not sent).
local TICK_IDLE, TICK_FAST = 16, 4
local TIMER = nil

local function tick_rate(ms)
    if TIMER then pcall(TIMER.set_timeout, TIMER, ms) end
end

local function cursor_pos()
    local ok, p = pcall(hl.get_cursor_pos)
    if ok and type(p) == "table" and p.x and p.y then return { x = p.x, y = p.y } end
    return nil
end

local function tick()
    local down = hold_down()
    if down ~= poll.held then
        poll.held = down
        poll.last, poll.ax, poll.ay = nil, 0, 0
        if down then poll.last = cursor_pos() end
        tick_rate(down and TICK_FAST or TICK_IDLE)
        live_write(down)
        if not down then pcall(RI.save) end     -- the place is written down once, at the end
        return
    end
    if not poll.held then return end

    local p = cursor_pos()
    if not p then return end
    if not poll.last then poll.last = p; return end
    local dx, dy = p.x - poll.last.x, p.y - poll.last.y
    poll.last = p
    local sp = math.max(0.1, math.min(5.0, tonumber(RI.cfg.speed) or 1.0))
    poll.ax, poll.ay = poll.ax + dx * sp, poll.ay + dy * sp
    local wx, wy = warp_target(p, dx, dy)
    if wx then
        run(hl.dsp.cursor.move({ x = wx, y = wy }))
        -- the pointer is there now: the jump itself is not movement (else the canvas would jump back by it)
        poll.last = { x = wx, y = wy }
    end

    local sign = tonumber(RI.cfg.dir) == 2 and -1 or 1
    -- whole pixels now, the rest kept: a slow move is not lost (the same as rice-canvasd)
    local ix = poll.ax >= 0 and math.floor(poll.ax) or math.ceil(poll.ax)
    local iy = poll.ay >= 0 and math.floor(poll.ay) or math.ceil(poll.ay)
    poll.ax, poll.ay = poll.ax - ix, poll.ay - iy
    -- never more than a big step at once: a hiccup is caught up smoothly, not in one jump
    local cx = math.max(-160, math.min(160, ix))
    local cy = math.max(-160, math.min(160, iy))
    poll.ax, poll.ay = poll.ax + (ix - cx), poll.ay + (iy - cy)
    if cx ~= 0 or cy ~= 0 then
        RI.slide(cx * sign, cy * sign)
        pcall(live_write, true)
    end
end

-- the middle of the usable part of the screen (logical pixels, without the bar)
local function middle()
    -- the screen the pointer is on (a window opens where the mouse is), or else the one you are working on
    local c = hl.get_cursor_pos()
    local m = c and hl.get_monitor_at(c.x, c.y) or hl.get_active_monitor()
    if not m then return 960, 540, 1920, 1080 end
    local sc = (tonumber(m.scale) or 1)
    if sc <= 0 then sc = 1 end
    local W, H = (m.width or 1920) / sc, (m.height or 1080) / sc
    local r = m.reserved or {}
    local l, t, rr, b = tonumber(r.left) or 0, tonumber(r.top) or 0, tonumber(r.right) or 0, tonumber(r.bottom) or 0
    return (m.x or 0) + l + (W - l - rr) / 2, (m.y or 0) + t + (H - t - b) / 2, W - l - rr, H - t - b
end

local function focus(w)
    run(hl.dsp.focus({ window = sel(w) }))
end

-- V7.29: a window that is only a bubble of its app (a tooltip, a hover card, Steam's library preview) is not a
-- window you work in: it keeps the place its app gave it and the canvas does not move for it. Before, opening one
-- gave it its own room and revealed it, so the whole app (Steam) slid sideways.
local function popup(w)
    if w.transient_for ~= nil and w.transient_for ~= "" then return true end
    local s, c = w.size, tostring(w.class or "")
    if c ~= "steam" then return false end
    -- V7.31: Steam's Library hover card and the small windows it opens on hover are wider than 600 px. Ones over
    -- that were given a new place in the middle and focused, so Library "expanded" and Home / Collections moved
    -- under the pointer. The main Steam window is bigger than both, so it still gets a place like any other window.
    return not (s and s.x and s.y) or s.x < 1100 or s.y < 700
end

-- SUPER + CTRL + arrows: the nearest window that way, brought to the middle
function RI.go(dir)
    if not here() then return end
    local list = wins()
    local a = hl.get_active_window()
    local cx, cy
    if a and a.at and a.size and a.workspace and (shared() or a.workspace.id == RI.ws) then
        cx, cy = a.at.x + a.size.x / 2, a.at.y + a.size.y / 2
    else
        cx, cy = middle()
    end
    local best, bestd
    for _, w in ipairs(list) do
        if not (a and w.address == a.address) then
            local dx, dy = w.at.x + w.size.x / 2 - cx, w.at.y + w.size.y / 2 - cy
            local along, across
            if dir == "right" then along, across = dx, dy
            elseif dir == "left" then along, across = -dx, dy
            elseif dir == "down" then along, across = dy, dx
            else along, across = -dy, dx end
            if along > 1 then
                local d = along + 2 * math.abs(across)
                if not bestd or d < bestd then best, bestd = w, d end
            end
        end
    end
    if not best then return end
    -- the middle of that window goes to the middle of the screen: the whole canvas glides by that much
    local mx, my = middle()
    RI.pan(math.floor(mx - (best.at.x + best.size.x / 2) + 0.5), math.floor(my - (best.at.y + best.size.y / 2) + 0.5))
    focus(best)
end

-- ALT + TAB / the Task view picked a window that the canvas left out of sight: glide the canvas so it comes in,
-- like SUPER + CTRL + arrows. The whole row of screens is the view (desk_box): a window that only sits past its own
-- screen is still visible on the one beside it and is left where it is -- a window on the main monitor whose left
-- edge is past that monitor's left edge but still on the monitor to the left does not jump. Only the axis that is
-- really out of sight moves, so a window off to the left at the same height comes in sideways without dragging the
-- whole canvas up or down (a floating app such as Mullvad keeps its height). It stops at the edge it was hiding
-- behind (left edge on the leftmost screen's left edge, and the reverse); a window wider than the view is centred,
-- and a window outside the canvas (another workspace in single-screen mode) is left alone.
function RI.reveal(address)
    if not (RI.on and here()) then return end
    local want = tostring(address or "")
    for _, w in ipairs(wins()) do
        if w.address == want then
            local l, t, rr, bb = desk_box()
            if not l then return end
            local s = canvas(w)
            local x, y = RI.ox + s.x * RI.z, RI.oy + s.y * RI.z
            local sw, sh = s.w * RI.z, s.h * RI.z
            local seen_x = x >= l and x + sw <= rr
            -- the canvas is a row of windows: a window merely a little above or below the view (below the bar, taller
            -- than it, one zoomed window) still only needs a sideways glide. Vertical movement is kept for a window
            -- entirely out of sight that way, or it would never come in at all.
            local out_y = y + sh < t or y > bb
            if seen_x and not out_y then return end
            local dx, dy = 0, 0
            if not seen_x then
                if sw > rr - l then
                    dx = l + (rr - l - sw) / 2 - x
                elseif x < l then
                    dx = l - x
                else
                    dx = rr - (x + sw)
                end
            end
            if out_y then dy = (t + bb) / 2 - (y + sh / 2) end
            RI.pan(math.floor(dx + 0.5), math.floor(dy + 0.5))
            return
        end
    end
end

-- a window that opened on the canvas: float it, give it its own room next to the last one, glide there
function RI.opened(w)
    if not RI.on then return end
    if not (w and w.workspace and (shared() or w.workspace.id == RI.ws)) then return end
    if overlay(w) then return end
    if not w.floating then
        -- it would have been tiled: it tiles again when Infinite Desktop is turned off
        RI.tiled[w.address] = true
        run(hl.dsp.window.float({ action = "set", window = sel(w) }))
    end
    -- a bubble of its app keeps its own place and does not drag the canvas along
    if w.at and w.size and popup(w) then
        RI.world[w.address] = { x = (w.at.x - RI.ox) / RI.z, y = (w.at.y - RI.oy) / RI.z,
                                w = w.size.x / RI.z, h = w.size.y / RI.z }
        -- V7.31: a hover card keeps its place *and* does not take the focus: focusing it made Library's flyout
        -- flicker and stole the click from the main window
        save()
        return
    end
    -- V7.29: a new window opens in the middle of the screen you are on. It used to be given a place next to the last
    -- one on the canvas and the whole canvas glided there to show it, so an app opening a window (Steam and its
    -- library) slid every window sideways. The view does not move now: only the window goes to the middle.
    for _, o in ipairs(wins()) do
        if o.address ~= w.address then canvas(o) end
    end
    local mx, my, W, H = middle()
    local nw, nh = (W * 0.6) / RI.z, (H * 0.7) / RI.z
    local x, y = (mx - RI.ox) / RI.z - nw / 2, (my - RI.oy) / RI.z - nh / 2
    RI.world[w.address] = { x = x, y = y, w = nw, h = nh }
    place(w, RI.world[w.address], true)
    focus(w)
    if RI.last ~= w.address then RI.prev = RI.last end
    RI.last = w.address
    save()
end

-- rice-canvasd: the push at the edge while SUPER + drag (and, before 0.56, SUPER + ALT + mouse): it reads the mouse,
-- Hyprland cannot tell a config how far the pointer went past the edge of the screen
--
-- V7.24: nothing reads /dev/input any more (that needed the input group, which reads every key: a keylogger waiting to
-- happen). The push runs here: a timer notices SUPER + the left button being held while the pointer is on the edge, and
-- moves the other windows away by steps. rice-canvasd still runs for the canvas on an old Hyprland (no is_key_down).
function RI.edge_push(dx, dy)
    local a = hl.get_active_window()
    if not (a and a.at and a.floating) then return end
    -- only when the pointer is at the edge of the screen and the mouse goes on that way: the window you hold
    -- cannot go further, so the others come towards it
    local m = hl.get_active_monitor()
    local c = hl.get_cursor_pos()
    if not (m and c) then return end
    local sc = tonumber(m.scale) or 1
    if sc <= 0 then sc = 1 end
    local l, t = m.x or 0, m.y or 0
    local r, b = l + (m.width or 1920) / sc, t + (m.height or 1080) / sc
    local px, py = 0, 0
    if (dx < 0 and c.x <= l + 2) or (dx > 0 and c.x >= r - 3) then px = -dx end
    if (dy < 0 and c.y <= t + 2) or (dy > 0 and c.y >= b - 3) then py = -dy end
    if px == 0 and py == 0 then return end
    if not here() then
        nudge(floats_here(), px, py, a.address)
        return
    end
    local list = wins()
    for _, w in ipairs(list) do canvas(w) end
    RI.ox, RI.oy = RI.ox + px, RI.oy + py
    for _, w in ipairs(list) do
        if w.address ~= a.address then place(w, RI.world[w.address], false) end
    end
    -- the window you hold stays under the pointer: its place on the canvas moved
    local s = RI.world[a.address]
    if s then s.x, s.y = (a.at.x - RI.ox) / RI.z, (a.at.y - RI.oy) / RI.z; s.tx = nil end
end

-- SUPER + the left button held with the pointer on the edge of the screen: the same push, a step at a time
local BTN_LEFT = 0x110
local PUSH_STEP, PUSH_EVERY = 6, 40
local WAIT = type(hl.timer) == "function" and type(hl.is_key_down) == "function"
local wait_timer, last_push = nil, 0

local function stop_wait()
    if wait_timer then pcall(function() wait_timer:stop() end); wait_timer = nil end
end

local function on_top()
    local m, c = hl.get_active_monitor(), hl.get_cursor_pos()
    if not (m and c) then return false end
    local sc = tonumber(m.scale) or 1
    if sc <= 0 then sc = 1 end
    local l, t = m.x or 0, m.y or 0
    local r, b = l + (m.width or 1920) / sc, t + (m.height or 1080) / sc
    return c.x <= l + 2 or c.x >= r - 3 or c.y <= t + 2 or c.y >= b - 3
end

local function wait_push()
    last_push = os.time() * 1000
    local ok = pcall(function()
        wait_timer = hl.timer(function()
            local held, top = pcall(function() return hl.is_key_down("SUPER_L") or hl.is_key_down("SUPER_R") end)
            if not (held and top) then stop_wait(); return end
            local on = pcall(function() return on_top() end)
            if not on then stop_wait(); return end
            local now = os.time() * 1000
            if now - last_push < PUSH_EVERY then return end
            last_push = now
            local m, c = hl.get_active_monitor(), hl.get_cursor_pos()
            if not (m and c) then return end
            local sc = tonumber(m.scale) or 1
            if sc <= 0 then sc = 1 end
            local l, t = m.x or 0, m.y or 0
            local r, b = l + (m.width or 1920) / sc, t + (m.height or 1080) / sc
            local dx = (c.x <= l + 2 and -PUSH_STEP) or (c.x >= r - 3 and PUSH_STEP) or 0
            local dy = (c.y <= t + 2 and -PUSH_STEP) or (c.y >= b - 3 and PUSH_STEP) or 0
            if dx ~= 0 or dy ~= 0 then pcall(RI.edge_push, dx, dy) end
        end, { timeout = 16, type = "repeat" })
    end)
    if not ok then wait_timer = nil end
end

local function mouse_down()
    if not WAIT or tonumber(RI.cfg.push) ~= 1 then return end
    pcall(function()
        if not hl.is_key_down("SUPER_L") and not hl.is_key_down("SUPER_R") then return end
        if on_top() then wait_push() end
    end)
end

local function daemon()
    run(hl.dsp.exec_cmd(HOME .. "/.local/bin/rice-infinite daemon" .. (CAN_POLL and " push" or "")))
end

-- the island in the bar shows it as a short message from Infinite Desktop (a line DynIsland.qml watches); only if
-- that file cannot be written fall back to a system notification, so turning it on is never silent
local MSG = HOME .. "/.cache/rice/island-msg"
local function notify(text)
    local f = io.open(MSG, "w")
    if f then
        f:write(string.format("%d %s\n", os.time(), text))
        f:close()
        return
    end
    run(hl.dsp.exec_cmd("command -v notify-send >/dev/null && notify-send -t 1600 -a 'Infinite Desktop' 'Infinite Desktop' '" .. text .. "'"))
end

-- keys that only exist while it is on (CTRL + wheel goes back to your apps when it is off). Made from your keys
local KEYS = {}
local function k(mod, key) return mod .. " + " .. key end

bind_keys = function()
    local p = function() return RI.cfg.pan end
    local K = RI.keys
    local hold, go, zoom = K.mod_hold, K.mod_go, K.mod_zoom
    KEYS = { k(zoom, "mouse_down"), k(zoom, "mouse_up"), "SUPER + SHIFT + mouse_down", "SUPER + SHIFT + mouse_up",
        k(hold, "left"), k(hold, "right"), k(hold, "up"), k(hold, "down"), k(hold, "0"),
        k(go, "left"), k(go, "right"), k(go, "up"), k(go, "down") }
    pcall(hl.unbind, "SUPER + mouse_down")
    pcall(hl.unbind, "SUPER + mouse_up")
    pcall(hl.bind, k(zoom, "mouse_down"), function() RI.zoom(-1) end)
    pcall(hl.bind, k(zoom, "mouse_up"), function() RI.zoom(1) end)
    -- V7.24: SUPER + the left button on the edge of the screen is the push (mouse_down); the steps are the arrows
    pcall(hl.bind, "SUPER + mouse_down", function() mouse_down() end)
    pcall(hl.bind, "SUPER + mouse_up", function() stop_wait() end)
    pcall(hl.bind, "SUPER + SHIFT + mouse_down", function() RI.pan(-p(), 0) end)
    pcall(hl.bind, "SUPER + SHIFT + mouse_up", function() RI.pan(p(), 0) end)
    pcall(hl.bind, k(hold, "left"), function() RI.pan(p(), 0) end, { repeating = true })
    pcall(hl.bind, k(hold, "right"), function() RI.pan(-p(), 0) end, { repeating = true })
    pcall(hl.bind, k(hold, "up"), function() RI.pan(0, p()) end, { repeating = true })
    pcall(hl.bind, k(hold, "down"), function() RI.pan(0, -p()) end, { repeating = true })
    pcall(hl.bind, k(hold, "0"), function() RI.zoom_to(1.0) end)
    pcall(hl.bind, k(go, "left"), function() RI.go("left") end)
    pcall(hl.bind, k(go, "right"), function() RI.go("right") end)
    pcall(hl.bind, k(go, "up"), function() RI.go("up") end)
    pcall(hl.bind, k(go, "down"), function() RI.go("down") end)
end

unbind_keys = function()
    if stop_wait then stop_wait() end
    for _, key in ipairs(KEYS) do pcall(hl.unbind, key) end
    pcall(hl.unbind, "SUPER + mouse_down")
    pcall(hl.unbind, "SUPER + mouse_up")
    -- the normal SUPER + wheel: next / previous workspace
    pcall(hl.bind, "SUPER + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
    pcall(hl.bind, "SUPER + mouse_up", hl.dsp.focus({ workspace = "e-1" }))
end

-- the on / off key (yours, SUPER + F by default)
local toggle_key = nil
local function bind_toggle()
    if toggle_key then pcall(hl.unbind, toggle_key) end
    toggle_key = RI.keys.key_toggle
    pcall(hl.bind, toggle_key, function() RI.toggle() end)
end

-- after Settings changed something
function RI.reload()
    if liveMove then liveMove = false; live_anim(false) end
    if RI.on then for _, key in ipairs(KEYS) do pcall(hl.unbind, key) end end
    local was = shared()
    pcall(RI.load_cfg)
    pcall(hold_parse)
    -- the keys may be other ones now: a hold from before is not one
    poll.last, poll.ax, poll.ay, poll.held, poll.wait = nil, 0, 0, false, 0
    tick_rate(TICK_IDLE)
    pcall(bind_toggle)
    if RI.on then bind_keys() end
    -- every screen <-> this workspace: the windows of a screen that joins float too (the ones that leave are still
    -- tiled again when it is turned off)
    if RI.on and shared() ~= was and RI.ws ~= nil then
        for _, w in ipairs(wins()) do
            canvas(w)
            if not w.floating then
                RI.tiled[w.address] = true
                run(hl.dsp.window.float({ action = "set", window = sel(w) }))
            end
        end
        save()
    end
end

-- ---------- the canvas of each workspace is remembered (turn it off and on: everything is where you left it) ----------
RI.layouts = {}     -- workspace id -> { z, ox, oy, wins = { { a = address, c = class, x, y, w, h }, ... } }

local function clean(t)
    return (tostring(t or ""):gsub("[|\n]", " "))
end

local function write_layouts()
    local out = {}
    for ws, l in pairs(RI.layouts) do
        out[#out + 1] = string.format("ws|%s|%.5f|%.2f|%.2f\n", tostring(ws), l.z, l.ox, l.oy)
        for _, e in ipairs(l.wins) do
            out[#out + 1] = string.format("win|%s|%s|%s|%.2f|%.2f|%.2f|%.2f\n", tostring(ws), clean(e.a), clean(e.c), e.x, e.y, e.w, e.h)
        end
    end
    write_atomic(LAYOUT, table.concat(out))
end

local function read_layouts()
    local f = io.open(LAYOUT, "r")
    if not f then return end
    for line in f:lines() do
        local p = {}
        for v in (line .. "|"):gmatch("([^|]*)|") do p[#p + 1] = v end
        if p[1] == "ws" and #p >= 5 then
            local ws = tonumber(p[2]) or p[2]
            RI.layouts[ws] = { z = tonumber(p[3]) or 1, ox = tonumber(p[4]) or 0, oy = tonumber(p[5]) or 0, wins = {} }
        elseif p[1] == "win" and #p >= 8 then
            local l = RI.layouts[tonumber(p[2]) or p[2]]
            if l then
                l.wins[#l.wins + 1] = { a = p[3], c = p[4], x = tonumber(p[5]) or 0, y = tonumber(p[6]) or 0,
                    w = tonumber(p[7]) or 400, h = tonumber(p[8]) or 300 }
            end
        end
    end
    f:close()
end

local function class_of(w)
    return clean(w.class or w.initialClass or w.initial_class or "")
end

-- before turning off: where every window of the canvas is on it
local function key()
    return shared() and "all" or RI.ws
end

local function remember()
    local k = key()
    if k == nil then return end
    local l = { z = RI.z, ox = RI.ox, oy = RI.oy, wins = {} }
    for _, w in ipairs(wins()) do
        local s = canvas(w)
        l.wins[#l.wins + 1] = { a = w.address, c = class_of(w), x = s.x, y = s.y, w = s.w, h = s.h }
    end
    RI.layouts[k] = l
    write_layouts()
end

-- after turning on: the windows go back to their places (the same window, or else one of the same app)
local function bring_back()
    local l = RI.layouts[key()]
    if not l then return false end
    RI.z, RI.ox, RI.oy = l.z, l.ox, l.oy
    local used = {}
    local function find(w)
        for i, e in ipairs(l.wins) do
            if not used[i] and e.a == w.address then used[i] = true; return e end
        end
        local c = class_of(w)
        if c == "" then return nil end
        for i, e in ipairs(l.wins) do
            if not used[i] and e.c == c then used[i] = true; return e end
        end
        return nil
    end
    local list = wins()
    local fresh = {}
    for _, w in ipairs(list) do
        local e = find(w)
        if e then
            RI.world[w.address] = { x = e.x, y = e.y, w = e.w, h = e.h }
        else
            fresh[#fresh + 1] = w
        end
    end
    -- a window that was not there before keeps its place on the screen
    for _, w in ipairs(fresh) do
        local o = RI.world[w.address]
        if o then RI.world[w.address] = { x = (o.x - RI.ox) / RI.z, y = (o.y - RI.oy) / RI.z, w = o.w / RI.z, h = o.h / RI.z } end
    end
    for _, w in ipairs(list) do
        local s = RI.world[w.address]
        -- the exact canvas place, even past the edge of the screen: those windows are the rest of the canvas, you
        -- pan to them. Clamping each to the nearest edge here piled them up on it (Settings over Mullvad) instead of
        -- putting them back where they were (turning off lays them out on the screen; turning on restores the canvas)
        if s then place(w, s, true) end
    end
    return true
end

pcall(read_layouts)

function RI.set(on)
    on = on and true or false
    if on == RI.on then return end
    if on then
        RI.ws = active_ws()
        if RI.ws == nil then return end
        RI.z, RI.ox, RI.oy, RI.world, RI.tiled = 1.0, 0, 0, {}, {}
        local list = wins()
        for _, w in ipairs(list) do
            RI.world[w.address] = { x = w.at.x, y = w.at.y, w = w.size.x, h = w.size.y }
            if not w.floating then
                RI.tiled[w.address] = true
                run(hl.dsp.window.float({ action = "set", window = sel(w) }))
            end
        end
        RI.on = true
        -- it had a canvas before (every screen, or this workspace): everything back where you left it
        if not bring_back() then
            -- floating gives a window another size: put each one back where it was
            for _, w in ipairs(wins()) do
                local s = RI.world[w.address]
                if s and RI.tiled[w.address] then place(w, s, true) end
            end
        end
        local a = hl.get_active_window()
        RI.last = a and a.address or nil
        bind_keys()
        daemon()
        notify("Infinite Desktop on")
        -- before 0.56 SUPER + ALT + mouse reads the mouse itself and cannot yet: say what the one step is
        if not CAN_POLL then run(hl.dsp.exec_cmd(HOME .. "/.local/bin/rice-canvasd --tell")) end
    else
        if liveMove then liveMove = false; live_anim(false) end
        if RI.ws ~= nil then
            pcall(remember)
            -- back to 100 % where everything started
            RI.z, RI.ox, RI.oy = 1.0, 0, 0
            -- gather the windows first: a window that is already on its screen keeps its spot, and the ones the
            -- canvas left outside it are packed around it (visible_place's `used`) instead of all landing on the
            -- same corner, where they piled up and covered a floating app like Mullvad
            local jobs = {}
            each_window(function(w)
                pcall(function()
                    if overlay(w) then return end
                    if not (w.at and w.size and w.at.x and w.at.y and w.size.x and w.size.y) then return end
                    local s = RI.world[w.address]
                    if s and (shared() or (w.workspace and w.workspace.id == RI.ws)) then
                        jobs[#jobs + 1] = { w = w, s = s }
                    else
                        -- a window Infinite never put on the canvas (a floating app that opened while it was on, or
                        -- on another screen or workspace): leave it where it is, but keep it on its screen
                        jobs[#jobs + 1] = { w = w, s = { x = w.at.x, y = w.at.y, w = w.size.x, h = w.size.y } }
                    end
                end)
            end)
            local function off_screen(j)
                local l, t, rr, bb = screen_box(j.w.monitor)
                if not l then return false end
                local sw, sh = (tonumber(j.s.w) or 400) * RI.z, (tonumber(j.s.h) or 300) * RI.z
                local x, y = RI.ox + j.s.x * RI.z, RI.oy + j.s.y * RI.z
                return x < l + 24 or y < t + 24 or x + sw > rr - 24 or y + sh > bb - 24
            end
            table.sort(jobs, function(a, b)
                local ao, bo = off_screen(a), off_screen(b)
                if ao ~= bo then return bo end     -- the ones already in place go first, so the others make room
                return false
            end)
            local used = {}
            for _, j in ipairs(jobs) do
                -- one odd window must not stop the rest from coming back
                pcall(function()
                    place(j.w, visible_place(j.w, j.s, used), true)
                    if RI.tiled[j.w.address] then run(hl.dsp.window.float({ action = "unset", window = sel(j.w) })) end
                end)
            end
        end
        RI.on = false
        unbind_keys()
        pcall(live_off)
        notify("Infinite Desktop off")
    end
    save()
end

function RI.toggle()
    RI.set(not RI.on)
end

-- after a config reload: carry on where it was
local function restore()
    local f = io.open(STATE, "r")
    if not f then return end
    local st = { tiled = {} }
    for line in f:lines() do
        local k, v = line:match("^(%w+)=(.*)$")
        if k == "tiled" then st.tiled[v] = true elseif k then st[k] = v end
    end
    f:close()
    -- only after a config reload of this same session, not on the next login
    local sig = os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or ""
    if st.on ~= "1" or sig == "" or st.sig ~= sig then
        if st.on == "1" then RI.on = false; save() end
        return
    end
    RI.on = true
    RI.ws = st.ws ~= "all" and (tonumber(st.ws) or st.ws) or active_ws()
    RI.z, RI.ox, RI.oy = tonumber(st.z) or 1.0, tonumber(st.ox) or 0, tonumber(st.oy) or 0
    RI.tiled = st.tiled
    RI.world = {}
    bind_keys()
    daemon()
end

pcall(RI.load_cfg)
pcall(hold_parse)
pcall(restore)

pcall(bind_toggle)

-- Settings reads this to know the mouse needs no input group here (the file names this Hyprland, so a leftover of
-- another session does not count)
pcall(function()
    if not CAN_POLL then os.remove(MARK); return end
    local f = io.open(MARK, "w")
    if f then f:write(os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or ""); f:close() end
end)
pcall(live_off)     -- a stale hold of a session that ended is not a hold now
-- the pointer itself (Hyprland 0.56+): a timer, not a process, and no permission
if CAN_POLL then
    local ok, t = pcall(hl.timer, function() pcall(tick) end, { timeout = TICK_IDLE, type = "repeat" })
    if ok then TIMER = t end
end

-- rice-canvasd runs with Hyprland (only one at a time; it stops when Hyprland stops); 0.56+ only for the push at the
-- edge, the mouse itself is the timer above
local CANVASD = HOME .. "/.local/bin/rice-infinite daemon" .. (CAN_POLL and " push" or "")
pcall(hl.on, "hyprland.start", function() pcall(hl.exec_cmd, CANVASD) end)
if (os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or "") ~= "" then pcall(hl.exec_cmd, CANVASD) end

-- a window that opens on the canvas floats too
pcall(hl.on, "window.open", function(w) pcall(RI.opened, w) end)
pcall(hl.on, "window.close", function(w)
    if w and (RI.world[w.address] or RI.tiled[w.address]) then
        RI.world[w.address] = nil
        RI.tiled[w.address] = nil
        save()
    end
end)
-- the window you are in: new windows get their place next to it
pcall(hl.on, "window.active", function(w)
    if RI.on and w and w.address and w.workspace and (shared() or w.workspace.id == RI.ws) and w.address ~= RI.last then
        RI.prev = RI.last
        RI.last = w.address
    end
end)

-- a workspace came into sight while it is on (every screen): the windows that were already there join the canvas
-- too, so the mouse moves them like the ones that were on screen when it was turned on. Without this they stayed
-- tiled on the workspace you switched to, and holding SUPER + ALT there did nothing (only the workspace where it
-- was turned on moved). The windows of a workspace you left stay put on it (wins() drops the ones no screen shows).
pcall(hl.on, "workspace.active", function()
    if not (RI.on and shared()) then return end
    local touched = false
    for _, w in ipairs(wins()) do
        if RI.world[w.address] == nil then
            canvas(w)
            if not w.floating then
                RI.tiled[w.address] = true
                run(hl.dsp.window.float({ action = "set", window = sel(w) }))
            end
            touched = true
        end
    end
    if touched then save() end
end)
