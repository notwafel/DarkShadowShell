#!/usr/bin/env bash
# lighter on battery (rice-performance live): it changes the running Hyprland only, puts your own settings back, and saves nothing
cd "$(dirname "$0")/.." || exit 1
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/.config/rice" "$T/.config/hypr" "$T/.local/bin" "$T/bin"
cp bin/hypr-set bin/rice-performance "$T/.local/bin/"; cp config/hypr/hyprland.lua "$T/.config/hypr/"
cat >"$T/bin/hyprctl" <<'S'
#!/usr/bin/env bash
if [ "$1" = eval ]; then echo "$2" >>"$HOME/evals"; case "$2" in *passes*) echo "$2" | grep -o 'passes = [0-9]*' | tr -dc 0-9 >"$HOME/passes" ;; esac; echo ok; exit 0; fi
echo "{\"int\": $(cat "$HOME/passes")}"
S
chmod +x "$T/bin/hyprctl"
export HOME="$T" PATH="$T/bin:$PATH"; unset NIRI_SOCKET XDG_CURRENT_DESKTOP
n=0; bad=0
ok() { n=$((n + 1)); if [ "$2" = "$3" ]; then echo "ok $n - $1"; else echo "not ok $n - $1 (got: $2, wanted: $3)"; bad=1; fi; }
P="$T/.local/bin/rice-performance"
echo '{"anim": {"enabled": true, "speed": 100, "style": "jelly"}}' >"$T/.config/rice/hypr.json"
before="$(md5sum "$T/.config/rice/hypr.json" "$T/.config/hypr/"* | md5sum)"
echo 4 >"$T/passes"
"$P" live off; ok "nothing to put back: nothing is done" "$([ -e "$T/evals" ] && echo done)" ""
"$P" live on; ok "fewer passes on battery" "$(cat "$T/passes")" 2
ok "what moves, moves like always (V10)" "$(grep -c 'hl.animation' "$T/evals")" 0
"$P" live on; "$P" live off; ok "your passes come back" "$(cat "$T/passes")" 4
"$P" live calm; ok "Less motion: the windows move like Feather" "$(grep -c 'leaf = "windowsIn".*popin 97%' "$T/evals")" 1
"$P" live on; ok "Less motion off, still on battery: your style" "$(tail -n 20 "$T/evals" | grep -c 'leaf = "windowsIn".*popin 72%')" 1
ok "... and still fewer passes" "$(cat "$T/passes")" 2
"$P" live calm; "$P" live off; ok "both off: your style and your passes" "$(tail -n 24 "$T/evals" | grep -c 'leaf = "windowsIn".*popin 72%') $(cat "$T/passes")" "1 4"
echo '{"passes": 4}' >"$T/.cache/rice/eco.json"; echo 2 >"$T/passes"; : >"$T/evals"; "$P" live on
ok "an update from V9 while on battery: your style is back" "$(grep -c 'leaf = "windowsIn".*popin 72%' "$T/evals")" 1
"$P" live off
"$P" live on; echo 5 >"$T/passes"; "$P" live off; ok "what you change in the meantime stays" "$(cat "$T/passes")" 5
ok "nothing was saved" "$(md5sum "$T/.config/rice/hypr.json" "$T/.config/hypr/"* | md5sum)" "$before"
"$P" eco off >/dev/null; "$P" set balanced >/dev/null 2>&1; ok "the switch stays off when the profile changes" "$("$P" state | grep -c '"eco": false')" 1
exit $bad
