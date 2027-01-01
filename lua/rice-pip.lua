-- Firefox Picture-in-Picture (by @atcs183): floating, on every workspace, a quarter of the screen wide, in the top right corner.
-- Firefox sets the title after the window opens, so a window rule alone can miss it and the video gets tiled: the same thing is
-- done once more when the title comes. The title has to be exactly this: a page that only mentions the words is no such window.
local TITLE = "^Picture[- ]in[- ][Pp]icture$"

pcall(hl.window_rule, {
    name  = "rice-pip-float",
    match = { title = "^Picture(-| )in(-| )[Pp]icture$" },
    float = true,
    pin   = true,
})

local done = {}      -- once for each window: where you put it yourself it stays
local function place(w)
    if not w or not w.address or done[w.address] or not w.title or not string.find(w.title, TITLE) then return end
    done[w.address] = true
    pcall(function()
        if not w.floating then hl.dispatch(hl.dsp.window.float({ action = "on", window = w })) end
        if not w.pinned then hl.dispatch(hl.dsp.window.pin({ action = "on", window = w })) end
        local m = w.monitor or hl.get_active_monitor()
        if not (m and m.width and m.height) then return end
        local k = tonumber(m.scale) or 1
        if k <= 0 then k = 1 end
        local mw, mh = m.width / k, m.height / k
        if (tonumber(m.transform) or 0) % 2 == 1 then mw, mh = mh, mw end      -- a screen that stands on its side
        local width = math.floor(math.max(mw, mh) * 0.25)
        local height = math.floor(width * 9 / 16)
        local gap = math.floor(math.min(mw, mh) * 0.03)
        local top = m.reserved and tonumber(m.reserved.top) or 0
        hl.dispatch(hl.dsp.window.resize({ x = width, y = height, window = w }))
        hl.dispatch(hl.dsp.window.move({ x = math.floor(m.x + mw - width - gap), y = math.floor(m.y + top + gap), relative = false, window = w }))
        hl.dispatch(hl.dsp.window.set_prop({ prop = "keep_aspect_ratio", value = "true", window = w }))
    end)
end

pcall(hl.on, "window.open", place)
pcall(hl.on, "window.title", place)
pcall(hl.on, "window.close", function(w) if w and w.address then done[w.address] = nil end end)
