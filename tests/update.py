#!/usr/bin/env python3
"""an update never leaves half of an old shell (V9.2.1): your changed files, rice-update repair, rice-update back, the restart"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
n = 0


def ok(good, what, more=""):
    global n
    n += 1
    print("%s %d - %s" % ("ok" if good else "not ok", n, what))
    if not good:
        print(more)
        sys.exit(1)


def put(p, t, x=False):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w") as f:
        f.write(t)
    if x:
        os.chmod(p, 0o755)


def read(p):
    return open(p).read() if os.path.exists(p) else None


T = tempfile.mkdtemp()
# ---------- the installer's copying, taken out of install.sh ----------
src = open(ROOT + "/install.sh").read()
a, b = src.index("sum_of() {"), src.index("# V6.83: the files you had before")
c, d = src.index("was_there() {"), src.index("# V6.80: a file the installer changes in place")
e, f = src.index("copy_tree() {"), src.index("missing_cmds() {")
H = T + "/home"
# bash 3.2 (macOS) trips over an empty array under set -u: the test's own shell leaves it off
put(T + "/copy.sh", '''set -Eo pipefail
HOME=%s; ROOT=%s; USER=me; DRY_RUN=0; BK=%s/bk; PREV_REV=""; PRE_LIST=/dev/null
SUMS="$HOME/.config/rice/installed.sums"; KEPTF="$HOME/.cache/rice/kept-edits"
warn() { echo "$*"; }
''' % (H, T + "/src", T) + src[a:b] + src[c:d] + src[e:f] + 'copy_tree "$ROOT/quickshell/rice-desktop" "$HOME/.config/quickshell/rice-desktop"\n')
Q, S = H + "/.config/quickshell/rice-desktop", T + "/src/quickshell/rice-desktop"


def install(files):
    shutil.rmtree(S, ignore_errors=True)
    for k, v in files.items():
        put(S + "/" + k, v)
    p = subprocess.run(["bash", T + "/copy.sh"], capture_output=True, text=True)
    ok(p.returncode == 0, "installed", p.stdout + p.stderr)


v1 = {"shell.qml": "one", "Bar.qml": "bar 1\n", "Look.qml": "look 1 @HOME@\n"}
install(v1)
ok(read(Q + "/Bar.qml") == "bar 1\n" and read(Q + "/Look.qml") == "look 1 " + H + "\n", "a first install")
put(Q + "/Bar.qml", "bar 1\nmine\n")
put(Q + "/Look.qml", "look 1 changed\n")
install({"shell.qml": "two", "Bar.qml": "bar 2\n", "Look.qml": "look 1 @HOME@\n", "New.qml": "new\n"})
ok(read(Q + "/Bar.qml") == "bar 2\n", "a file you changed and the new version changes too: the new one goes in")
ok(read(Q + "/Bar.qml.rice-mine") == "bar 1\nmine\n", "yours lies next to it")
ok(read(Q + "/Look.qml") == "look 1 changed\n" and not os.path.exists(Q + "/Look.qml.rice-mine"), "one the shell did not change keeps your change")
ok(read(H + "/.cache/rice/kept-edits").strip().endswith("Bar.qml"), "the summary names it")
# what an update before V9.2.1 left behind: the old file stayed, the new one next to it
put(Q + "/Bar.qml", "bar 1\nmine\n")
put(Q + "/Bar.qml.rice-update", "bar 2\n")
put(Q + "/shell.qml", "two, changed")
install({"shell.qml": "three", "Bar.qml": "bar 3\n", "Look.qml": "look 1 @HOME@\n", "New.qml": "new\n"})
ok(read(Q + "/Bar.qml") == "bar 3\n" and not os.path.exists(Q + "/Bar.qml.rice-update"), "a shell that was broken that way is whole again")
ok(read(Q + "/shell.qml") == "three" and read(Q + "/shell.qml.rice-mine") == "two, changed", "shell.qml too")

# V9.8.0: files the new version no longer ships are taken away; yours (.rice-mine, or a file you changed) stay
put(Q + "/Old.qml", "old thing")
put(Q + "/Gone.qml.rice-mine", "my edit")
put(Q + "/Gone.qml.rice-mine", "my edit")
put(Q + "/Bar.qml.rice-new", "half")
put(Q + "/Bar.qml.rice-update", "older")
put(Q + "/OldDir/Thing.qml", "from another branch")
install({"shell.qml": "three", "Bar.qml": "bar 3\n", "Look.qml": "look 1 @HOME@\n", "New.qml": "new\n"})
ok(not os.path.exists(Q + "/Old.qml") and not os.path.exists(Q + "/Gone.qml"), "a file of an older version is removed", str(os.listdir(Q)) + " " + read(H + "/.cache/rice/kept-edits.removed"))
ok(not os.path.exists(Q + "/OldDir/Thing.qml") and not os.path.exists(Q + "/OldDir"), "and its empty folder too")
ok(read(Q + "/Gone.qml.rice-mine") == "my edit", "your edit next to a gone file stays")
ok(not os.path.exists(Q + "/Bar.qml.rice-new") and not os.path.exists(Q + "/Bar.qml.rice-update"), "leftover .rice-new/.rice-update are dropped")
ok(read(Q + "/New.qml") == "new\n", "files this version ships are in")
# a file you changed that this version drops stays (you may still want it)
put(Q + "/Mine.qml", "mine\nmore")
install({"shell.qml": "three", "Bar.qml": "bar 3\n", "Look.qml": "look 1 @HOME@\n", "New.qml": "new\n", "Mine.qml": "mine\n"})
put(Q + "/Mine.qml", "mine\nmore")
install({"shell.qml": "three", "Bar.qml": "bar 3\n", "Look.qml": "look 1 @HOME@\n", "New.qml": "new\n"})
ok(read(Q + "/Mine.qml") == "mine\nmore", "a file you changed is not removed")
put(Q + "/Old.qml", "old thing")
put(Q + "/Old.qml.rice-mine", "mine next to a gone file")
install({"shell.qml": "three", "Bar.qml": "bar 3\n", "Look.qml": "look 1 @HOME@\n", "New.qml": "new\n"})
ok(read(Q + "/Old.qml") == "old thing" and read(Q + "/Old.qml.rice-mine") == "mine next to a gone file", "a gone file you have an edit for keeps both")
# V9.8.0: default settings (config/rice/*.json) go in only where there is none yet; an update never touches yours
src = open(ROOT + "/install.sh").read()
a = src.index("default_settings() {")
b = src.index("apply_settings() {")
put(T + "/defaults.sh", "set -Eo pipefail\nHOME=%s; ROOT=%s; USER=me\n" % (H, T + "/src") + src[a:b] + "default_settings\n")
D = T + "/src/config/rice"
put(D + "/wallpapers-defaults.json", '{"aurora.jpg": {"w": 2560}}')
put(D + "/desktop.json", '{"widgets": {"clock": {"enabled": true}}}')
put(H + "/.config/rice/desktop.json", '{"widgets": {"clock": {"enabled": false}}}')
p = subprocess.run(["bash", T + "/defaults.sh"], capture_output=True, text=True)
ok(p.returncode == 0 and read(H + "/.config/rice/wallpapers-defaults.json") == '{"aurora.jpg": {"w": 2560}}', "a default setting is put in where it was missing", p.stderr)
ok(read(H + "/.config/rice/desktop.json") == '{"widgets": {"clock": {"enabled": false}}}', "yours is never overwritten")
put(D + "/desktop.json", '{"widgets": {}}')
subprocess.run(["bash", T + "/defaults.sh"], capture_output=True, text=True)
ok(read(H + "/.config/rice/desktop.json") == '{"widgets": {"clock": {"enabled": false}}}', "an update does not touch it either")

end = src.index("\nelse", src.index("  MENU_CHOICE=99"))
start = src.rindex('if [ "$MODE" = update ]; then', 0, end)
plan = 'MODE=update; FAMILY=arch; SKIP_PKGS=1; TAKE_SETTINGS_ARG="$1"\n' + src[start:end] + '\nfi\nprintf "%s" "${WANT[4]}"'
for flag, label in (("0", "a normal update skips the saved settings"), ("1", "an explicit update can use the saved settings")):
    p = subprocess.run(["bash", "-c", plan, "_", flag], capture_output=True, text=True)
    ok(p.returncode == 0 and p.stdout == flag, label, p.stderr)

# ---------- rice-update: back and repair, with a project of three versions ----------
H = T + "/home2"
R = T + "/repo"
env = dict(os.environ, HOME=H, USER="me", PATH=T + "/bin:" + os.environ["PATH"], GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_SYSTEM="/dev/null")
put(T + "/bin/curl", "#!/bin/sh\nexit 1\n", True)          # no network


def g(*a):
    subprocess.run(["git", "-C", R, "-c", "user.name=t", "-c", "user.email=t@t"] + list(a), check=True, stdout=subprocess.DEVNULL, env=env)


def commit(v, bar):
    put(R + "/VERSION", v + "\n")
    put(R + "/quickshell/rice-desktop/shell.qml", "shell %s\n" % v)
    put(R + "/quickshell/rice-desktop/Bar.qml", bar)
    put(R + "/install.sh", '''#!/bin/bash
echo "$(cat VERSION) $* over=${RICE_OVERWRITE:-0}" >>"$HOME/calls"
mkdir -p "$HOME/.config/quickshell" "$HOME/.config/rice"; cp -r quickshell/rice-desktop "$HOME/.config/quickshell/"
cp VERSION "$HOME/.config/rice/version"; pwd >"$HOME/.config/rice/repo"
''', True)
    g("add", "-A")
    g("commit", "-qm", "V" + v)


os.makedirs(R)
subprocess.run(["git", "init", "-q", "-b", "main", R], check=True, env=env)
commit("9.18", "bar 18 @USER@\n")
commit("9.19", "bar 19\n")
put(R + "/fix", "a fix after 9.19\n")
g("add", "-A")
g("commit", "-qm", "fix")
commit("9.20", "bar 20\n")
put(H + "/.config/rice/repo", R + "\n")
subprocess.run(["./install.sh"], cwd=R, env=env, check=True)
put(H + "/.config/rice/version-before", "9.18\n")


def up(*a):
    return subprocess.run([sys.executable, ROOT + "/bin/rice-update"] + list(a), env=env, capture_output=True, text=True, stdin=subprocess.DEVNULL)


j = json.loads(up("back", "list", "--json").stdout)
ok(j == {"now": "9.2.0", "before": "9.1.8", "all": ["9.2.0", "9.1.9", "9.1.8"]}, "the versions there are, and the one you had before", str(j))
p = up("back")
ok(p.returncode == 1 and read(H + "/.config/rice/version") == "9.20\n", "without an answer nothing happens")
p = up("back", "--yes")
ok(p.returncode == 0 and read(H + "/.config/rice/version") == "9.18\n", "back to the version from before", p.stdout + p.stderr)
ok(read(H + "/.config/rice/repo") == R + "\n" and "over=1" in read(H + "/calls").split("\n")[-2], "the project folder stays yours")
ok(subprocess.run(["git", "-C", R, "rev-parse", "--abbrev-ref", "HEAD"], capture_output=True, text=True, env=env).stdout.strip() == "main" and read(R + "/VERSION") == "9.20\n", "and on the newest version")
ok(not [x for x in os.listdir(H + "/.cache/rice") if x.startswith("back-")], "nothing is left behind")
p = up("back", "9.1.9", "--yes")
ok(p.returncode == 0 and read(H + "/.config/rice/version") == "9.19\n", "to a version by its name")
ok(up("back", "1.23", "--yes").returncode == 1, "a version that never was")
B = H + "/.config/quickshell/rice-desktop/Bar.qml"
put(B, "broken")
p = up("repair")
ok(p.returncode == 0 and read(B) == "bar 19\n" and read(B + ".rice-mine") == "broken", "repair: the files of the version you have, not of the newest", p.stdout + p.stderr)
ok(up("repair").returncode == 1, "nothing to repair says so")

# ---------- rice-desktop keep: one that does not load is repaired once, then the window with the way back ----------
H = T + "/home3"
env["HOME"] = H
for t in ("rice-desktop", "rice-running"):
    put(H + "/.local/bin/" + t, read(ROOT + "/bin/" + t), True)
put(H + "/.config/quickshell/rice-desktop/shell.qml", "x")
put(H + "/.config/quickshell/rice-rescue/shell.qml", "x")
put(T + "/bin/qs", '''#!/bin/bash
case "$*" in
  list*) [ -e "$HOME/rescue" ] && [[ "$*" = *rice-rescue* ]] && echo "Process ID: 1"; exit 0 ;;
  *rice-rescue*) echo "$RICE_WHY" >"$HOME/rescue"; exit 0 ;;
esac
echo x >>"$HOME/starts"
[ -e "$HOME/good" ] && { echo "INFO: Configuration Loaded"; exit 0; }
[ -e "$HOME/crash" ] && exit 139
echo "ERROR: Failed to load configuration"; exit 255
''', True)
put(H + "/.local/bin/rice-update", '#!/bin/bash\necho "$1" >>"$HOME/asked"\n[ -e "$HOME/can" ] && touch "$HOME/good"\n', True)


def keep(*flags):
    for x in ("good", "can", "crash", "rescue", "asked", "starts"):
        if os.path.exists(H + "/" + x):
            os.remove(H + "/" + x)
    for x in flags:
        put(H + "/" + x, "")
    subprocess.run(["bash", H + "/.local/bin/rice-desktop", "keep"], env=env, timeout=60, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    import time
    time.sleep(0.5)
    return [(read(H + "/" + x) or "").strip().count(w) for x, w in (("starts", "x"), ("asked", "repair"), ("rescue", "load"), ("rescue", "crash"))]


ok(keep("can") == [2, 1, 0, 0], "files that do not fit: repaired, and it starts", str(keep("can")))
r = keep()
ok(r == [1, 1, 1, 0], "not repairable: the window says so, once", str(r))
r = keep("crash")
ok(r == [5, 0, 0, 1], "one that crashes: five times, then the window", str(r))
put(T + "/bin/nano", "#!/usr/bin/env python3\nimport time\ntime.sleep(20)\n", True)
ed = subprocess.Popen([T + "/bin/nano", H + "/.config/quickshell/rice-desktop/Bar.qml"])
run = lambda *a: subprocess.run(["bash", H + "/.local/bin/rice-running", "rice-desktop"] + list(a), env=env).returncode
import time
time.sleep(0.3)
ok(run() == 1, "an editor with a file of the shell open is not a running shell")
run("kill")
ok(ed.poll() is None, "and a restart does not close it")
ed.kill()
sh = subprocess.Popen(["bash", "-c", 'exec -a /usr/bin/qs python3 -c "import time; time.sleep(20)" -n -p "$0"', H + "/.config/quickshell/rice-desktop"])
time.sleep(0.5)
ok(run() == 0, "Quickshell with it is")
run("kill")
time.sleep(0.3)
ok(sh.poll() is not None, "and a restart ends it")
shutil.rmtree(T)
print("1..%d" % n)
