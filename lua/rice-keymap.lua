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
    dashboard = { "SUPER + ALT + D",   exec(BIN .. "rice-dashboard open") },
    lock      = { "SUPER + L",         exec(BIN .. "rice-lock now") },
    close     = { "SUPER + Q",         function() return hl.dsp.window.close() end },
    float     = { "SUPER + SHIFT + V", function() return hl.dsp.window.float({ action = "toggle" }) end },
    -- V6.94: a game that shrinks itself and then refuses its own fullscreen can still be made fullscreen from here
    -- V6.96: the Lua call, not the old hyprctl dispatcher: a Lua-config Hyprland refuses the old names, and its
    -- mode 1 meant maximize (the window only filled its tile), not fullscreen
    -- V7.17: a game that runs its own fullscreen (CS2) is asked to leave it through fullscreen_state instead of
    -- having the compositor resize the surface under its running swapchain, which killed the game to a black screen.
    -- The check has to run on every press, so this action gives a callback rather than one dispatcher bound once.
    fullscreen= { "SUPER + SHIFT + F", function()
        return function()
            local w = hl.get_active_window()
            if w and (tonumber(w.fullscreen_client) or 0) ~= 0 then
                return hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = 0 }))
            end
            return hl.dispatch(hl.dsp.window.fullscreen())
        end
    end, true },
    clipboard = { "SUPER + V",         exec(BIN .. "rice-clip toggle") },
    -- V7.31: a stream (Vesktop/Discord) can keep the pointer captured after it ends; this gives it back
    pointerfree = { "SUPER + SHIFT + P", exec(BIN .. "rice-pointer-free") },
    shot      = { "Print",             exec(BIN .. "rice-hotcorner shot region") },
    shotfull  = { "SHIFT + Print",     exec(BIN .. "rice-hotcorner shot full") },
    record    = { "SUPER + SHIFT + R", exec(BIN .. "rice-hotcorner record region") },
    widgets   = { "SUPER + ALT + W",   exec(BIN .. "desktop-set edit toggle") },
    taskview  = { "SUPER + TAB",       exec(BIN .. "rice-taskview overview") },
    switcher  = { "ALT + TAB",         exec(BIN .. "rice-taskview switch") },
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
    infinite  = { "SUPER + F",         function() return function() if RiceInfinite then RiceInfinite.toggle() end end end },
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
