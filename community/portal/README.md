# DarkShadow's file picker (our Files in the portal)

Firefox and the GTK apps ask the desktop portal for a file. By default that is `xdg-desktop-portal-gtk`, a plain
solid GTK dialog. This makes **our Files** answer instead: the same glass, the same tiles, the same places.

## What it is

- `rice-fileportal` — a backend for `org.freedesktop.impl.portal.FileChooser` (plain Python, no packages). It shows
  our Files in its picker mode and answers with what you picked.
- `portals.conf` — tells `xdg-desktop-portal` to send `FileChooser` to it.

Both are put in place by `./install.sh` (and by `./sync.sh` on an installed computer). They are **not** part of
`config/`, so an update never overwrites a `portals.conf` you edited yourself.

## Turning it off

```bash
rm -f ~/.config/xdg-desktop-portal/portals.conf
systemctl --user restart xdg-desktop-portal
```

The file dialog goes back to GTK at once. Our Files is still the file manager (SUPER + E); only the dialog changes.

## When it does not show up

- A session without `xdg-desktop-portal` (or with `-hyprland` only) has no portal to point at: the apps then use
  their own dialog and nothing here runs.
- Flatpak apps only see the files you pick; the sandbox stays.
- Apps that draw their own dialog (Qt's `QFileDialog` in some programs, e.g. OBS) never ask the portal.
- If the picker window does not open, check `~/.cache/rice/picker/` — a request file there means the backend was
  asked; no answer file next to it means the window did not start (`rice-app picker <file>` runs it by hand).
