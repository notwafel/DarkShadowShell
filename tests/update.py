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


T = os.path.realpath(tempfile.mkdtemp())
# ---------- the installer's copying, taken out of install.sh ----------
src = open(ROOT + "/install.sh").read()
a, b = src.index("sum_of() {"), src.index("# V6.83: the files you had before")
c, d = src.index("was_there() {"), src.index("prune_installed_tree() {")
e, f = d, src.index("missing_cmds() {")
H = T + "/home"
# bash 3.2 (macOS) trips over an empty array under set -u: the test's own shell leaves it off
put(T + "/copy.sh", '''set -Eo pipefail
HOME=%s; ROOT=%s; USER=me; DRY_RUN=0; BK=%s/bk; PREV_REV=""; PRE_LIST=/dev/null
SUMS="$HOME/.config/rice/installed.sums"; KEPTF="$HOME/.cache/rice/kept-edits"
warn() { echo "$*"; }
''' % (H, T + "/src", T) + src[a:b] + src[c:d] + src[e:f] + 'subdir="${1:-quickshell/rice-desktop}"\ncopy_tree "$ROOT/$subdir" "$HOME/.config/$subdir"\n')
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
ok(read(Q + "/Bar.qml") == "bar 3\n" and read(Q + "/Bar.qml.rice-update") == "bar 2\n", "the current shell is repaired while the unknown sidecar is preserved")
ok(read(Q + "/shell.qml") == "three" and read(Q + "/shell.qml.rice-mine") == "two, changed", "shell.qml too")

# Only withdrawn files proven to be installed and unchanged are eligible for removal.
current = {"shell.qml": "three", "Bar.qml": "bar 3\n", "Look.qml": "look 1 @HOME@\n", "New.qml": "new\n"}
install(dict(current, **{"Old.qml": "old thing", "OldDir/old theme.conf": "old theme"}))
put(Q + "/user.qml", "my settings")
put(Q + "/themes/my custom kitty theme.conf", "my theme")
put(Q + "/LockCopy.qml", "runtime shared component")
put(Q + "/Bar.qml.rice-new", "custom sidecar")
put(Q + "/Gone.qml.rice-mine", "my edit")
put(Q + "/Gone.qml", "untracked current file with an edit")
install(current)
ok(not os.path.exists(Q + "/Old.qml") and not os.path.exists(Q + "/OldDir/old theme.conf"),
   "unchanged withdrawn installed files are removed even with spaces in their names")
ok(read(T + "/bk/.config/quickshell/rice-desktop/Old.qml") == "old thing", "removed files have a backup")
ok(read(Q + "/user.qml") == "my settings" and read(Q + "/themes/my custom kitty theme.conf") == "my theme"
   and read(Q + "/LockCopy.qml") == "runtime shared component", "unrecorded settings, themes, and runtime copies survive")
ok(read(Q + "/Gone.qml.rice-mine") == "my edit" and read(Q + "/Bar.qml.rice-new") == "custom sidecar"
   and read(Q + "/Bar.qml.rice-update") == "bar 2\n", "untracked sidecars survive")
put(Q + "/Old.qml", "old thing")
install(current)
ok(read(Q + "/Old.qml") == "old thing", "a user can reuse a path after an obsolete file is pruned")
ok(read(Q + "/New.qml") == "new\n", "files this version ships are in")
put(Q + "/Existing.qml", "same as the shipped file")
install(dict(current, **{"Existing.qml": "same as the shipped file", "Linked/sub.conf": "old theme"}))
outside = T + "/outside"
put(outside + "/sub.conf", "old theme")
shutil.rmtree(Q + "/Linked")
os.symlink(outside, Q + "/Linked")
install(current)
ok(read(Q + "/Existing.qml") == "same as the shipped file", "an identical file the installer did not write is left alone")
ok(read(outside + "/sub.conf") == "old theme", "pruning does not follow a linked subdirectory")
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
put(T + "/src/hypr/hyprland.lua", "managed Hyprland config")
put(H + "/.config/hypr/user.lua", "untouched user Lua")
put(T + "/src/kitty/kitty.conf", "managed Kitty config")
put(H + "/.config/kitty/themes/my theme.conf", "untouched theme")
for scope in ("hypr", "kitty"):
    subprocess.run(["bash", T + "/copy.sh", scope], check=True)
ok(read(H + "/.config/hypr/user.lua") == "untouched user Lua"
   and read(H + "/.config/kitty/themes/my theme.conf") == "untouched theme",
   "a config update leaves user.lua and custom Kitty themes alone")
# Existing installations retain custom blur settings and respect late user.lua overrides.
hypr_dir = H + "/.config/hypr"
hypr_json = H + "/.config/rice/hypr.json"
hypr_lua = hypr_dir + "/hyprland.lua"
put(hypr_lua, 'pcall(require, "rice-settings")\npcall(require, "user")\n'
              '-- The shell applies its four blur tuning values after user overrides.\n'
              'pcall(require, "rice-blur-profile")\n')
put(hypr_dir + "/user.lua", "custom user Lua")
put(hypr_json, json.dumps({"opts": {"decoration.blur.size": 12, "decoration.blur.passes": 7}}))
hypr_env = dict(os.environ, HOME=H, HYPRLAND_INSTANCE_SIGNATURE="fake")
for key in ("NIRI_SOCKET", "MANGO_INSTANCE_SIGNATURE"):
    hypr_env.pop(key, None)
def migrate_blur():
    subprocess.run([sys.executable, ROOT + "/bin/hypr-set", "blur-profile"], env=hypr_env, check=True)
migrate_blur()
hypr = json.loads(read(hypr_json))
ok(hypr["opts"]["decoration.blur.size"] == 1 and hypr["opts"]["decoration.blur.passes"] == 7,
   "only default blur values migrate")
hypr["opts"]["decoration.blur.size"] = 9
put(hypr_json, json.dumps(hypr))
migrate_blur()
ok(json.loads(read(hypr_json))["opts"]["decoration.blur.size"] == 9, "later updates preserve edited blur")
subprocess.run([sys.executable, ROOT + "/install/lib/fixup.py", "update"], env=hypr_env, check=True,
               stdout=subprocess.DEVNULL)
ok(read(hypr_lua).count('"rice-blur-profile"') == 1 and
   read(hypr_lua).index('"rice-blur-profile"') < read(hypr_lua).index('"user"') and
   read(hypr_dir + "/user.lua") == "custom user Lua", "the generated blur profile loads before untouched user Lua")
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

# Retire the downloaded canvas before its controller is overwritten.
canvas_home = T + "/canvas-home"
canvas_hook = canvas_home + "/.config/hypr/rice-canvas.lua"
canvas_pending = canvas_home + "/.config/rice/infinite-migrate"
canvas_bin = canvas_home + "/bin"
put(canvas_bin + "/rice-canvas", """#!/bin/sh
[ "$1" = off ] && [ -f "$HOME/.config/rice/infinite-migrate" ] || exit 1
[ "${RETIRE_FAIL:-0}" = 0 ] || exit 1
rm -f "$HOME/.config/hypr/rice-canvas.lua"
""", True)
retire = src[src.index("retire_canvas() {"):src.index("# V8.00: turned off")]
retire += 't() { "$@"; }; bk_one() { cp "$1" "$1.backup"; }; retire_canvas'
canvas_env = dict(os.environ, HOME=canvas_home, BIN=canvas_bin, IN_HYPR="1")
put(canvas_hook, "old canvas\n")
p = subprocess.run(["bash", "-c", retire], env={**canvas_env, "RETIRE_FAIL": "1"}, capture_output=True, text=True)
ok(p.returncode != 0 and os.path.exists(canvas_hook) and os.path.exists(canvas_pending),
   "a failed retirement keeps the old hook and pending activation for a retry", p.stderr)
subprocess.run(["bash", "-c", retire], env=canvas_env, check=True)
ok(not os.path.exists(canvas_hook) and os.path.exists(canvas_pending) and read(canvas_hook + ".backup") == "old canvas\n",
   "the old hook is backed up and removed, and activation is queued for the next login")
os.unlink(canvas_pending)
subprocess.run(["bash", "-c", retire], env=canvas_env, check=True)
ok(not os.path.exists(canvas_pending), "an inactive old canvas stays off")

# Run the update refresh with representative saved settings from older installs.
rice_conf = H + "/.config/rice"
settings_before = {
    "settings-app.json": '{"accentShape":"flower","cornerScale":0.65,"lang":"pl","motion":"standard"}',
    "desktop.json": '{"dock":{"showMs":140,"hideMs":300},"icons":{"shape":"diamond","fill":"#123456"}}',
    "bar.json": '{"style":"pills","layout":{"left":["launcher"],"center":["island"],"right":["tray"]}}',
    "extras.json": '{"askpass":false,"myOtherSetting":true}',
    "performance.json": '{"profile":"light"}',
}
for name, data in settings_before.items():
    put(rice_conf + "/" + name, data)
fake_bin = T + "/refresh-bin"
os.makedirs(fake_bin)
for name in ("desktop-set", "rice-bar", "rice-extras"):
    os.symlink(ROOT + "/bin/" + name, fake_bin + "/" + name)
put(fake_bin + "/rice-theme", """#!/bin/sh
echo '{"current": "christmas"}'
if [ "$1" = apply ]; then echo '{}' >"$HOME/.config/rice/settings-app.json"; fi
""", True)
refresh = src[src.index("retire_scene() {"):src.index("# the quiet version of those tasks")]
refresh += src[src.index("refresh_look() {"):src.index("step_finish() {")]
refresh += "\nwith_old_parts() { return 1; }\n"        # (an update from a version that is not old)
subprocess.run(["bash", "-c", 'DRY_RUN=0; t() { [ ! -x "$1" ] || "$@"; }; pkill() { :; };\n'
                + refresh + '\nrefresh_look\n"$BIN/rice-extras" migrate-askpass'],
               env=dict(os.environ, HOME=H, BIN=fake_bin), check=True, stdout=subprocess.DEVNULL)
bar_state = json.loads(subprocess.check_output([fake_bin + "/rice-bar", "state"], env=dict(os.environ, HOME=H)))
ok(all(read(rice_conf + "/" + name) == data for name, data in settings_before.items())
   and "music" in bar_state["layout"]["available"],
   "the update refresh and shell startup preserve Shapes, bar, dock and existing password preferences")

# A missed or unattended offer survives a refresh at the same release.
offer = src[src.index("offer_bar_layout() {"):src.index("offer_depth() {")]
choice = rice_conf + "/update-bar-layout"
env = dict(os.environ, HOME=H, BIN=fake_bin, MODE="update", DRY_RUN="0", RICE_VERSION="9.91",
           HAVE_VERSION="9.91", ASSUME_YES="1", IS_TTY="0", RICE_GUI="0")
defs = 'note() { :; }; ver_newer() { [[ "$1" > "$2" ]]; };\n'
def offer_layout(**changes):
    subprocess.run(["bash", "-c", defs + offer + "\noffer_bar_layout"],
                   env=dict(env, **changes), check=True)
offer_layout()
ok(read(choice) == "pending\n", "an unattended refresh at 9.9.1 queues the bar layout choice")
put(choice, "done\n")
offer_layout(RICE_GUI="1", HAVE_VERSION="9.92")
ok(read(choice) == "done\n", "a newer installed version does not get the 9.9.1 offer")
put(choice, "pending\n")
offer_layout(RICE_GUI="1", RICE_VERSION="9.92")
ok(read(choice) is None, "a higher release clears the unanswered 9.9.1 offer")
asked = subprocess.check_output(
    ["bash", "-c", defs + 'confirm_yes() { echo "$1"; return 1; };\n' + offer + "\noffer_bar_layout"],
    env=dict(env, ASSUME_YES="0", IS_TTY="1"), text=True)
ok("Show tray apps" in asked and "Use wide Dynamic Island panels" in asked and read(choice) == "done\n",
   "an interactive refresh asks both questions and remembers the answers")

offer_layout(RICE_GUI="1", WAYLAND_DISPLAY="test")
ok(read(choice) == "pending\n", "a graphical update leaves the choices pending for the Settings dialog")
put(fake_bin + "/rice-settings", '#!/bin/sh\nexit 0\n', True)
actions = subprocess.check_output(
    ["bash", "-c", defs + 't() { echo "$*"; }; detach() { echo "$*"; };\n' + offer + "\noffer_bar_layout"],
    env=dict(env, RICE_TUI="1", WAYLAND_DISPLAY="test"), text=True)
ok("rice-settings park" in actions and "rice-settings 35" in actions and read(choice) == "pending\n",
   "the full-screen installer opens the pending layout dialog after an update")


# A normal update can update known shell modules while preserving locally modified or unknown Lua.
a, b = src.index("copy_lua() {"), src.index("# ------------------------------------------------------------------ your saved settings")
lua = T + "/src/lua"
put(lua + "/rice-current.lua", "old shipped add-on\n")
put(lua + "/rice-edited.lua", "old shipped add-on\n")
put(lua + "/rice-unknown.lua", "new shipped add-on\n")
put(hypr_dir + "/rice-unknown.lua", "unknown local add-on\n")
copy_lua_script = (open(T + "/copy.sh").read().split('subdir="', 1)[0] + src[a:b] + '\ncopy_lua\n')
p = T + "/copy-lua.sh"
put(p, "MODE=update\n" + copy_lua_script)
subprocess.run(["bash", p], check=True)
put(hypr_dir + "/rice-edited.lua", "my keybinds\n")
put(lua + "/rice-current.lua", "new shipped add-on\n")
put(lua + "/rice-edited.lua", "new shipped add-on\n")
subprocess.run(["bash", p], check=True)
ok(read(hypr_dir + "/rice-current.lua") == "new shipped add-on\n"
   and read(hypr_dir + "/rice-edited.lua") == "my keybinds\n"
   and read(hypr_dir + "/rice-unknown.lua") == "unknown local add-on\n",
   "the update copies known unmodified Lua add-ons and preserves local ones")

# Old copies of a shipped Lua module can be recognized without replacing a user's edits.
repo_env = dict(os.environ, GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_SYSTEM="/dev/null")
def fixture_git(*args):
    subprocess.run(["git", "-C", T + "/src", "-c", "user.name=test", "-c", "user.email=test@example.com", *args],
                   env=repo_env, check=True, stdout=subprocess.DEVNULL)
fixture_git("init", "-q")
put(lua + "/rice-canvas-existing.lua", "old shipped canvas\n")
put(hypr_dir + "/rice-canvas-existing.lua", "old shipped canvas\n")
fixture_git("add", "lua/rice-canvas-existing.lua")
fixture_git("commit", "-qm", "old canvas")
put(lua + "/rice-canvas-existing.lua", "new shipped canvas\n")
fixture_git("add", "lua/rice-canvas-existing.lua")
fixture_git("commit", "-qm", "new canvas")
subprocess.run(["bash", p], check=True)
ok(read(hypr_dir + "/rice-canvas-existing.lua") == "new shipped canvas\n",
   "the updater replaces an older shipped Lua module even if its manifest entry is missing")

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


# Pulling a commit with the same VERSION leaves an install available until its build is copied.
marker = H + "/.config/rice/installed-commit"
def head():
    return subprocess.check_output(["git", "-C", R, "rev-parse", "HEAD"], env=env, text=True)
put(marker, head())
commit("9.20", "bar 20 with fixes\n")
checked = json.loads(up("check", "--offline", "--json").stdout)
ok(checked["installed"] == checked["latest"] and checked["update"] and checked["changes"] == 1,
   "an already pulled commit at the same version still needs to be installed")
os.unlink(marker)
checked = json.loads(up("check", "--offline", "--json").stdout)
ok(checked["update"], "older installs without a build marker can detect a pulled bar change")
subprocess.run(["./install.sh"], cwd=R, env=env, check=True)
put(marker, head())
checked = json.loads(up("check", "--offline", "--json").stdout)
ok(not checked["update"], "once the checked-out build is installed the update disappears")
os.unlink(marker)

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
env["HYPRLAND_INSTANCE_SIGNATURE"] = "test"
for t in ("rice-desktop", "rice-running"):
    put(H + "/.local/bin/" + t, read(ROOT + "/bin/" + t), True)
put(H + "/.config/quickshell/rice-desktop/shell.qml", "x")
put(H + "/.config/quickshell/rice-rescue/shell.qml", "x")
put(T + "/bin/setsid", '#!/bin/sh\n[ "$1" != -f ] || shift\nexec "$@"\n', True)
put(T + "/bin/qs", '''#!/bin/bash
case "$*" in
  list*)
    if [[ "$*" = *rice-rescue* ]] && [ -e "$HOME/rescue" ]; then echo "Process ID: 1"; fi
    if [[ "$*" = *rice-desktop* ]] && [ -e "$HOME/running-pid" ]; then echo "Process ID: $(cat "$HOME/running-pid")"; fi
    exit 0 ;;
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
if sys.platform == "darwin":
    # macOS pgrep examines the executable name rather than the synthetic argv[0].
    put(H + "/running-pid", str(sh.pid))
ok(run() == 0, "Quickshell with it is")
run("kill")
time.sleep(0.3)
ok(sh.poll() is not None, "and a restart ends it")
shutil.rmtree(T)
print("1..%d" % n)
