# Customize

Everything is in **Settings** (`SUPER+U`). The same actions exist as commands:

```bash
rice-bar set style flow|one|capsule|drops|wings|notch|dynamic|floating|islands
rice-bar set clock_look line|bubbles|stack|big
rice-bar set position top|bottom|left|right
rice-bar set opacity 0.72
rice-bar set autohide on|off
rice-bar set logo auto|apps|atom|moon|arch|...
rice-bar set batt_style pixel|capsule|ring|upright|outline|segments|number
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

## Notifications (swaync)
```bash
rice-notify set pos_x left|center|right
rice-notify set layout controls-top|controls-bottom|minimal
rice-notify set style glass|solid|outline
rice-notify test             # send a test notification
rice-notify restore          # give back your original swaync files
```

## Lock & login (hypridle + hyprlock)
```bash
rice-lock set lock_after 5          # minutes, 0 = never
rice-lock set suspend_after 30
rice-lock set clock big|stacked|minimal
rice-lock set style atom             # depth, atom, orbit, horizon, poster, stage, recap, cards, glance, classic
rice-lock set away orbit            # the picture while you are away: also shapes and slides (your wallpapers)
rice-lock set away_after 3          # minutes, 0 = none; it has to be sooner than the lock
rice-lock away try shapes           # see it now
rice-boot plan                      # the boot animation (Plymouth): what it would change here, nothing is done
rice-boot on atom                   # atom, orbit, night, aurora, bloom, morph, galaxy, drops, own or theme:NAME; rice-boot off takes everything back
rice-boot own ~/Downloads/logo.gif  # your own picture, GIF, video or theme folder, then: rice-boot on own
desktop-set wset term cmd btop      # what the Terminal widget runs ("" = your shell); desktop-set widget term on
rice-sddm clock horizon             # the login screen: depth, atom, orbit, horizon, poster ...
rice-lock set background screenshot|wallpaper|color
rice-lock restore                   # give back your original hyprlock.conf and hypridle.conf
```

## Screenshots and recording
```bash
rice-hotcorner shot region   # screenshot of a region
rice-hotcorner record full   # start recording (run "record stop" to stop)
```
