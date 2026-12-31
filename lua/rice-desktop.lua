-- starts the desktop widgets, dock, hot corner and welcome screen (DarkShadow's Shell)
pcall(require, "rice-language")
hl.on("hyprland.start", function()
    -- without systemd (Void): PipeWire and the password prompt agent are started here
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/rice-sys session")
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/rice-desktop start")
    -- your cursor from Settings > Cursors (Bibata Modern Ice by default)
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/rice-cursor restore")
end)

-- blurred Files (see rice-look) and floating pop-up apps.
-- pcall: if your Hyprland does not know a key, it is skipped instead of breaking the config.
local function rule(r) pcall(hl.window_rule, r) end
-- Files is see-through through its own colors (rice-look: darkshadow.css), so its text stays sharp and the blur shows
rule({ name = "rice-calendar-float", match = { class = "org.gnome.Calendar" }, float = true, center = true, size = "900 650" })

-- full-screen layers that animate themselves: no extra pop-in from Hyprland
pcall(hl.layer_rule, { name = "rice-welcome-noanim", match = { namespace = "rice-welcome" }, no_anim = true })
pcall(hl.layer_rule, { name = "rice-arrive-noanim", match = { namespace = "rice-arrive" }, no_anim = true })
pcall(hl.layer_rule, { name = "rice-lens-noanim", match = { namespace = "^(rice-lens|rice-askpass)$" }, no_anim = true })
pcall(hl.layer_rule, { name = "rice-catch-noanim", match = { namespace = "rice-catch" }, no_anim = true })
-- V9.1.2: these move by themselves: Hyprland's own pop-in and fade on top of it made them start late and heavy (and pulled the
-- launcher off the bar it grows out of)
for _, n in ipairs({ "launcher", "gamebar", "cc", "deskmenu", "barmenu", "emoji", "notify-popup", "bar", "snow" }) do
    pcall(hl.layer_rule, { name = "rice-" .. n .. "-noanim", match = { namespace = "rice-" .. n }, no_anim = true })
end
pcall(hl.layer_rule, { name = "rice-wallfx-noanim", match = { namespace = "rice-wallfx" }, no_anim = true })
pcall(hl.layer_rule, { name = "rice-widget-noanim-desktop", match = { namespace = "rice-widget" }, no_anim = true })
pcall(hl.layer_rule, { name = "rice-tour-dim-noanim", match = { namespace = "rice-tour-dim" }, no_anim = true })

-- the bar and its island: blurred here too (rice-rofi.lua has the same rule, but it is only wired in once Settings >
-- Launcher was used: on a fresh install the bar had no blur at all)
pcall(hl.layer_rule, { name = "rice-bar-blur-desktop", match = { namespace = "rice-bar" }, blur = true, ignore_alpha = 0.25 })
pcall(hl.layer_rule, { name = "rice-bar-foreground", match = { namespace = "rice-bar-foreground" }, blur = false, no_anim = true })
