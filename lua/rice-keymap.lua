-- DarkShadow's Shell: your own keys for the shell's actions (Settings > System > Keybinds, the pencil next to a key).
-- The keys you chose are in ~/.config/rice/keys.conf (id=KEYS); this file is loaded after the others, takes the
-- default key away from the action and gives it the one you chose. Missing pieces never stop the config.

local RK = {}
RiceKeys = RK

local HOME = os.getenv("HOME") or ""
local BIN = HOME .. "/.local/bin/"
local CONF = HOME .. "/.config/rice/keys.conf"

local function exec(cmd) return function() return hl.dsp.exec_cmd(cmd) end end

-- id -> default keys, what it does (a function that gives the dispatcher, so nothing is made before it is needed)
RK.actions = {
    terminal  = { "SUPER + Return",    exec(BIN .. "rice-term") },
    launcher  = { "SUPER + R",         exec(BIN .. "rice-launch") },
    launcher2 = { "ALT + Space",       exec(BIN .. "rice-launch") },
    settings  = { "SUPER + U",         exec(BIN .. "rice-settings") },
    wallpaper = { "SUPER + W",         exec(BIN .. "rice-dashboard wallpaper") },
    quick     = { "SUPER + A",         exec(BIN .. "rice-dashboard open control") },
    cc        = { "SUPER + N",         exec(BIN .. "rice-cc") },
    gamebar   = { "SUPER + G",         exec(BIN .. "rice-gamebar") },
    lens      = { "SUPER + SHIFT + T", exec(BIN .. "rice-lens"), true },
    hud       = { "SUPER + SHIFT + G", exec(BIN .. "rice-hud toggle"), true },
    emoji     = { "SUPER + period",    exec(BIN .. "rice-emoji"), true },
    dashboard = { "SUPER + ALT + D",   exec(BIN .. "rice-dashboard day") },
    lock      = { "SUPER + L",         exec(BIN .. "rice-lock now") },
    close     = { "SUPER + Q",         function() return hl.dsp.window.close() end },
    float     = { "SUPER + SHIFT + V", function() return hl.dsp.window.float({ action = "toggle" }) end },
    clipboard = { "SUPER + V",         exec(BIN .. "rice-clip toggle") },
    shot      = { "Print",             exec(BIN .. "rice-hotcorner shot region") },
    shotfull  = { "SHIFT + Print",     exec(BIN .. "rice-hotcorner shot full") },
    record    = { "SUPER + SHIFT + R", exec(BIN .. "rice-hotcorner record region") },
    replay    = { "SUPER + SHIFT + X", exec(BIN .. "rice-clips replay save"), true },
    widgets   = { "SUPER + ALT + W",   exec(BIN .. "desktop-set edit toggle") },
    taskview  = { "SUPER + TAB",       exec(BIN .. "rice-taskview overview") },
    switcher  = { "ALT + TAB",         exec(BIN .. "rice-taskview switch") },
    tools     = { "SUPER + SHIFT + A", exec(BIN .. "rice-tools open"), true },
    board     = { "SUPER + SHIFT + D", exec(BIN .. "rice-tools board"), true },
    clicker   = { "SUPER + SHIFT + K", exec(BIN .. "rice-clicker toggle"), true },
    osk       = { "SUPER + ALT + K",   exec(BIN .. "rice-ease keyboard"), true },
    zoom      = { "SUPER + SHIFT + Z", exec(BIN .. "rice-ease zoom toggle"), true },
    zoom_in   = { "SUPER + ALT + equal", exec(BIN .. "rice-ease zoom in"), true },
    zoom_out  = { "SUPER + ALT + minus", exec(BIN .. "rice-ease zoom out"), true },
    keys      = { "SUPER + slash",     exec(BIN .. "rice-keymap show") },
    -- minimizing and stacking windows (rice-win)
    minimize  = { "SUPER + H", exec(BIN .. "rice-win minimize"), true },
    restore   = { "SUPER + SHIFT + H", exec(BIN .. "rice-win restore"), true },
    stack     = { "SUPER + T", exec(BIN .. "rice-win stack"), true },
    stack_next= { "SUPER + CTRL + right", exec(BIN .. "rice-win stack-next"), true },
    stack_prev= { "SUPER + CTRL + left", exec(BIN .. "rice-win stack-prev"), true },
    join_left = { "SUPER + CTRL + SHIFT + left", exec(BIN .. "rice-win join left"), true },
    join_right= { "SUPER + CTRL + SHIFT + right", exec(BIN .. "rice-win join right"), true },
    fullscreen= { "SUPER + SHIFT + F", function() return hl.dsp.window.fullscreen({ mode = "fullscreen" }) end, true },
    maximize  = { "SUPER + CTRL + F",  function() return hl.dsp.window.fullscreen({ mode = "maximized" }) end, true },
    browser   = { "SUPER + B",         exec(BIN .. "rice-browser open"), true },
}

RK.cur = RK.cur or {}   -- id -> the keys it has now (when not the default)

local function read()
    local out = {}
    local f = io.open(CONF, "r")
    if not f then return out end
    for line in f:lines() do
        local id, keys = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
        if id and RK.actions[id] and keys ~= "" then out[id] = keys end
    end
    f:close()
    return out
end

-- give every action the key it should have now. Actions marked `true` have no key anywhere else: this file
-- gives them their default key itself (once)
RK.own = RK.own or {}
function RK.apply()
    local want = read()
    for id, a in pairs(RK.actions) do
        if a[3] and not RK.own[id] then
            RK.own[id] = true
            local ok, d = pcall(a[2])
            -- OFF (V7.0): another action took this key in Settings; this one has none
            if ok and d and want[id] ~= "OFF" then pcall(hl.bind, want[id] or a[1], d) end
            if want[id] and want[id] ~= a[1] then RK.cur[id] = want[id] end
        end
        local now = RK.cur[id] or a[1]
        local new = want[id] or a[1]
        if now ~= new then
            if now ~= "OFF" then pcall(hl.unbind, now) end
            local ok, d = pcall(a[2])
            if ok and d and new ~= "OFF" then pcall(hl.bind, new, d) end
            -- back to the default: the default key was taken away above when it was changed, give it back
            RK.cur[id] = (new ~= a[1]) and new or nil
        end
    end
end

pcall(RK.apply)

-- the side buttons of the mouse (Settings > System > Ease of use; ~/.config/rice/mouse.conf, "mouse:275=launcher")
RK.mice = RK.mice or {}
function RK.mouse()
    for b in pairs(RK.mice) do pcall(hl.unbind, b) end
    RK.mice = {}
    local f = io.open(HOME .. "/.config/rice/mouse.conf", "r")
    if not f then return end
    for line in f:lines() do
        local b, id = line:match("^(mouse:27[56])=([%w_]+)$")
        if b and RK.actions[id] then
            local ok, d = pcall(RK.actions[id][2])
            if ok and d and pcall(hl.bind, b, d) then RK.mice[b] = true end
        end
    end
    f:close()
end
pcall(RK.mouse)

-- Infinite Desktop uses its own bindings after the shell keymap.
pcall(require, "rice-infinite")

-- the frames of the windows in the colors of the wallpaper; Firefox Picture-in-Picture
pcall(require, "rice-borders")
pcall(require, "rice-pip")
