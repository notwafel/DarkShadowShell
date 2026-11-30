#!/usr/bin/env bash
# Sharing a theme keeps the whole look: the settings files (the bar's shadow, the icon theme, the dock, ...) and a
# live wallpaper (the .mov itself, not its still frame). Runs bin/rice-theme in throwaway HOMEs, no shell needed.
# shellcheck disable=SC2015
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
theme="$root/bin/rice-theme"
n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { printf 'not ok %d - %s\n' "$n" "$1"; exit 1; }
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT

have_bar='{"style": "dynamic", "shadow": false}'
a="$work/a"; mkdir -p "$a/.config/rice" "$a/.cache/rice" "$a/out"
printf '%s' "$have_bar" > "$a/.config/rice/bar.json"
printf '{"icons": "glass"}' > "$a/.config/rice/desktop.json"
printf '\x00\x00\x00\x18ftypmp42aaaaaaaa' > "$work/movie.mov"
printf '%s' "$work/movie.mov" > "$a/.cache/rice/live-wallpaper"
HOME="$a" python3 "$theme" save Snap >/dev/null || bad "save"
HOME="$a" python3 - "$a" <<'PY' || bad "capture keeps the snapshot and the video"
import json, sys, os
t=next(v for k,v in json.load(open(sys.argv[1]+'/.config/rice/presets.json'))['themes'].items() if k.startswith('user-'))
assert t['wallpaper'].endswith('movie.mov'), t.get('wallpaper')
assert t['snapshot']['bar.json']['shadow'] is False, t.get('snapshot')
assert 'desktop.json' in t['snapshot'], t['snapshot']
PY
f="$(HOME="$a" python3 "$theme" export user-snap "$a/out" 2>/dev/null)" || bad "export"
[ -f "$f" ] || bad "export wrote no file"
python3 - "$f" <<'PY' || bad "the .dstheme carries the video and the settings"
import json, sys, zipfile
z=zipfile.ZipFile(sys.argv[1]); names=z.namelist()
assert 'wallpaper.mov' in names, names
doc=json.loads(z.read('theme.json'))
assert doc['wallpaper']=='wallpaper.mov', doc.get('wallpaper')
assert doc['theme']['snapshot']['bar.json']['shadow'] is False
PY
ok "a shared theme carries the video wallpaper and every settings file"

b="$work/b"; mkdir -p "$b/.config/rice"
HOME="$b" python3 "$theme" import "$f" >/dev/null 2>&1 || bad "import"
HOME="$b" python3 - "$b" <<'PY' || bad "import keeps the look"
import json, sys, os
t=next(v for k,v in json.load(open(sys.argv[1]+'/.config/rice/presets.json'))['themes'].items() if k.startswith('user-'))
assert t['wallpaper'].endswith('.mov') and os.path.isfile(t['wallpaper']), t.get('wallpaper')
assert t['snapshot']['bar.json']['shadow'] is False
PY
ok "importing puts the video and the settings back"

# V7.54: an update must not change the colour scheme by itself (the saved color-mode is written only when you have none)
grep -q 'rel" = "rice/color-mode" ] && [ -f "$dst" ]' "$root/install.sh" \
  && ok "an update keeps your colour scheme instead of re-applying the saved one" \
  || bad "an update still re-applies color-mode over your own"
