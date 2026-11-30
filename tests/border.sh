#!/usr/bin/env bash
# V7.56: window borders follow the colour scheme you picked, and survive an update. No live session: a fake hyprctl
# records what border-sync would set, and a temporary HOME holds the config files. Reads/executes the real scripts.
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/home/.config/hypr" "$tmp/home/.config/rice" "$tmp/bin"
cat >"$tmp/bin/hyprctl" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$HYPR_MARK"
EOF
chmod +x "$tmp/bin/hyprctl"
mark="$tmp/ran"
run() { HOME="$tmp/home" PATH="$tmp/bin:$PATH" HYPR_MARK="$mark" bash "$root/bin/border-sync"; }
n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { printf 'not ok %d - %s\n' "$n" "$1"; exit 1; }

bordercol="$tmp/home/.config/hypr/border-colors.txt"
pal="$tmp/home/.config/rice/palette.json"
hyprjson="$tmp/home/.config/rice/hypr.json"
flag="$tmp/home/.config/rice/border-custom"

# the theme palette wins over a stale border-colors.txt (an update could leave the old colours there): the border
# the user picked in Settings is the one that shows
printf '#ffffff\n#e2e2e2\n' >"$bordercol"
printf '{\n "primary": "#f48fa8",\n "tertiary": "#9b8cff"\n}\n' >"$pal"
rm -f "$mark"; run
grep -q 'rgba(f48fa8ff)' "$mark" 2>/dev/null && grep -q 'rgba(9b8cffff)' "$mark" 2>/dev/null \
  && ok "the picked theme colour colours the window border (not the stale border-colours file)" \
  || bad "window border does not follow the picked theme colour"

# a border-custom flag left behind by an update, with the saved setting on wallpaper, must not stop the colours
: >"$flag"; printf '{"borders":{"mode":"wallpaper"}}\n' >"$hyprjson"
rm -f "$mark"; run
[ -e "$mark" ] && ok "a stale custom-border flag no longer blocks the theme borders" \
  || bad "a stale flag still stops the theme borders, so they fall back to the default gradient"

# a genuine custom choice is respected: border-sync leaves it alone (rice-settings.lua owns it)
printf '{"borders":{"mode":"custom"}}\n' >"$hyprjson"
rm -f "$mark"; run
[ -e "$mark" ] && bad "a real custom border choice was overwritten" \
  || ok "a real custom border choice is respected"

# no palette yet: fall back to border-colors.txt (plain colours still apply)
rm -f "$pal" "$hyprjson" "$flag"
printf '#aabbcc\n#ddeeff\n' >"$bordercol"
rm -f "$mark"; run
[ -e "$mark" ] && ok "without a palette the border-colours file still applies" \
  || bad "without a palette nothing was applied"

# a colour file carrying Lua is still refused (the value goes through hyprctl eval)
printf '0)ff)") } }) os.execute("id") --\n#ffffff\n' >"$bordercol"
rm -f "$mark"; run
[ -e "$mark" ] && bad "border-sync passed a non-hex value through" \
  || ok "a colour file carrying anything but hex is still refused"
