-- The frames of the windows in the colors of your wallpaper, from the moment the config is read. Until now every reload (an update
-- writes files, and Hyprland reads them again) went back to the colors in hyprland.lua, and a program had to put yours
-- back afterwards (border-sync): when it was not running, they stayed wrong.
local HOME = os.getenv("HOME") or ""

local function read(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

local function apply()
    if read(HOME .. "/.config/rice/border-custom") then return end        -- your own colors (rice-settings.lua)
    local s = read(HOME .. "/.config/hypr/border-colors.txt")
    if not s then return end
    local c = {}
    for line in s:gmatch("[^\r\n]+") do
        local hex = line:match("^%s*#?%s*(%x%x%x%x%x%x)%s*$")
        if not hex then return end
        c[#c + 1] = hex
        if #c == 2 then break end
    end
    if #c < 2 then return end
    local minimal = read(HOME .. "/.config/rice/minimal.json") or ""
    if minimal:find('"on": true', 1, true) then
        local a = minimal:find('"frame": "thin"', 1, true) and "b0" or "ff"
        hl.config({ general = { col = { active_border = "rgba(" .. c[1] .. a .. ")" } } })
    else
        hl.config({ general = { col = { active_border = { colors = { "rgba(" .. c[1] .. "ff)", "rgba(" .. c[2] .. "ff)" }, angle = 45 } } } })
    end
end

pcall(apply)
