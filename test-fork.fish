#!/usr/bin/env fish
set -l REPO_URL https://github.com/notwafel/DarkShadowShell.git
set -l BR feat/shell-fixes-and-perf
set -l DIR (test -n "$RICE_DIR"; and echo $RICE_DIR; or echo $HOME/.local/share/darkshadowshell)

echo "== 1. kopia na branch"
if test -d "$DIR/.git"
    git -C "$DIR" fetch origin $BR; and git -C "$DIR" checkout -B $BR origin/$BR
else
    env RICE_DIR="$DIR" RICE_REPO="$REPO_URL" RICE_BRANCH="$BR" curl -fsSL "https://raw.githubusercontent.com/notwafel/DarkShadowShell/$BR/install/get.sh" | bash
end
cd "$DIR"
echo "== HEAD: "(git log -1 --oneline); git status --short | head

echo "== 2. testy repo"
for t in lang entries walls perf glass
    echo "-- tests/$t.py"; python3 "tests/$t.py"; echo "exit $status"
end
echo "-- qml-syntax"; bash tests/qml-syntax.sh; echo "exit $status"
echo "-- qml-names";  bash tests/qml-names.sh;  echo "exit $status"

echo "== 3. updater"
echo "== język przed: "(~/.local/bin/rice-region state 2>/dev/null | tr '\n' ' ')
~/.local/bin/rice-update snapshot on
~/.local/bin/rice-update; echo "rice-update exit $status"
echo "== HEAD po update: "(git log -1 --oneline)
~/.local/bin/rice-update back list
ls -t ~/DarkShadow-backups/before-updates 2>/dev/null | head -3
echo "== język po: "(~/.local/bin/rice-region state 2>/dev/null | tr '\n' ' ')

echo "== 4. domyślne ustawienia"
ls -l ~/.config/rice/wallpapers-defaults.json; and head -c 300 ~/.config/rice/wallpapers-defaults.json; echo

echo "== 5. live wallpaper pause"
~/.local/bin/rice-walls pause on;  sleep 1; echo "-- pause on:";  pgrep -a mpvpaper
~/.local/bin/rice-walls pause off; sleep 1; echo "-- pause off:"; pgrep -a mpvpaper

echo "== 6. restart shella i GPU w spoczynku"
~/.local/bin/rice-desktop restart
sleep 5
ps -eo pid,pcpu,pmem,comm | grep -Ei 'quickshell|qs$|mpvpaper' | grep -v grep
command -q nvidia-smi; and nvidia-smi --query-compute-apps=pid,process_name,used_memory --format=csv
tail -5 ~/.cache/rice/desktop.log 2>/dev/null
echo "== DONE — ręcznie: kolejność kafelków CC, task view drag, desktop menu glass, bar seconds idle, update z edytowanym plikiem"
