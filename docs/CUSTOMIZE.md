# Customize

Everything is in **Settings** (`SUPER+U`). The same actions exist as commands:

```bash
waybar-set style flat|floating|islands|island
waybar-set group none|pills|segmented
waybar-set opacity 0.9
waybar-set island-width 1000      # width of "One island"
waybar-set power-nudge 14         # gap left of the power button
waybar-set power-size 18          # power button icon size
waybar-set distro-icon on|off     # logo that matches your distro
waybar-set autohide on|off
```

## Rofi
Use **Settings > Rofi**, or the command line:

```bash
rice-rofi set theme shadow|graphite|midnight|rose|paper
rice-rofi set layout list|grid|bar
rice-rofi set position top|center|bottom
rice-rofi set transparency on|off
rice-rofi set blur on|off
rice-rofi reset          # defaults
rice-rofi restore        # give back your original rofi and Hyprland files
```
The theme is written to `~/.config/rofi/shadows.rasi` and loaded from `~/.config/rofi/config.rasi`. Your previous `@theme` lines are commented out (backup: `config.rasi.bak-rice-rofi`).

## Theme
```bash
rice-colors list             # all schemes
rice-colors mode ocean       # auto, grey, navy, mono, slate, stone, steel, ash, ink, ocean, sky, ...
```
The colour scheme colours the whole shell and the window borders: `border-sync` takes the border colour from the same palette, so the scheme you pick reaches the windows too (and an update no longer resets it). If you pick your own border colours in **Settings > Hyprland > Borders**, that choice is respected.

## Security (Auto secure)
**Settings > System > Security** (also searchable) shows a firewall and open-port check, a ClamAV virus scan, and **Auto secure**:
```bash
rice-autosecure              # firewall on with safe defaults, asks which services to let in
rice-security state          # what Security shows, as JSON
rice-security scan quick     # a virus scan
```
Auto secure blocks incoming connections and keeps outgoing open; it asks before each port (SSH, Samba, a game server) and opens a terminal for your password, so nothing is opened without your yes.

## Notifications (swaync)
```bash
rice-notify set pos_x left|center|right
rice-notify set layout controls-top|controls-bottom|minimal
rice-notify set style glass|solid|outline
rice-notify test             # send a test notification
rice-notify restore          # give back your original swaync files
```

## Idle & Lockscreen (hypridle + hyprlock)
```bash
rice-lock set lock_after 5          # minutes, 0 = never
rice-lock set suspend_after 30
rice-lock set clock big|stacked|minimal
rice-lock set background screenshot|wallpaper|color
rice-lock restore                   # give back your original hyprlock.conf and hypridle.conf
```

## Screenshots and recording
```bash
rice-hotcorner shot region   # screenshot of a region
rice-hotcorner record full   # start recording (run "record stop" to stop)
```
