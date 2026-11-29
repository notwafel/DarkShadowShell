-- starts the desktop widgets, dock, hot corner and welcome screen (DarkShadow's Shell)
hl.on("hyprland.start", function()
    -- without systemd (Void): PipeWire and the password prompt agent are started here
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/rice-sys session")
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/rice-desktop start")
    -- your cursor from Settings > Cursors (Bibata Modern Ice by default)
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/rice-cursor restore")
end)

-- V7.31: Vesktop / Discord can keep the pointer captured after a screen share. When such a window closes, give the
-- focus to the previous window: that releases the constraint. (A stream that ends without closing a window still
-- needs SUPER + SHIFT + P: rice-pointer-free.)
pcall(hl.on, "window.close", function(w)
    local c = tostring(w and w.class or ""):lower()
    if c:find("vesktop") or c:find("discord") then
        pcall(hl.exec_cmd, (os.getenv("HOME") or "") .. "/.local/bin/rice-pointer-free --quiet")
    end
end)

-- blurred Files (see rice-look) and floating pop-up apps.
-- pcall: if your Hyprland does not know a key, it is skipped instead of breaking the config.
local function rule(r) pcall(hl.window_rule, r) end
-- Files is see-through through its own colors (rice-look: darkshadow.css), so its text stays sharp and the blur shows
rule({ name = "rice-calendar-float", match = { class = "org.gnome.Calendar" }, float = true, center = true, size = "900 650" })
-- V7.40: Hyprland only blurs a window that asks for it. Files is see-through, so without this the desktop and the
-- other apps behind its glass (and through the right-click menu's transparent card) stayed sharp. Now the backdrop
-- behind the Files window is blurred too.
rule({ name = "rice-files-glass-blur", match = { title = "^Files( — |$)" }, blur = true })

-- full-screen layers that animate themselves: no extra pop-in from Hyprland
pcall(hl.layer_rule, { name = "rice-welcome-noanim", match = { namespace = "rice-welcome" }, no_anim = true })
pcall(hl.layer_rule, { name = "rice-tour-dim-noanim", match = { namespace = "rice-tour-dim" }, no_anim = true })
-- Infinite Desktop's moving wallpaper starts exactly over the wallpaper and animates itself
pcall(hl.layer_rule, { name = "rice-wallcanvas-noanim", match = { namespace = "rice-wallcanvas" }, no_anim = true })

-- the bar and its island: blurred here too (rice-rofi.lua has the same rule, but it is only wired in once Settings >
-- Launcher was used: on a fresh install the bar had no blur at all)
pcall(hl.layer_rule, { name = "rice-bar-blur-desktop", match = { namespace = "rice-bar" }, blur = true, ignore_alpha = 0.25 })
-- V6.60: the frame round the screen (Settings > Bar styles > Frame) blurs like the bar
pcall(hl.layer_rule, { name = "rice-frame-blur", match = { namespace = "rice-frame" }, blur = true, ignore_alpha = 0.25 })
pcall(hl.layer_rule, { name = "rice-frame-noanim", match = { namespace = "rice-frame" }, no_anim = true })
-- the frame round the screen (Settings > Bar styles > Frame) blurs like the bar and does not slide in
pcall(hl.layer_rule, { name = "rice-frame-blur", match = { namespace = "rice-frame" }, blur = true, ignore_alpha = 0.25 })
pcall(hl.layer_rule, { name = "rice-frame-noanim", match = { namespace = "rice-frame" }, no_anim = true })

-- V7.39: the Files right-click menu lives on its own layer, so the blur behind it is the real backdrop (another app
-- behind the Files window included), not the window's own tiles
pcall(hl.layer_rule, { name = "rice-files-menu-blur", match = { namespace = "rice-files-menu" }, blur = true, ignore_alpha = 0.25, no_anim = true })
