#!/usr/bin/env bash
# Checks for the security helpers in install/lib/secure.sh, the pinned hashes in install/checksums.txt and the
# update guards. Runs anywhere (no Linux, no network) and in CI on every push.
set -Euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

warn() { echo "  warn: $*" >&2; }
fail() { echo "  fail: $*" >&2; }
ROOT="$tmp/repo"
CHECKSUMS="$root/install/checksums.txt"
# shellcheck source=../install/lib/secure.sh
. "$root/install/lib/secure.sh"

n=0
ok() { n=$((n + 1)); printf 'ok %d - %s\n' "$n" "$1"; }
bad() { printf 'not ok %d - %s\n' "$n" "$1"; exit 1; }

# ---- the checksum list: "<64 hex>  <name>", unique names
awk 'NF && $1 !~ /^#/ { print NF, $1, $2 }' "$CHECKSUMS" >"$tmp/list"
[ -s "$tmp/list" ] && ok "checksums.txt has entries" || bad "checksums.txt is empty"
while read -r fields hash name; do
  [ "$fields" = 2 ] || bad "not two fields: $hash $name"
  case "$hash" in *[!0-9a-f]*|"") bad "not a lowercase SHA-256: $hash" ;; esac
  [ "${#hash}" = 64 ] || bad "not 64 characters: $hash"
done <"$tmp/list"
ok "every line is a SHA-256 and a file name"
[ -z "$(cut -d' ' -f3 "$tmp/list" | sort | uniq -d)" ] && ok "no duplicate names" || bad "duplicate names"

# ---- the helpers: pinned name, bad hash, no pin, archive paths
printf payload >"$tmp/f"
[ "$(sha256_of "$tmp/f")" = "$(printf payload | shasum -a 256 | cut -d' ' -f1)" ] && ok "sha256_of" || bad "sha256_of"
printf '%s  known.bin\n' "$(sha256_of "$tmp/f")" >"$tmp/own.txt"
CHECKSUMS="$tmp/own.txt"
[ "$(expected_sha known.bin)" = "$(sha256_of "$tmp/f")" ] && ok "expected_sha finds the pinned hash" || bad "expected_sha"
[ -z "$(expected_sha other.bin)" ] && ok "expected_sha is empty for an unknown file" || bad "expected_sha unknown"
printf 'not the pinned bytes' >"$tmp/bad.bin"
fetch_verified "file://$tmp/bad.bin" "$tmp/dl.bin" known.bin && bad "fetch_verified accepted a bad hash"
[ ! -e "$tmp/dl.bin" ] && ok "fetch_verified refuses a bad hash and deletes it" || bad "fetch_verified left a bad file"
fetch_verified "file://$tmp/f" "$tmp/dl2.bin" other.bin && bad "fetch_verified accepted an unpinned name"
[ ! -e "$tmp/dl2.bin" ] && ok "fetch_verified refuses an unpinned name" || bad "fetch_verified downloaded unpinned"

mkdir -p "$tmp/src/pkg" && echo hi >"$tmp/src/pkg/file"
tar -cf "$tmp/good.tar" -C "$tmp/src" pkg
mkdir -p "$tmp/dest"
extract_verified "$tmp/good.tar" "$tmp/dest" && [ -f "$tmp/dest/pkg/file" ] && ok "extract_verified unpacks a good archive" \
  || bad "extract_verified failed on a good archive"
python3 - "$tmp/evil.tar" "$tmp/abs.tar" <<'PY'
import io, sys, tarfile
for path, name in ((sys.argv[1], "../escaped"), (sys.argv[2], "/tmp/escaped")):
    with tarfile.open(path, "w") as t:
        i = tarfile.TarInfo(name)
        i.size = 1
        t.addfile(i, io.BytesIO(b"x"))
PY
mkdir -p "$tmp/out"
extract_verified "$tmp/evil.tar" "$tmp/out" && bad "extract_verified accepted ../"
[ ! -e "$tmp/escaped" ] && ok "extract_verified refuses ../ (nothing written)" || bad "extract_verified wrote outside"
extract_verified "$tmp/abs.tar" "$tmp/out" && bad "extract_verified accepted an absolute path"
[ ! -e /tmp/escaped ] && ok "extract_verified refuses absolute paths" || { rm -f /tmp/escaped; bad "wrote /tmp/escaped"; }

mkdir -p "$tmp/ln/pkg" && ln -s /etc "$tmp/ln/pkg/out" && ln -s ../../x "$tmp/ln/pkg/up"
tar -cf "$tmp/link.tar" -C "$tmp/ln" pkg/out
tar -cf "$tmp/link2.tar" -C "$tmp/ln" pkg/up
extract_verified "$tmp/link.tar" "$tmp/out" && bad "extract_verified accepted a link to /etc"
ok "extract_verified refuses a link pointing to an absolute path"
extract_verified "$tmp/link2.tar" "$tmp/out" && bad "extract_verified accepted a link to ../"
ok "extract_verified refuses a link pointing up with ../"

# ---- the update guards: remote allowlist, changed installer
mkdir -p "$ROOT"
git -C "$ROOT" init -q
printf 'echo old\n' >"$ROOT/install.sh"
git -C "$ROOT" add install.sh
git -C "$ROOT" -c user.name=t -c user.email=t@t commit -qm old
old="$(git -C "$ROOT" rev-parse HEAD)"
printf 'echo new\n' >"$ROOT/install.sh"
git -C "$ROOT" -c user.name=t -c user.email=t@t commit -qam new
new="$(git -C "$ROOT" rev-parse HEAD)"
printf 'readme\n' >"$ROOT/README.md"
git -C "$ROOT" add README.md
git -C "$ROOT" -c user.name=t -c user.email=t@t commit -qm other
other="$(git -C "$ROOT" rev-parse HEAD)"

remote() { git -C "$ROOT" remote remove origin 2>/dev/null; git -C "$ROOT" remote add origin "$1"; update_remote_ok; }
remote "git@github.com:notwafel/DarkShadowShell.git" && ok "accepts the ssh remote" || bad "ssh remote"
remote "https://github.com/shadowww-dev/DarkShadowShell" && ok "accepts the https remote" || bad "https remote"
remote "https://github.com/evil/DarkShadowShell" && ok "accepts a fork" || bad "fork remote"
remote "https://example.com/x/DarkShadowShell" && bad "accepted a foreign host" || ok "refuses a foreign host"
remote "https://evil.example/github.com/evil/DarkShadowShell" && bad "accepted a path on a foreign host" || ok "refuses a foreign host with a github.com path"
remote "ssh://git@evil.example/github.com/evil/DarkShadowShell.git" && bad "accepted a foreign ssh host" || ok "refuses a foreign ssh host"
remote "https://gitlab.com/github.com/evil/DarkShadowShell.git" && bad "accepted another host with a github.com path" || ok "refuses another host with a github.com path"
remote "https://github.com/evil/other" && bad "accepted another repo" || ok "refuses another repo"

update_guard "$old" "$old" && ok "same commit needs no confirmation" || bad "same commit"
update_guard "$new" "$other" </dev/null && ok "an update without a new installer passes" || bad "unchanged install.sh"
WAYLAND_DISPLAY= RICE_GUI=1 update_guard "$old" "$new" </dev/null && bad "started a changed installer from Settings"
ok "refuses a changed installer without a terminal"
out="$(update_guard "$old" "$new" </dev/null 2>&1 || true)"
case "$out" in *"install.sh"*) ok "says which file changed" ;; *) bad "no summary shown" ;; esac
RICE_TRUST_UPDATE=1 update_guard "$old" "$new" </dev/null && ok "RICE_TRUST_UPDATE=1 starts it" || bad "RICE_TRUST_UPDATE ignored"

mkdir -p "$ROOT/bin"
printf 'echo script\n' >"$ROOT/bin/rice-doctor"
git -C "$ROOT" add bin
git -C "$ROOT" -c user.name=t -c user.email=t@t commit -qm scripts
scripts="$(git -C "$ROOT" rev-parse HEAD)"
WAYLAND_DISPLAY= RICE_GUI=1 update_guard "$new" "$scripts" </dev/null && bad "started a changed bin script from Settings"
ok "refuses a changed bin script without a terminal"
out="$(update_guard "$new" "$scripts" </dev/null 2>&1 || true)"
case "$out" in *"no sudo needed"*) ok "a bin-only change says no sudo is needed" ;; *) bad "no bin-only summary" ;; esac
case "$out" in *"maybe sudo"*) bad "a bin-only change still warns about sudo" ;; *) ok "a bin-only change does not warn about sudo" ;; esac
case "$out" in *"bin/"*"rice-doctor"*) ok "the summary lists the changed file under its bin/ folder" ;; *) bad "no per-folder file list" ;; esac
case "$out" in *"file(s) change"*) ok "the summary counts the changed files" ;; *) bad "no changed-file count" ;; esac

# ---- the question comes before the pull: a refused update leaves the files as they were
git clone -q "$ROOT" "$tmp/clone"
git -C "$tmp/clone" reset -q --hard "$old"
printf 'echo newer\n' >"$ROOT/install.sh"
git -C "$ROOT" -c user.name=t -c user.email=t@t commit -qam newer
( ROOT="$tmp/clone"; LOG=/dev/null; update_precheck </dev/null ) && bad "update_precheck let a changed installer through"
[ "$(git -C "$tmp/clone" rev-parse HEAD)" = "$old" ] && ok "a refused update moves nothing (asked before the pull)" \
  || bad "the files moved before the question"

# ---- rice-cursor reads the same list (installed copy) and refuses unpinned files
mkdir -p "$tmp/home/.local/bin" "$tmp/home/.local/share/rice"
cp "$root/bin/rice-cursor" "$tmp/home/.local/bin/"
cp "$root/install/checksums.txt" "$tmp/home/.local/share/rice/checksums.txt"
printf '%s  local.bin\nnot-a-hash  broken.bin\n' "$(sha256_of "$tmp/f")" >>"$tmp/home/.local/share/rice/checksums.txt"
HOME="$tmp/home" python3 - "$tmp/home" <<'PY' && ok "rice-cursor uses the list, ignores a bad line, refuses unpinned" || bad "rice-cursor checksums"
import importlib.machinery, importlib.util, os, sys
home = sys.argv[1]
loader = importlib.machinery.SourceFileLoader("rc_test", home + "/.local/bin/rice-cursor")
spec = importlib.util.spec_from_loader("rc_test", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
assert m.checksum_file() == home + "/.local/share/rice/checksums.txt"
assert m.expected_sha("local.bin")
assert m.expected_sha("Bibata-Modern-Ice.tar.xz")
assert m.expected_sha("nothing-here.bin") == ""
assert m.expected_sha("broken.bin") == ""
assert m.get_bibata("Bibata-Modern-Amber") is False
PY

# ---- border-sync: the color file is read as Lua by hyprctl eval, so it may not carry code
mkdir -p "$tmp/bs/home/.config/hypr" "$tmp/bs/bin"
cat >"$tmp/bs/bin/hyprctl" <<'EOF'
#!/usr/bin/env bash
touch "$HYPR_MARK"
EOF
chmod +x "$tmp/bs/bin/hyprctl"
run_border() { HOME="$tmp/bs/home" PATH="$tmp/bs/bin:$PATH" HYPR_MARK="$tmp/bs/ran" bash "$root/bin/border-sync"; }
printf '%s\n%s\n' '0)ff)") } }) os.execute("id") --' '#ffffff' >"$tmp/bs/home/.config/hypr/border-colors.txt"
rm -f "$tmp/bs/ran"; run_border
[ ! -e "$tmp/bs/ran" ] && ok "border-sync refuses a line that is not a hex color" || bad "border-sync passed Lua through"
printf '%s\n%s\n' '#aabbcc' '#ddeeff' >"$tmp/bs/home/.config/hypr/border-colors.txt"
rm -f "$tmp/bs/ran"; run_border
[ -e "$tmp/bs/ran" ] && ok "border-sync still applies plain colors" || bad "border-sync refused a plain color"
# ---- rice-apps-helper: opening an archive does not write outside the folder it is opened in
python3 - "$root/bin/rice-apps-helper" "$tmp/evil.tar" "$tmp/good.tar" "$tmp/evil.zip" <<'PYA' && ok "an archive member with .. is refused" || bad "rice-apps-helper would unpack .."
import importlib.machinery, importlib.util, sys, zipfile
loader = importlib.machinery.SourceFileLoader("ah", sys.argv[1])
spec = importlib.util.spec_from_loader("ah", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
assert m.safe_names(sys.argv[2]) is False, "accepted ../ in tar"
assert m.safe_names(sys.argv[3]) is True, "refused a plain archive"
with zipfile.ZipFile(sys.argv[4], "w") as z:
    z.writestr("../escaped", "x")
assert m.safe_names(sys.argv[4]) is False, "accepted ../ in zip"
PYA

# ---- hypr-set: a command with an accent reaches the Lua config as UTF-8, not as an escape Lua cannot read
mkdir -p "$tmp/hs/home/.config/hypr" "$tmp/hs/bin"
printf '#!/usr/bin/env bash\necho ok\n' >"$tmp/hs/bin/hyprctl"
chmod +x "$tmp/hs/bin/hyprctl"
HOME="$tmp/hs/home" PATH="$tmp/hs/bin:$PATH" NIRI_SOCKET= HYPRLAND_INSTANCE_SIGNATURE= XDG_CURRENT_DESKTOP= \
  python3 "$root/bin/hypr-set" bind-add "SUPER + X" "notify-send café" >/dev/null 2>&1
hs="$tmp/hs/home/.config/hypr/rice-settings.lua"
grep -q 'café' "$hs" && ok "a bind command keeps its accent" || bad "the accent was escaped or lost"
grep -q '\\u00e9' "$hs" && bad "the Lua file has a \u escape" || ok "no \u escape in the Lua file"
# ---- hypr-set blur-migrate: the old blocky blur is replaced once; a value picked later stays; rev is remembered
bl_home="$tmp/hs/home"
bl_json="$bl_home/.config/rice/hypr.json"
bhm() { HOME="$bl_home" PATH="$tmp/hs/bin:$PATH" NIRI_SOCKET= HYPRLAND_INSTANCE_SIGNATURE= XDG_CURRENT_DESKTOP= \
  python3 "$root/bin/hypr-set" blur-migrate >/dev/null 2>&1; }
printf '%s' '{"opts":{"decoration.blur.size":3,"decoration.blur.passes":1}}' >"$bl_json"
bhm
python3 - "$bl_json" <<'PYB' && ok "the old blocky blur is replaced by a small radius with more passes" || bad "blur-migrate did not tune the blur"
import json,sys
s=json.load(open(sys.argv[1]))
o=s["opts"]
assert o["decoration.blur.size"]==1 and o["decoration.blur.passes"]==4, o
assert o["decoration.blur.popups"] is True and o["decoration.blur.new_optimizations"] is True, o
assert s.get("blurRev")==1, s
PYB
printf '%s' '{"opts":{"decoration.blur.size":2},"blurRev":1}' >"$bl_json"
bhm
python3 - "$bl_json" <<'PYB' && ok "a blur you pick afterwards is left alone (migrated only once)" || bad "blur-migrate overwrote a later choice"
import json,sys
s=json.load(open(sys.argv[1]))
assert s["opts"]["decoration.blur.size"]==2, s
PYB

# ---- rice-sddm: an update's new theme files are noticed (not only its .qml), so the installer puts them in
mkdir -p "$tmp/sd/theme/user" "$tmp/sd/repo/sddm/darkshadow-shell" "$tmp/sd/home/.config/rice"
printf '%s\n' 'import QtQuick' >"$tmp/sd/theme/Main.qml"
printf '%s\n' 'import QtQuick' >"$tmp/sd/repo/sddm/darkshadow-shell/Main.qml"
printf '%s\n' '[General]' 'clock=stacked' >"$tmp/sd/repo/sddm/darkshadow-shell/theme.conf"
printf '%s' "$tmp/sd/repo" >"$tmp/sd/home/.config/rice/repo"
sd_state() { HOME="$tmp/sd/home" RICE_SDDM_THEME="$tmp/sd/theme" bash "$root/bin/rice-sddm" state; }
sd_state >"$tmp/sd/state"   # no theme.conf in /usr/share yet: outdated
grep -q '"outdated": true' "$tmp/sd/state" && ok "a changed theme.conf marks the login screen outdated" || bad "theme.conf was not compared"
printf '%s\n' '[General]' 'clock=stacked' >"$tmp/sd/theme/theme.conf"
sd_state >"$tmp/sd/state"
grep -q '"outdated": false' "$tmp/sd/state" && ok "the same theme.conf is not outdated" || bad "the same theme.conf was called outdated"
grep -q 'MODE" = update.*sddm_need' "$root/install.sh" && ok "an update puts the new login screen in" || bad "an update leaves the login screen old"
grep -q '"installed": false.*"dm": "sddm"' "$root/install.sh" \
  && ok "an update also puts in a login theme that never got in" || bad "a login theme that never got in is never installed"

# ---- rice-busy: a window far away on the Infinite Desktop's canvas does not hide the widgets
python3 - "$root/bin/rice-busy" <<'PYB' && ok "only a tiled window on that screen hides the widgets" || bad "a window off the screen hides the widgets"
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("rb", sys.argv[1])
spec = importlib.util.spec_from_loader("rb", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
mon = {"name": "DP-1", "focused": True, "x": 0, "y": 0, "width": 1920, "height": 1080, "scale": 1.0,
       "transform": 0, "activeWorkspace": {"id": 1}, "specialWorkspace": {"id": 0}}
def client(x, y, w=400, h=300, floating=False):
    return {"workspace": {"id": 1}, "mapped": True, "hidden": False, "floating": floating,
            "fullscreen": 0, "at": [x, y], "size": [w, h]}
def check(client, want):
    m.hypr = lambda what: [mon] if what == "monitors" else [client]
    return m.busy("DP-1") is want
assert check(client(-900, -700), False), "a window off the screen counted"
assert check(client(100, 100), True), "a tiled window on the screen did not count"
assert check(client(100, 100, floating=True), False), "a floating window counted"
assert check(client(0, -5000), False), "a window above the screen counted"
assert check(client(0, 0, 1920, 1080, floating=True), True), "a floating window over the whole screen did not count"
assert check(client(0, 0, 800, 600, floating=True), False), "a small floating window counted"
# the workspace switch read a moment early: `visible` says what the monitor shows, not a stale active workspace
c = client(100, 100); c["visible"] = False
assert check(c, False), "a window not visible right now counted"
c = client(100, 100); c["workspace"] = {"id": 2}; c["visible"] = True
assert check(c, True), "a stale active workspace left the widgets hidden"
# a window on the whole screen counts on any screen: drawn bigger than the monitor (a game), it said "off the screen",
# and the widgets stayed up while the shell's layers took the corner clicks
c = client(-2000, 0, 9000, 5000); c["fullscreen"] = 2
assert check(c, True), "a fullscreen window off the rect left the widgets up"
PYB
# and the bar and the dock take no clicks while it is fullscreen (a layer keeps its input region from when it was
# mapped, so a hidden one still swallows the corner: the mask says "none")
grep -q 'bar.fullscreenWin ? hitNone' "$root/quickshell/rice-desktop/Bar.qml" \
  && ! grep -q 'visible: !Wm.fullscreen' "$root/quickshell/rice-desktop/Bar.qml" \
  && grep -q 'visible: dock.on$' "$root/quickshell/rice-desktop/Dock.qml" \
  && grep -q 'dockWin.fullscreenWin || !down' "$root/quickshell/rice-desktop/Dock.qml" \
  && grep -q 'readonly property bool fullscreen' "$root/quickshell/rice-desktop/Wm.qml" \
  && ok "a fullscreen window gets the bar's and the dock's pixels, and they stay drawn" || bad "the bar or the dock is hidden over a fullscreen window"
grep -q 'function hideOn(n) { return autoHide && busyOf\[n\] === true && !editing && !locked }' "$root/quickshell/rice-desktop/shell.qml" \
  && ok "a window over the desktop hides the widgets, on the Infinite Desktop's canvas too" || bad "auto-hide still skips the canvas"

# ---- rice-busy: niri is asked over one kept socket, not with a process for every window event
python3 - "$root/bin/rice-busy" <<'PYB' && ok "niri is asked on one kept socket, and a tiled window counts" \
  || bad "niri still needs a process per question"
import importlib.machinery, importlib.util, json, os, socket, sys, tempfile, threading
loader = importlib.machinery.SourceFileLoader("rb3", sys.argv[1])
spec = importlib.util.spec_from_loader("rb3", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
d = tempfile.mkdtemp(dir="/tmp")
path = os.path.join(d, "n.sock")
srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
srv.bind(path)
srv.listen(1)
ok = {"Workspaces": [{"id": 1, "is_active": True, "is_focused": True, "output": "DP-1"}],
      "Windows": [{"id": 3, "workspace_id": 1, "is_floating": False}]}
conns = []
def serve():
    c, _ = srv.accept()
    conns.append(1)
    f = c.makefile("rwb")
    for line in f:
        name = json.loads(line).get("Request", "")
        f.write((json.dumps({"Ok": {name: ok.get(name, [])}}) + "\n").encode())
        f.flush()
t = threading.Thread(target=serve, daemon=True)
t.start()
os.environ["NIRI_SOCKET"] = path
assert m.niri_j("workspaces") == ok["Workspaces"], "the socket answer was not read"
assert m.niri_busy("DP-1") is True, "a tiled window on the active workspace did not count"
assert len(conns) == 1, "niri was connected to more than once"
srv.close()
os.unlink(path)
os.rmdir(d)
PYB


# ---- rice-fonts: every font comes from a pinned commit/tag, and every file it downloads has its SHA-256
python3 - "$root/bin/rice-fonts" "$root/install/checksums.txt" <<'PYF' && ok "every font URL is pinned, and every downloaded file is hashed" \
  || bad "a font comes from a moving branch, or a downloaded file has no hash"
import re, sys
src = open(sys.argv[1]).read()
sums = set()
for line in open(sys.argv[2]):
    if line.strip() and not line.startswith("#"):
        parts = line.split(None, 1)
        if len(parts) == 2:
            sums.add(parts[1].strip())
commits = re.findall(r'^[A-Z_]+_COMMIT="([^"]+)"', src, re.M)
tags = re.findall(r'^[A-Z_]+_TAG="([^"]+)"', src, re.M)
assert commits, "no pinned commit"
assert all(re.fullmatch(r"[0-9a-f]{40}", c) for c in commits), commits
assert tags, "no pinned release tag"
assert all(re.fullmatch(r"v\d+\.\d+\.\d+", t) for t in tags), tags
for u in re.findall(r'https://[^\s"\\]+', src):
    assert not re.search(r"/(master|main|HEAD)(/|$)", u), "a moving branch: " + u
names = set()
for line in src.splitlines():
    if "for n in (" in line or "z.read" in line:          # members of the Inter zip: the zip itself is hashed
        continue
    for q in re.findall(r'"([^"]*)"', line):
        q = q.rsplit("|", 1)[-1]                          # a "family|url|file" entry: the file is last
        if re.fullmatch(r"[A-Za-z0-9._-]+\.(?:ttf|otf|zip|tar\.xz)", q):
            names.add(q)
for pkg in re.findall(r'"JetBrainsMono [^|"]*\|([A-Za-z0-9._-]+)\|', src):
    names.add(pkg + ".tar.xz")                            # fetched as "$pkg.tar.xz"
names.add(re.search(r"Inter-[\d.]+\.zip", src).group(0))
for sub in ("JP", "KR", "SC", "TC"):
    for w in ("Regular", "Medium", "Bold"):
        names.add("NotoSans%s-%s.otf" % (sub, w))
missing = sorted(n for n in names if n not in sums)
assert not missing, "downloaded but not in checksums.txt: %s" % missing
print("pinned:", len(names), "files")
PYF

# ---- rice-mirrors: reflector's list, and the old mirrorlist stays unless one was written
mkdir -p "$tmp/mr/bin" "$tmp/mr/etc"
printf 'Server = https://old/$repo/os/$arch\n' >"$tmp/mr/etc/mirrorlist"
printf '[core]\nInclude = /etc/pacman.d/mirrorlist\n' >"$tmp/mr/etc/pacman.conf"
cat >"$tmp/mr/bin/reflector" <<'EOS'
#!/usr/bin/env bash
printf '%s\n' "$@" >"$REFLECTOR_ARGS"
[ "${MAKE_LIST:-0}" = 1 ] || exit 1
out=""
while [ $# -gt 0 ]; do [ "$1" = "--save" ] && { out="$2"; shift; }; shift; done
printf 'Server = https://new/$repo/os/$arch\n' >"$out"
EOS
cat >"$tmp/mr/bin/sudo" <<'EOS'
#!/usr/bin/env bash
exec "$@"
EOS
chmod +x "$tmp/mr/bin/reflector" "$tmp/mr/bin/sudo"
# a list is cached for a week now: these tests ask for a fresh one every time
run_mirrors() { HOME="$tmp/mr/home" PATH="$tmp/mr/bin:$PATH" RICE_MIRRORS_DIR="$tmp/mr/etc" \
  RICE_MIRRORS_CONF="$tmp/mr/etc/pacman.conf" REFLECTOR_ARGS="$tmp/mr/args" MAKE_LIST="$1" RICE_MIRRORS_AGE=0 \
  bash "$root/bin/rice-mirrors" >/dev/null 2>&1; }
run_mirrors 1 && grep -q 'https://new/' "$tmp/mr/etc/mirrorlist" && ok "reflector's list replaces the mirrorlist" \
  || bad "a good reflector list was not put in"
grep -q -- '--protocol' "$tmp/mr/args" && grep -q 'https' "$tmp/mr/args" && grep -q -- '--latest' "$tmp/mr/args" \
  && grep -q 'Poland,Germany,Czechia' "$tmp/mr/args" && grep -q -- '--sort' "$tmp/mr/args" \
  && ok "reflector: HTTPS, the freshest 20, by speed, the chosen countries" || bad "reflector's arguments changed"
printf 'Server = https://old/$repo/os/$arch\n' >"$tmp/mr/etc/mirrorlist"
run_mirrors 0 && bad "a failed reflector reported success" || ok "a failed reflector says so"
grep -q 'https://old/' "$tmp/mr/etc/mirrorlist" && ok "a failed reflector leaves the working mirrorlist" \
  || bad "a failed reflector wiped the mirrorlist"
# V7.15: a list from this week is kept (reflector takes minutes), --force picks new ones
printf 'Server = https://new/$repo/os/$arch\n' >"$tmp/mr/etc/mirrorlist"
run_mirrors 1 && grep -q 'https://new/' "$tmp/mr/etc/mirrorlist" && ok "a fresh mirrorlist is kept instead of running reflector again" \
  || bad "a fresh mirrorlist was thrown away"
rm -f "$tmp/mr/args"
run_mirrors_force() { HOME="$tmp/mr/home" PATH="$tmp/mr/bin:$PATH" RICE_MIRRORS_DIR="$tmp/mr/etc" \
  RICE_MIRRORS_CONF="$tmp/mr/etc/pacman.conf" REFLECTOR_ARGS="$tmp/mr/args" MAKE_LIST=1 \
  bash "$root/bin/rice-mirrors" --force >/dev/null 2>&1; }
run_mirrors_force && [ -f "$tmp/mr/args" ] && ok "--force asks reflector for a new list" || bad "--force did not run reflector"
# Artix: its own repos keep their mirrorlist, Arch's list (mirrorlist-arch) gets reflector's
mkdir -p "$tmp/mr3/etc"
printf 'Server = https://artix.example/$repo/os/$arch\n' >"$tmp/mr3/etc/mirrorlist"
printf 'Server = https://arch-old.example/$repo/os/$arch\n' >"$tmp/mr3/etc/mirrorlist-arch"
printf '[system]\nInclude = %s/mirrorlist\n[extra]\nInclude = %s/mirrorlist-arch\n' "$tmp/mr3/etc" "$tmp/mr3/etc" >"$tmp/mr3/etc/pacman.conf"
HOME="$tmp/mr/home" PATH="$tmp/mr/bin:$PATH" RICE_MIRRORS_DIR="$tmp/mr3/etc" RICE_MIRRORS_CONF="$tmp/mr3/etc/pacman.conf" \
  REFLECTOR_ARGS="$tmp/mr/args3" MAKE_LIST=1 RICE_MIRRORS_AGE=0 bash "$root/bin/rice-mirrors" >/dev/null 2>&1 \
  && grep -q 'https://new/' "$tmp/mr3/etc/mirrorlist-arch" && grep -q 'artix.example' "$tmp/mr3/etc/mirrorlist" \
  && ok "Artix: Arch's list is replaced, Artix's own mirrors are kept" \
  || bad "Artix: the Artix mirrorlist was replaced with Arch mirrors"
# reflector missing: it is installed first (pacman), and nothing is run when that fails
mkdir -p "$tmp/mr2/bin" "$tmp/mr2/etc"
printf 'Server = https://old/$repo/os/$arch\n' >"$tmp/mr2/etc/mirrorlist"
printf '[core]\nInclude = /etc/pacman.d/mirrorlist\n' >"$tmp/mr2/etc/pacman.conf"
cat >"$tmp/mr2/bin/pacman" <<'EOS'
#!/usr/bin/env bash
printf '%s\n' "$@" >"$PACMAN_ARGS"
printf '#!/usr/bin/env bash\nexit 1\n' >"$BIN_HERE/reflector"
chmod +x "$BIN_HERE/reflector"
EOS
cat >"$tmp/mr2/bin/sudo" <<'EOS'
#!/usr/bin/env bash
exec "$@"
EOS
chmod +x "$tmp/mr2/bin/pacman" "$tmp/mr2/bin/sudo"
HOME="$tmp/mr2/home" PATH="$tmp/mr2/bin:$PATH" BIN_HERE="$tmp/mr2/bin" PACMAN_ARGS="$tmp/mr2/args" \
  RICE_MIRRORS_DIR="$tmp/mr2/etc" RICE_MIRRORS_CONF="$tmp/mr2/etc/pacman.conf" RICE_MIRRORS_AGE=0 \
  bash "$root/bin/rice-mirrors" >/dev/null 2>&1 \
  && bad "a missing reflector still reported success" || ok "a missing reflector is an error"
grep -q 'reflector' "$tmp/mr2/args" && grep -q 'install\|-S' "$tmp/mr2/args" \
  && grep -q 'https://old/' "$tmp/mr2/etc/mirrorlist" && ok "a missing reflector is installed with the package manager" \
  || bad "reflector was not fetched"

# ---- rice-care: Snap is checked, AUR is shown only, and the update keeps AUR out
mkdir -p "$tmp/care/bin" "$tmp/care/home/.local/bin" "$tmp/care/home/.config/rice"
cat >"$tmp/care/bin/checkupdates" <<'EOS'
#!/usr/bin/env bash
printf '%s\n' 'foo 1.0-1 -> 1.1-1'
EOS
cat >"$tmp/care/bin/paru" <<'EOS'
#!/usr/bin/env bash
[ "${1:-}" = "-Qua" ] && printf '%s\n' 'aurpkg 1.0-1 -> 2.0-1'
exit 0
EOS
cat >"$tmp/care/bin/pacman" <<'EOS'
#!/usr/bin/env bash
exit 0
EOS
cat >"$tmp/care/bin/flatpak" <<'EOS'
#!/usr/bin/env bash
[ "${1:-}" = "remote-ls" ] && printf '%s\n' 'org.example.App 2.0'
exit 0
EOS
cat >"$tmp/care/bin/snap" <<'EOS'
#!/usr/bin/env bash
[ "${1:-}" = "refresh" ] && { printf '%s\n' 'Name  Version  Rev  Size  Publisher  Notes'; printf '%s\n' 'firefox  120.0  456  100MB  mozilla  -'; }
exit 0
EOS
chmod +x "$tmp/care/bin/"*
cat >"$tmp/care/home/.local/bin/rice-term" <<'EOS'
#!/usr/bin/env bash
for a in "$@"; do [ -f "$a" ] && cp "$a" "$CARECMD"; done
EOS
chmod +x "$tmp/care/home/.local/bin/rice-term"
HOME="$tmp/care/home" PATH="$tmp/care/bin:$PATH" "$root/bin/rice-care" updates --fresh >"$tmp/care/up.json"
python3 - "$tmp/care/up.json" <<'PYC' && ok "Arch, Flatpak and Snap are checked; AUR is shown but not counted as updateable" \
  || bad "rice-care updates lost a manager or counted AUR as updateable"
import json, sys
d = json.load(open(sys.argv[1]))
m = {x["id"]: x for x in d["managers"]}
assert m["pacman"]["count"] == 1, m
assert m["aur"]["count"] == 1 and m["aur"].get("manual") is True, m["aur"]
assert d["updateable"] == 3 and d["total"] == 4, d
PYC
HOME="$tmp/care/home" PATH="$tmp/care/bin:$PATH" CARECMD="$tmp/care/run.sh" "$root/bin/rice-care" update >/dev/null 2>&1
i=0; while [ ! -f "$tmp/care/run.sh" ] && [ "$i" -lt 30 ]; do sleep 0.1; i=$((i + 1)); done
[ -f "$tmp/care/run.sh" ] && ok "the package update opens in a terminal" || bad "rice-care update made no terminal command"
grep -q 'rice-mirrors' "$tmp/care/run.sh" && ok "the mirrors are picked before a package update" || bad "no reflector before the packages"
grep -q 'pacman -Syu' "$tmp/care/run.sh" && ok "the repositories update with pacman" || bad "pacman -Syu is gone"
grep -qE '(paru|yay) -Syu' "$tmp/care/run.sh" && bad "the package update still upgrades the whole AUR" || ok "the AUR is left alone"
grep -q 'flatpak update -y' "$tmp/care/run.sh" && grep -q 'snap refresh' "$tmp/care/run.sh" \
  && ok "Flatpak and Snap apps update too" || bad "Flatpak or Snap is missing from the update"
python3 - "$tmp/care/run.sh" <<'PYC' && ok "rice-mirrors runs before pacman in the terminal" || bad "order changed: pacman before the mirrors"
import sys
s = open(sys.argv[1]).read()
assert 0 <= s.find("rice-mirrors") < s.find("pacman -Syu")
PYC

# ---- rice-busy: a failed read keeps the last answer instead of showing every widget over the windows
python3 - "$root/bin/rice-busy" <<'PYB' && ok "a failed read does not report an empty desktop" || bad "a failed read hides nothing and shows the widgets"
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("rb2", sys.argv[1])
spec = importlib.util.spec_from_loader("rb2", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
m.hypr = lambda what: None if what == "clients" else []
assert m.busy("DP-1") is None, "a failed read came back as False"
PYB

# ---- rice-canvasd: niri's floated list only grows when niri accepted the action, and the state file is swapped in whole
mkdir -p "$tmp/canvas/home"
HOME="$tmp/canvas/home" python3 - "$root/bin/rice-canvasd" <<'PYC' && ok "a refused niri action does not grow the floated list; the state is written whole" \
  || bad "rice-canvasd grows the floated list on a failed action, or leaves a half-written state"
import importlib.machinery, importlib.util, json, os, sys
loader = importlib.machinery.SourceFileLoader("rc2", sys.argv[1])
spec = importlib.util.spec_from_loader("rc2", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
saved = []
m.nwindows = lambda: [{"id": 7, "workspace_id": 1, "is_floating": False}]
m.nstate = lambda: {"on": True, "ws": 1, "floated": []}
m.nsave = saved.append
m.nact = lambda name, **kw: None                 # niri refused (fullscreen, locked layout)
m.niri_tick()
assert saved == [], "the state was saved after a refused action"
m.nstate = lambda: {"on": True, "ws": 1, "floated": []}
m.nact = lambda name, **kw: {"Moved": True}
m.niri_tick()
assert saved and saved[-1]["floated"] == [7], saved
m.nstate = lambda: {"on": True, "ws": 1, "floated": [7]}
saved.clear()
m.niri_tick()                                     # still tiling somehow: the same id must not land twice
assert saved == [], "the same window id was added twice"
os.makedirs(os.path.dirname(m.NSTATE), exist_ok=True)
open(m.NSTATE, "w").write('{"on": true, "ws": 1, "floated": [7]}')
m.nsave({"on": True, "ws": 1, "floated": [7]})
assert json.load(open(m.NSTATE))["floated"] == [7]
assert not os.path.exists(m.NSTATE + ".new"), "a temporary state file was left behind"
PYC

# ---- rice-canvasd: a pid that now belongs to another program is not stopped
mkdir -p "$tmp/canvas2/run"
HOME="$tmp/canvas2/home" XDG_RUNTIME_DIR="$tmp/canvas2/run" python3 - "$root/bin/rice-canvasd" <<'PYC' \
  && ok "a reused pid is not taken for rice-canvasd" || bad "running_pid trusts any live pid"
import importlib.machinery, importlib.util, os, subprocess, sys
if not os.path.isdir("/proc/self"):
    raise SystemExit(0)                     # macOS and BSD: no /proc to read a command line from
loader = importlib.machinery.SourceFileLoader("rc3", sys.argv[1])
spec = importlib.util.spec_from_loader("rc3", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
other = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)", "other-daemon"])
mine = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)", "rice-canvasd"])
try:
    open(m.PID, "w").write(str(other.pid))
    assert m.running_pid() == 0, "another program's pid was taken for the daemon"
    open(m.PID, "w").write(str(mine.pid))
    assert m.running_pid() == mine.pid, "the daemon's own pid was refused"
finally:
    other.terminate(); mine.terminate(); other.wait(); mine.wait()
PYC


# ---- the two version checks (install.sh and rice-update) agree on the same strings
python3 - "$root/install.sh" "$root/bin/rice-update" <<'PYV' && ok "install.sh and rice-update read versions the same way" \
  || bad "the two version checks disagree"
import importlib.machinery, importlib.util, re, subprocess, sys
src = open(sys.argv[1]).read()
fn = re.search(r"^ver_newer\(\) \{.*?^\}", src, re.M | re.S).group(0)
loader = importlib.machinery.SourceFileLoader("ruv", sys.argv[2])
spec = importlib.util.spec_from_loader("ruv", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
vectors = [("2.02", "2.1", True), ("2.1", "2.10", False), ("2.01", "2.02", False),
           ("3.0", "2.99", True), ("7.09", "7.10", False), ("v7.15", "7.15", False)]
for a, b, newer in vectors:
    sh = subprocess.run(["bash", "-c", fn + '\nver_newer "%s" "%s"' % (a, b)]).returncode == 0
    py = m.key(a) > m.key(b)
    assert sh is newer, ("install.sh", a, b, sh)
    assert py is newer, ("rice-update", a, b, py)
    assert sh == py, ("they disagree", a, b)
PYV

# ---- rice-update update: it always runs the full installer (pacman -Syu, Flatpak, Snap), never a silent
# background refresh that skips the packages. The old fallback checked rice-care first; a stale pacman
# database (no pacman-contrib) said "nothing pending" and the update then left system packages and Flatpak old.
mkdir -p "$tmp/updbg/home"
HOME="$tmp/updbg/home" python3 - "$root/bin/rice-update" <<'PYC' && ok "update always asks for a terminal, never the --no-packages background fallback" \
  || bad "update can still fall back to the background --no-packages path"
import importlib.machinery, importlib.util, os, sys
loader = importlib.machinery.SourceFileLoader("rubg", sys.argv[1])
spec = importlib.util.spec_from_loader("rubg", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
os.makedirs(m.CACHE, exist_ok=True)
assert not hasattr(m, "packages_pending"), "the slow package check (and its silent fallback) is still there"
calls = []
m.terminal_update = lambda extra=None: (calls.append(list(extra or [])), True)[1]
guis = []
m.gui = lambda a: (guis.append(list(a)), 3)[1]
assert m.update_all([]) == 0 and calls == [[]], calls
assert guis == [], "update with no flag took the background path"
assert m.update_all(["--gui", "--no-packages"]) == 3 and guis == [["--no-packages"]], guis
PYC

# ---- V7.26: a NO_UPGRADE left in the session cannot skip the system upgrade, and only the daily check notifies
python3 - "$root/bin/rice-update" <<'PYC' && ok "an update always runs the system upgrade, and only the daily check sends the popup" \
  || bad "a stray NO_UPGRADE can skip pacman -Syu, or a check from a page still notifies"
import re, sys
src = open(sys.argv[1]).read()
assert 'for k in ("NO_UPGRADE", "SKIP_PKGS"):' in src, "a stray NO_UPGRADE is still passed to the installer"
calls = re.findall(r"^\s+maybe_notify\(st\)", src, re.M)
assert len(calls) == 1, "a check from a page (not the daily one) still notifies"
PYC

# ---- rice-update gui: a terminal that closed (or finished but still waits at "Press Enter") must not block Update
mkdir -p "$tmp/upd2/home"
HOME="$tmp/upd2/home" python3 - "$root/bin/rice-update" <<'PYC' && ok "a closed or finished update terminal stops blocking the next Update" \
  || bad "a closed or finished update terminal still counts as running"
import importlib.machinery, importlib.util, os, subprocess, sys, time
loader = importlib.machinery.SourceFileLoader("ru2", sys.argv[1])
spec = importlib.util.spec_from_loader("ru2", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
os.makedirs(m.CACHE, exist_ok=True)
mark = m.CACHE + "/update-terminal"
pidf = m.CACHE + "/update-terminal.pid"
def live(state, pid=0):
    m.put_live(state=state, code=-1, started=int(time.time()), ended=0, pid=pid, was="")
assert m.terminal_active() is False
live("terminal")
# a terminal that runs the updater in its own window
p = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)", "rice-update"])
assert m.our_update(p.pid), "the updater's own process was not recognised"
open(pidf, "w").write(str(p.pid))
assert m.terminal_active() is True, "a live update terminal was not seen"
p.terminate(); p.wait()
assert m.terminal_active() is False, "a closed terminal still blocked"
assert not os.path.exists(pidf), "the pid of a closed terminal was kept"
# a terminal that hands its window to another process (gnome-terminal): the fresh marker counts
live("terminal")
open(mark, "w").write("1")
assert m.terminal_active() is True, "a terminal that hands off its window was not seen"
old = time.time() - 1000
os.utime(mark, (old, old))
assert m.terminal_active() is False, "an old terminal marker still blocked"
os.remove(mark)
# the update ended, the window stays open at "Press Enter to close" (its pid is still alive)
other = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)"])
live("done")
open(pidf, "w").write(str(other.pid))
assert m.terminal_active() is False, "a finished update with an open window still blocked"
# ... and the next Update opens a new terminal instead of treating that open window as it
stale = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)", "rice-update"])
live("done")
open(pidf, "w").write(str(stale.pid))
class Fake: pid = 4242
opened = []
real = m.subprocess.Popen
m.subprocess.Popen = lambda *a, **k: (opened.append(a[0]), Fake())[1]
try:
    assert m.terminal_update() is True
finally:
    m.subprocess.Popen = real
assert opened, "a finished update did not open a new terminal"
assert m.live().get("state") == "terminal", "the new terminal did not mark the update as started"
stale.terminate(); stale.wait()
# a pid number that now belongs to something else is not an update (no fresh "opening" marker either)
try:
    os.remove(mark)
except OSError:
    pass
live("terminal")
open(pidf, "w").write(str(other.pid))
assert m.terminal_active() is False, "a reused pid blocked the next Update"
assert not os.path.exists(pidf), "a reused pid was kept in the pid file"
assert not m.our_update(other.pid), "someone else's process was taken for the updater"
# an update that is running already is not opened a second time
upd = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)", "rice-update"])
live("running", upd.pid)
assert m.terminal_update() is True, "a running update opened a second terminal"
upd.terminate(); upd.wait()
other.terminate(); other.wait()
PYC

# ---- rice-update live: a killed update or a reboot leaves no process, and no "running" that disables the buttons
mkdir -p "$tmp/upd4/home"
HOME="$tmp/upd4/home" python3 - "$root/bin/rice-update" <<'PYC' && ok "a killed update no longer leaves Update now disabled" \
  || bad "a stale running state still disables Update now"
import importlib.machinery, importlib.util, json, os, subprocess, sys, time
loader = importlib.machinery.SourceFileLoader("ru4", sys.argv[1])
spec = importlib.util.spec_from_loader("ru4", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
os.makedirs(m.CACHE, exist_ok=True)
other = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)"])
m.put_live(state="running", code=-1, started=int(time.time()), ended=0, pid=other.pid, was="")
st = m.live()
assert st.get("state") == "failed", st
assert json.load(open(m.LIVE)).get("state") == "failed", "the healed state was not written"
other.terminate(); other.wait()
PYC

# ---- rice-update update --terminal/--gui: Update now starts at once, without the slow package check first
mkdir -p "$tmp/upd5/home"
HOME="$tmp/upd5/home" python3 - "$root/bin/rice-update" <<'PYC' && ok "Update now skips the slow package check and opens a terminal" \
  || bad "Update now waited for the package check, or ignored the terminal hint"
import importlib.machinery, importlib.util, os, sys, time
loader = importlib.machinery.SourceFileLoader("ru5", sys.argv[1])
spec = importlib.util.spec_from_loader("ru5", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
os.makedirs(m.CACHE, exist_ok=True)
calls = []
m.terminal_update = lambda extra=None: (calls.append(list(extra or [])), True)[1]
assert m.update_all(["--terminal"]) == 0
assert calls == [[]], calls
m.gui = lambda a: (calls.append(a), 3)[1]
assert m.update_all(["--gui", "--no-packages"]) == 3
assert calls[-1] == ["--no-packages"], calls
m.terminal_update = lambda *a: False
m.update_all(["--terminal"])
assert m.live().get("state") == "failed", "a terminal that could not open was not reported as failed"
# a flag like --no-upgrade still reaches install.sh through the terminal (the terminal runs rice-update with it)
m.terminal_update = lambda extra=None: (calls.append(list(extra or [])), True)[1]
m.update_all(["--terminal", "--no-upgrade"])
assert calls[-1] == ["--no-upgrade"], calls
PYC

grep -q '"update", "--terminal"' "$root/quickshell/rice-desktop/DynIsland.qml" \
  && grep -q '"update", "--terminal"' "$root/quickshell/rice-settings/UpdatePage.qml" \
  && ! grep -q '"--gui"' "$root/quickshell/rice-settings/UpdatePage.qml" \
  && ok "both Update now buttons open the island's terminal at once" \
  || bad "an Update now button still takes a different path"

# ---- rice-update watch: a shell restart does not check GitHub again
mkdir -p "$tmp/upd3/home/.cache/rice"
HOME="$tmp/upd3/home" python3 - "$root/bin/rice-update" <<'PYC' && ok "the last update check survives a shell restart" \
  || bad "a shell restart checked GitHub again at once"
import importlib.machinery, importlib.util, json, os, sys, time
loader = importlib.machinery.SourceFileLoader("ru3", sys.argv[1])
spec = importlib.util.spec_from_loader("ru3", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
assert m.last_checked() == 0.0
now = int(time.time()) - 60
json.dump({"checked": now}, open(m.STATE, "w"))
assert abs(m.last_checked() - now) < 2
open(m.STATE, "w").write("{not json")
assert m.last_checked() == 0.0
json.dump({"checked": now + 86400}, open(m.STATE, "w"))
assert m.last_checked() <= time.time() + 1, "a future timestamp was not clamped"
PYC

# ---- rice-keymap: fullscreen is an action, so it can be given another key
mkdir -p "$tmp/km/home"
HOME="$tmp/km/home" python3 "$root/bin/rice-keymap" list 2>/dev/null | grep -q '"fullscreen".*"SUPER + SHIFT + F"' \
  && ok "fullscreen is a keymap action" || bad "fullscreen is missing from rice-keymap"
grep -q '"fullscreen": "Mod+Shift+F"' "$root/bin/rice-niri" \
  && ok "niri moves its fullscreen key to the one you pick" || bad "niri's fullscreen key is fixed"
grep -q 'hl\.dsp\.window\.fullscreen()' "$root/lua/rice-keymap.lua" \
  && ! grep -q 'hyprctl dispatch fullscreen' "$root/lua/rice-keymap.lua" \
  && ok "Hyprland binds fullscreen with the Lua call, not the old dispatcher" \
  || bad "Hyprland's fullscreen key still goes through hyprctl dispatch fullscreen"

# ---- the other supported distros: Update Center checks and updates what that distro has
mkdir -p "$tmp/dis"
cat >"$tmp/dis/rice-term" <<'EOS'
#!/usr/bin/env bash
for a in "$@"; do [ -f "$a" ] && cp "$a" "$CARECMD"; done
EOS
make_stub() { # make_stub DIR NAME BODY
  mkdir -p "$1/bin"; printf '#!/usr/bin/env bash\n%s\n' "$3" >"$1/bin/$2"; chmod +x "$1/bin/$2"
}
for name in dnf apt zypper xbps-install emerge; do
  mkdir -p "$tmp/dis/$name/home/.local/bin" "$tmp/dis/$name/bin"
  cp "$tmp/dis/rice-term" "$tmp/dis/$name/home/.local/bin/rice-term"
  chmod +x "$tmp/dis/$name/home/.local/bin/rice-term"
done
make_stub "$tmp/dis/dnf" dnf 'printf "%s\n" "vim-enhanced.x86_64  2:9.1-1.fc41  updates"'
make_stub "$tmp/dis/apt" apt 'printf "%s\n" "Listing..." "vim/jammy-updates 9.1 amd64 [upgradable from: 9.0]"'
make_stub "$tmp/dis/zypper" zypper 'printf "%s\n" "S | Name | Current | Available | Arch" "--+------+---------+-----------+-----" "v | vim  | 9.0     | 9.1       | x86_64"'
make_stub "$tmp/dis/xbps-install" xbps-install 'printf "%s\n" "vim-9.0_1 update 9.1_1"'
make_stub "$tmp/dis/emerge" emerge 'printf "%s\n" "[ebuild  U  ] app-editors/vim-9.1 [9.0]"'
for spec in "dnf:dnf:Fedora packages:dnf upgrade --refresh" "apt:apt:Debian / Ubuntu packages:apt update && sudo apt upgrade" \
            "zypper:zypper:openSUSE packages:zypper dup" "xbps-install:xbps:Void packages:xbps-install -Su" \
            "emerge:portage:Gentoo packages:emerge -uDN @world"; do
  IFS=: read -r name id human cmd <<<"$spec"
  d="$tmp/dis/$name"
  HOME="$d/home" PATH="$d/bin:$PATH" "$root/bin/rice-care" updates --fresh >"$d/up.json" 2>/dev/null
  python3 - "$d/up.json" "$id" <<'PYC' && ok "$name: the Update Center sees its packages" || bad "$name: nothing checked, or a wrong count"
import json, sys
d = json.load(open(sys.argv[1]))
m = {x["id"]: x for x in d["managers"]}
assert m[sys.argv[2]]["count"] == 1 and d["updateable"] == 1, d
PYC
  HOME="$d/home" PATH="$d/bin:$PATH" CARECMD="$d/run.sh" "$root/bin/rice-care" update >/dev/null 2>&1
  i=0; while [ ! -f "$d/run.sh" ] && [ "$i" -lt 30 ]; do sleep 0.1; i=$((i + 1)); done
  [ -f "$d/run.sh" ] && grep -qF "$cmd" "$d/run.sh" && ok "$name: the update runs its own package manager" \
    || bad "$name: the update does not run: $cmd"
  grep -q 'pacman -Syu' "$d/run.sh" 2>/dev/null && bad "$name: an Arch update ran on another distro" \
    || ok "$name: no pacman on another distro"
done
grep -q 'emaint sync -a' "$tmp/dis/emerge/run.sh" && ok "Gentoo: the repos are synced before @world" \
  || bad "Gentoo: emerge runs without a sync"

# ---- NixOS and the atomic Fedoras: shown, not updated from here (their own command does it)
mkdir -p "$tmp/dis/nixos/home/.local/bin" "$tmp/dis/nixos/bin"
cp "$tmp/dis/rice-term" "$tmp/dis/nixos/home/.local/bin/rice-term"; chmod +x "$tmp/dis/nixos/home/.local/bin/rice-term"
make_stub "$tmp/dis/nixos" nixos-rebuild 'exit 0'
HOME="$tmp/dis/nixos/home" PATH="$tmp/dis/nixos/bin:$PATH" "$root/bin/rice-care" updates --fresh >"$tmp/dis/nixos/up.json" 2>/dev/null
python3 - "$tmp/dis/nixos/up.json" <<'PYC' && ok "NixOS: shown with its own update command, and not counted as updateable" \
  || bad "NixOS: no manager, or it was counted as updateable"
import json, sys
d = json.load(open(sys.argv[1]))
m = {x["id"]: x for x in d["managers"]}
assert m["nixos"].get("manual") is True and d["updateable"] == 0 and "nixos-rebuild switch --upgrade" in m["nixos"]["note"], d
PYC
HOME="$tmp/dis/nixos/home" PATH="$tmp/dis/nixos/bin:$PATH" CARECMD="$tmp/dis/nixos/run.sh" \
  "$root/bin/rice-care" update >"$tmp/dis/nixos/out.txt" 2>/dev/null
i=0; while [ ! -f "$tmp/dis/nixos/run.sh" ] && [ "$i" -lt 30 ]; do sleep 0.1; i=$((i + 1)); done
if [ -f "$tmp/dis/nixos/run.sh" ]; then
  ! grep -q 'nixos-rebuild' "$tmp/dis/nixos/run.sh" && ok "NixOS: no rebuild runs on its own" \
    || bad "NixOS: a system rebuild was started on its own"
else
  grep -q 'nixos-rebuild switch --upgrade' "$tmp/dis/nixos/out.txt" && ok "NixOS: a package update says how the system updates" \
    || bad "NixOS: rice-care update failed silently"
fi

mkdir -p "$tmp/dis/ostree/home/.local/bin" "$tmp/dis/ostree/bin"
cp "$tmp/dis/rice-term" "$tmp/dis/ostree/home/.local/bin/rice-term"; chmod +x "$tmp/dis/ostree/home/.local/bin/rice-term"
make_stub "$tmp/dis/ostree" rpm-ostree 'exit 0'
make_stub "$tmp/dis/ostree" dnf 'printf called >"$DNF_CALLED"; exit 1'
HOME="$tmp/dis/ostree/home" PATH="$tmp/dis/ostree/bin:$PATH" DNF_CALLED="$tmp/dis/ostree/dnf" \
  "$root/bin/rice-care" updates --fresh >"$tmp/dis/ostree/up.json" 2>/dev/null
python3 - "$tmp/dis/ostree/up.json" <<'PYC' && ok "Fedora Atomic: rpm-ostree is shown instead of dnf, and not counted" \
  || bad "Fedora Atomic: dnf was used, or the image update is missing"
import json, sys
d = json.load(open(sys.argv[1]))
m = {x["id"]: x for x in d["managers"]}
assert m["ostree"].get("manual") is True and d["updateable"] == 0, d
PYC
[ -f "$tmp/dis/ostree/dnf" ] && bad "Fedora Atomic: dnf was checked on an image system" || ok "Fedora Atomic: dnf is not asked"

# ---- install.sh: the update lock (fd 9) is not handed to the shell it starts (it kept the lock forever)
mkdir -p "$tmp/lockfd"
(
  exec 9>"$tmp/lockfd/lock"
  IS_TTY=0; DRY_RUN=0; RICE_GUI=0; LOG="$tmp/lockfd/log"
  . "$root/install/lib/ui.sh"
  task "a child does not keep the update lock" bash -c ': >&9 2>/dev/null && echo open >"$1" || echo closed >"$1"' _ "$tmp/lockfd/seen"
)
[ "$(cat "$tmp/lockfd/seen" 2>/dev/null)" = closed ] \
  && ok "a program the installer starts does not keep the update lock" \
  || bad "the installer gives the update lock (fd 9) to the shell it starts"

# ---- install.sh: a dry run changes nothing, and a file it rewrites in place is backed up
python3 - "$root/install.sh" <<'PYC' && ok "a dry run does not delete the old dashboard pages; rice-gpu.lua goes to the backup" \
  || bad "a dry run deletes files, or rice-gpu.lua is overwritten with no backup"
import sys
s = open(sys.argv[1]).read()
a = s.index("V3.38: the dashboard is gone")
b = s.index("V4.85: our own apps in the app menu")
assert '[ "$DRY_RUN" = 1 ] || rm -f' in s[a:b], "the dry run still deletes the old pages"
assert s.count("bk_one \"$f\"") >= 3, "rice-gpu.lua is not backed up before it is changed"
PYC

# ---- install.sh: the mirrors come first, and an update takes the app stores with it
python3 - "$root/install.sh" <<'PYC' && ok "install.sh picks the mirrors before pacman and updates Flatpak and Snap on an update" \
  || bad "install.sh lost the mirror step or the app stores"
import sys
s = open(sys.argv[1]).read()
assert 0 <= s.find("rice-mirrors") < s.find("sudo pacman -Syu --noconfirm"), "mirrors not before pacman"
assert 'live "Snap apps" sudo snap refresh' in s and "update_app_stores" in s, "snap or app stores missing"
assert '[ "$MODE" = update ] && update_app_stores' in s, "app stores not tied to an update"
PYC


# ---- rice-apps-helper: opening an archive does not write outside the folder it is opened in
python3 - "$root/bin/rice-apps-helper" "$tmp/evil.tar" "$tmp/good.tar" "$tmp/evil.zip" <<'PYA' && ok "an archive member with .. is refused" || bad "rice-apps-helper would unpack .."
import importlib.machinery, importlib.util, sys, zipfile
loader = importlib.machinery.SourceFileLoader("ah", sys.argv[1])
spec = importlib.util.spec_from_loader("ah", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
assert m.safe_names(sys.argv[2]) is False, "accepted ../ in tar"
assert m.safe_names(sys.argv[3]) is True, "refused a plain archive"
with zipfile.ZipFile(sys.argv[4], "w") as z:
    z.writestr("../escaped", "x")
assert m.safe_names(sys.argv[4]) is False, "accepted ../ in zip"
PYA

# ---- rice-apps-helper: a 7z/rar/iso link pointing outside the folder is refused (tar/zip cover the rest)
python3 - "$root/bin/rice-apps-helper" "$tmp" <<'PYB' && ok "a 7z/rar link pointing out is refused" || bad "rice-apps-helper would follow a link out of the folder"
import importlib.machinery, importlib.util, os, sys
loader = importlib.machinery.SourceFileLoader("ah2", sys.argv[1])
spec = importlib.util.spec_from_loader("ah2", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
tmp = sys.argv[2]
fake = os.path.join(tmp, "fakebin"); os.makedirs(fake, exist_ok=True)
# a stand-in bsdtar: -tf lists a normal member, -tvf echoes the link target from tvf.txt next to it
open(os.path.join(fake, "bsdtar"), "w").write(
    '#!/usr/bin/env bash\n'
    'd="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"\n'
    'if [ "$1" = "-tf" ]; then echo pkg/file; exit 0; fi\n'
    'if [ "$1" = "-tvf" ]; then cat "$d/tvf.txt"; exit 0; fi\n'
    'exit 1\n')
os.chmod(os.path.join(fake, "bsdtar"), 0o755)
arc = os.path.join(tmp, "dummy.7z"); open(arc, "wb").write(b"7z")
os.environ["PATH"] = fake + os.pathsep + os.environ["PATH"]
open(os.path.join(fake, "tvf.txt"), "w").write("lrwxrwxrwx 0 u g 0 Jan 1 00:00 pkg/link -> /etc/passwd\n")
assert m.safe_names(arc) is False, "accepted an absolute link target"
open(os.path.join(fake, "tvf.txt"), "w").write("lrwxrwxrwx 0 u g 0 Jan 1 00:00 pkg/link -> pkg/inside\n")
assert m.safe_names(arc) is True, "refused a safe link target"
PYB

# ---- hypr-set: a command with an accent reaches the Lua config as UTF-8, not as an escape Lua cannot read
mkdir -p "$tmp/hs/home/.config/hypr" "$tmp/hs/bin"
printf '#!/usr/bin/env bash\necho ok\n' >"$tmp/hs/bin/hyprctl"
chmod +x "$tmp/hs/bin/hyprctl"
HOME="$tmp/hs/home" PATH="$tmp/hs/bin:$PATH" NIRI_SOCKET= HYPRLAND_INSTANCE_SIGNATURE= XDG_CURRENT_DESKTOP= \
  python3 "$root/bin/hypr-set" bind-add "SUPER + X" "notify-send café" >/dev/null 2>&1
hs="$tmp/hs/home/.config/hypr/rice-settings.lua"
grep -q 'café' "$hs" && ok "a bind command keeps its accent" || bad "the accent was escaped or lost"
grep -q '\\u00e9' "$hs" && bad "the Lua file has a \u escape" || ok "no \u escape in the Lua file"

# ---- V6.84: the launcher's shape is the dock's (Edit mode > Icons, then the dock's own, then pills)
grep -q 'dockCfg.style === "pills" ? "squircle"' "$root/quickshell/rice-desktop/Launcher.qml" \
  && ok "the launcher takes the same icon shape as the dock" || bad "the launcher ignores the dock's shape"
grep -q 'shape: ln.iShape$' "$root/quickshell/rice-desktop/LauncherM3.qml" \
  && ok "the frequent apps do not force a shape of their own" || bad "the frequent apps still force a cookie"

# ---- V6.84: a scheme you picked (grey) is not repainted by the cover of a song
grep -q 'wantTint && colorMode === "auto"' "$root/quickshell/rice-desktop/Vibe.qml" \
  && ok "the cover's colors belong to Auto only" || bad "a song overrides the picked scheme"
grep -q 'setAutoSource' "$root/quickshell/rice-settings/ColorSchemes.qml" \
  && ok "Auto offers the wallpaper or the cover" || bad "Auto has no source to choose"

# ---- V6.84: an update stops the shell for the swap, so it never reloads half old and half new files
grep -q 'Stopping the desktop shell for the file swap' "$root/install.sh" && grep -q 'Starting the desktop shell again' "$root/install.sh" \
  && ok "an update stops the shell for the file swap and starts it again" \
  || bad "the shell reloads between two swaps during an update"

# ---- V6.84: the wallpaper you picked is what an update keeps
grep -q 'HOME/.config/rice/wallpaper' "$root/install.sh" && grep -q 'head -n1 "$HOME/.config/rice/wallpaper"' "$root/install.sh" \
  && ok "an update puts the remembered wallpaper back, not a random one" \
  || bad "an update can still pick a random wallpaper"
grep -q '\[ "$dir/$name" = "$cur" \] && continue' "$root/install.sh" \
  && ok "an update never deletes the wallpaper on the screen" || bad "a retired wallpaper can be deleted while it is shown"

# ---- V7.57: an update interrupted after it stopped the shell still starts the shell again (cleanup)
grep -q 'SHELL_STOPPED' "$root/install.sh" && grep -q 'Update interrupted: starting the desktop shell again' "$root/install.sh" \
  && ok "an interrupted update still starts the shell again" || bad "an interrupted update leaves the shell stopped"

# ---- V6.84: a live wallpaper keeps playing when the color scheme changes
mkdir -p "$tmp/lw/home/.cache/rice" "$tmp/lw/home/.config/quickshell/hyprquickpaper" "$tmp/lw/home/.local/bin" "$tmp/lw/home/.config/rice"
mkdir -p "$tmp/lw/videos"; : >"$tmp/lw/videos/sea.mp4"
printf '%s/videos/sea.mp4\n' "$tmp/lw" >"$tmp/lw/home/.cache/rice/live-wallpaper"
printf '%s/videos/sea.mp4\n' "$tmp/lw" >"$tmp/lw/home/.cache/hyprquickpaper-current"
touch "$tmp/lw/still.jpg"
printf '#!/usr/bin/env bash\n[ "$1" = still ] && echo "%s"\n' "$tmp/lw/still.jpg" >"$tmp/lw/home/.local/bin/rice-walls"
cat >"$tmp/lw/home/.config/quickshell/hyprquickpaper/commands.sh" <<'EOS'
#!/usr/bin/env bash
printf '%s|%s|%s|%s\n' "$RICE_LIVE" "$RICE_COLORS_ONLY" "$RICE_CURRENT" "$1" >"$HOME/colors-ran"
EOS
chmod +x "$tmp/lw/home/.local/bin/rice-walls" "$tmp/lw/home/.config/quickshell/hyprquickpaper/commands.sh"
HOME="$tmp/lw/home" PATH="$tmp/lw/home/.local/bin:$PATH" python3 "$root/bin/rice-colors" mode grey >/dev/null 2>&1
[ -f "$tmp/lw/home/.cache/rice/live-wallpaper" ] && ok "a color change keeps the live wallpaper playing" \
  || bad "a color change stopped the live wallpaper"
grep -q "^1|1|$tmp/lw/videos/sea.mp4|$tmp/lw/still.jpg$" "$tmp/lw/home/colors-ran" 2>/dev/null \
  && ok "the colors come from the frame, and the wallpaper is left alone" \
  || bad "the color change did not keep the live wallpaper: $(cat "$tmp/lw/home/colors-ran" 2>/dev/null)"
[ "$(cat "$tmp/lw/home/.cache/hyprquickpaper-current")" = "$tmp/lw/videos/sea.mp4" ] \
  && ok "the video stays the current wallpaper" || bad "the still frame replaced the video"

# ---- a picture changes as it always did
mkdir -p "$tmp/pic/home/.cache" "$tmp/pic/home/.config/quickshell/hyprquickpaper" "$tmp/pic/home/.config/rice"
printf '%s/pic.jpg\n' "$tmp/pic" >"$tmp/pic/home/.cache/hyprquickpaper-current"
touch "$tmp/pic/pic.jpg"
cp "$tmp/lw/home/.config/quickshell/hyprquickpaper/commands.sh" "$tmp/pic/home/.config/quickshell/hyprquickpaper/commands.sh"
chmod +x "$tmp/pic/home/.config/quickshell/hyprquickpaper/commands.sh"
HOME="$tmp/pic/home" python3 "$root/bin/rice-colors" mode grey >/dev/null 2>&1
grep -q "^|||$tmp/pic/pic.jpg$" "$tmp/pic/home/colors-ran" 2>/dev/null \
  && ok "a picture is applied the plain way" || bad "the picture path changed: $(cat "$tmp/pic/home/colors-ran" 2>/dev/null)"

# ---- rice-walls gives the still frame the colors are made from
python3 - "$root/bin/rice-walls" "$tmp/still-check.jpg" <<'PYW' && ok "rice-walls gives the still frame of a live wallpaper" || bad "rice-walls has no still frame"
import importlib.machinery, importlib.util, os, sys
ldr = importlib.machinery.SourceFileLoader("rw", sys.argv[1])
spec = importlib.util.spec_from_loader("rw", ldr); m = importlib.util.module_from_spec(spec)
import types; m.__dict__["__name__"] = "rw"; spec.loader.exec_module(m)
m.LIVE_DIR = sys.argv[2] + "-live"; os.makedirs(m.LIVE_DIR, exist_ok=True)
open(sys.argv[2], "w").write("x")
open(m.LIVE_DIR + "/" + m.key("/videos/sea.mp4") + ".jpg", "w").write("x")
assert m.cmd_still("/videos/sea.mp4") == 0
PYW

# ---- rice-autostart: the apps that put themselves in ~/.config/autostart run (Mullvad VPN and the like)
as="$tmp/as"; mkdir -p "$as/a" "$as/b" "$as/home"
printf '[Desktop Entry]\nType=Application\nName=Good\nExec=touch "$HOME/good"\n' >"$as/a/good.desktop"
printf '[Desktop Entry]\nType=Application\nName=Hidden\nHidden=true\nExec=touch "$HOME/hidden"\n' >"$as/a/hidden.desktop"
printf '[Desktop Entry]\nType=Application\nName=Elsewhere\nOnlyShowIn=GNOME;\nExec=touch "$HOME/elsewhere"\n' >"$as/a/elsewhere.desktop"
printf '[Desktop Entry]\nType=Application\nName=Off\nX-GNOME-Autostart-enabled=false\nExec=touch "$HOME/off"\n' >"$as/a/off.desktop"
asrun() { HOME="$as/home" RICE_AUTOSTART_DIRS="$as/a:$as/b" XDG_CURRENT_DESKTOP=Hyprland python3 "$root/bin/rice-autostart" "$@"; }
asrun --list | grep -q 'good.desktop.*run' && ok "rice-autostart lists the app" || bad "rice-autostart did not list the app"
asrun
for _ in $(seq 50); do [ -f "$as/home/good" ] && break; sleep 0.02; done
[ -f "$as/home/good" ] && ok "rice-autostart starts the app" || bad "rice-autostart did not start the app"
[ ! -e "$as/home/hidden" ] && [ ! -e "$as/home/elsewhere" ] && [ ! -e "$as/home/off" ] \
  && ok "rice-autostart leaves out hidden, off and other desktops' apps" || bad "rice-autostart started a skipped app"

# ---- rice-taskview: a tray app's 1x1 helper window is not one of the windows in the Task view
python3 - "$root/bin/rice-taskview" <<'PYT' && ok "the Task view leaves out a tiny hidden window" || bad "the Task view still shows a tiny window"
import importlib.machinery, importlib.util, json, sys
ldr = importlib.machinery.SourceFileLoader("rtv", sys.argv[1])
spec = importlib.util.spec_from_loader("rtv", ldr); m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
mons = [{"id": 0, "focused": True, "width": 1920, "height": 1080, "scale": 1, "x": 0, "y": 0,
         "activeWorkspace": {"id": 1}}]
clients = [
    {"address": "0x1", "workspace": {"id": 1}, "mapped": True, "hidden": False, "at": [100, 100], "size": [800, 600],
     "class": "kitty", "title": "shell", "monitor": 0},
    {"address": "0x2", "workspace": {"id": 1}, "mapped": True, "hidden": False, "at": [0, 0], "size": [1, 1],
     "class": "mullvad-vpn", "title": "", "monitor": 0}]
def fake(cmd, timeout=4):
    return json.dumps(mons if cmd[-1] == "monitors" else clients)
m.run = fake
d = m.data_hypr()
assert [w["cls"] for w in d["wins"]] == ["kitty"], d["wins"]
PYT

# ---- rice-look files: picking another file manager wins over the manager still named in ~/.config/rice/files
python3 - "$root/bin/rice-look" <<'PYT' && ok "picking Files in Settings switches away from the old file manager" || bad "picking Files in Settings kept the old file manager"
import importlib.machinery, importlib.util, sys
ldr = importlib.machinery.SourceFileLoader("rlk", sys.argv[1])
spec = importlib.util.spec_from_loader("rlk", ldr); m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
written = {}
m.read = lambda p: "dolphin\n" if p == m.FILESFILE else ""
m.write = lambda p, v: written.__setitem__(p, v)
m.files_installed = lambda f: f["id"] in ("dolphin", "nautilus")
m.run = lambda *a, **k: ""
m.shutil.which = lambda name: None
f = m.apply_files_choice({"files": "nautilus"}, "nautilus")
assert f == "nautilus", f
assert written[m.FILESFILE].strip() == "nautilus", written
PYT

# ---- rice-look files: picking Files runs the repair (the entry with %f, the portal, the handler), not a bare xdg-mime
python3 - "$root/bin/rice-look" <<'PYT' && ok "picking Files puts back what Firefox's Open the folder needs" || bad "picking Files left the folder handler half set"
import importlib.machinery, importlib.util, sys
ldr = importlib.machinery.SourceFileLoader("rlk3", sys.argv[1])
spec = importlib.util.spec_from_loader("rlk3", ldr); m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
calls = []
m.read = lambda p: ""
m.write = lambda p, v: ""
m.files_installed = lambda f: True
m.desktop_exists = lambda n: True
m.shutil.which = lambda name: "/usr/bin/" + name if name == "xdg-mime" else None
m.run = lambda cmd, timeout=5: (calls.append(cmd), "")[1]
m.spawn = lambda cmd: None
f = m.apply_files_choice({"files": "darkshadow"}, "darkshadow")
assert f == "darkshadow", f
assert any(c[-1:] == ["repair"] for c in calls), calls
assert not any(c[:1] == ["xdg-mime"] for c in calls), calls
PYT

# ---- rice-apps-helper oldfiles: the old file managers leave the app menu and the "open with" lists (a hidden copy over
# the system's entry), and come back; the system's own files are never touched
python3 - "$root/bin/rice-apps-helper" <<'PYT' && ok "the old file managers can be hidden and brought back" || bad "oldfiles broke an entry or the system's files"
import importlib.machinery, importlib.util, os, sys, tempfile
home = tempfile.mkdtemp(); sysdir = tempfile.mkdtemp()
os.makedirs(home + "/.local/share/applications")
open(sysdir + "/org.gnome.Nautilus.desktop", "w").write("[Desktop Entry]\nType=Application\nName=Files\nExec=nautilus %U\nMimeType=inode/directory;\n")
ldr = importlib.machinery.SourceFileLoader("h", sys.argv[1])
spec = importlib.util.spec_from_loader("h", ldr); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
m.HOME = home
m.desktop_dirs = lambda: [home + "/.local/share/applications", sysdir]
m.out = lambda x: None
m.hide_old_files(True)
f = home + "/.local/share/applications/org.gnome.Nautilus.desktop"
t = open(f).read()
assert "Hidden=true" in t and "Exec=nautilus" in t, t
m.hide_old_files(False)
assert not os.path.exists(f)
assert os.path.exists(sysdir + "/org.gnome.Nautilus.desktop")
PYT

# ---- the Files entry lists a plain file type too: a browser hands a folder over as application/octet-stream, and an
# entry without it is never offered in "Choose an application"
python3 - "$root/bin/rice-app" <<'PYT' && ok "the Files entry is offered for the file a browser hands over" || bad "the Files entry lists only inode/directory"
import subprocess, sys, tempfile, os
home = tempfile.mkdtemp()
os.makedirs(home + "/.local/bin"); os.makedirs(home + "/.local/share/applications")
open(home + "/.local/bin/rice-app", "w").write(open(sys.argv[1]).read())
src = open(sys.argv[1]).read()
fns = []
for name in ("lang_code()", "name_in_lang()", "entry()"):
    i = src.index("\n" + name + " {")
    fns.append(src[i + 1:src.index("\n}\n", i) + 3])
script = "BIN=%s/.local/bin; LA=%s/.local/share/applications\n" % (home, home) + "\n".join(fns) + \
    '\nentry files Files "File manager" files "inode/directory" "System;" "folder;" "Pliki"\n'
subprocess.run(["bash", "-c", script], check=True, env=dict(os.environ, HOME=home))
t = open(home + "/.local/share/applications/darkshadow-files.desktop").read()
assert "MimeType=inode/directory;application/octet-stream;" in t, t
PYT

# ---- rice-app portal writes the .portal file the portal needs to find our backend (without it: no backend, the GTK
# portal answers, and a folder opens in Nautilus)
grep -q 'portals/darkshadow.portal' "$root/bin/rice-app" \
  && grep -q 'DBusName=org.freedesktop.impl.portal.desktop.rice' "$root/bin/rice-app" \
  && ok "the portal's backend file is written, so the portal can start it" || bad "no .portal file: the portal never starts our backend"

# ---- rice-app repair hides the old managers too, and the Settings choice brings them back
grep -q 'oldfiles on' "$root/bin/rice-app" && ok "repair hides the old file managers from Firefox's list" || bad "repair leaves Nautilus in the open-with list"
grep -q 'oldfiles", "off"' "$root/bin/rice-look" && ok "picking another file manager in Settings brings the old ones back" || bad "picking Nautilus in Settings left it hidden"

# ---- rice-app portal names the backend by the name its .portal file takes (a copy that said "darkshadow" looked
# for a backend that never existed: every dialog failed)
python3 - "$root" <<'PYT' && ok "portals.conf names the backend the .portal file starts" || bad "portals.conf names a backend that is not there"
import re, sys
root = sys.argv[1]
dbus = re.search(r'^NAME = "(\S+)"', open(root + "/community/portal/rice-fileportal").read(), re.M).group(1)
conf = open(root + "/community/portal/portals.conf").read()
line = [l for l in conf.splitlines() if l.startswith("org.freedesktop.impl.portal.FileChooser=")][0]
assert line.split("=", 1)[1] == "rice" == dbus.split(".")[-1], (line, dbus)
PYT
# ---- and an update puts the folder handlers right after it installs, not only an install (the old Files answered
# a program that asked for a folder)
grep -q 'fix_folders()' "$root/bin/rice-update" && ok "an update repairs the folder handlers too" || bad "only an install repairs the folder handlers"

# ---- Steam asks for its library folder through the portal, from a name that is not a desktop: the backend is listed
# for steam too, or that dialog is the GTK one (GNOME Files)
grep -q 'UseIn=.*steam;' "$root/bin/rice-app" && ok "the file dialog answers Steam's Add a library folder" || bad "Steam's folder dialog stays the GTK one"

# ---- rice-app: the Files entry takes a folder (%f); a browser that hands one over must not find it without
grep -q 'echo %f || echo %U' "$root/bin/rice-app" && ok "the Files entry takes the folder Firefox opens (%f)" || bad "the Files entry still takes %U only"
grep -q 'repair)' "$root/bin/rice-app" && ok "rice-app repair puts the folder handler back" || bad "no rice-app repair"

# ---- rice-taskview: focusing a window also asks Infinite Desktop to glide the canvas to it
python3 - "$root/bin/rice-taskview" <<'PYT' && ok "the switcher asks Infinite Desktop to glide to the window it picks" || bad "the switcher leaves the canvas where it was"
import importlib.machinery, importlib.util, sys
ldr = importlib.machinery.SourceFileLoader("rtv2", sys.argv[1])
spec = importlib.util.spec_from_loader("rtv2", ldr); m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
class R: returncode = 0; stdout = "ok"
calls = []
m.niri = lambda: False
m.shutil.which = lambda name: "/usr/bin/hyprctl"
m.run = lambda cmd, timeout=4: (calls.append(cmd), "")[1]
m.subprocess.run = lambda *a, **k: R()
assert m.main(["rice-taskview", "focus", "0x1"]) == 0
assert any(c[:2] == ["hyprctl", "eval"] and 'RiceInfinite.reveal("0x1")' in c[2] for c in calls), calls
PYT

# ---- install/lib/edits.sh: your own QML edit survives an update, the new version lands next to it
mkdir -p "$tmp/edits/home" "$tmp/edits/src"
cat >"$tmp/edits/run.sh" <<'EOS'
set -eu
HOME="$1"; REPO="$2"; SRC="$3"; BK="$1/bk"; DRY_RUN=0
mkdir -p "$BK" "$HOME/.config/rice" "$HOME/.config/quickshell" "$SRC"
warn() { :; }
. "$REPO/install/lib/edits.sh"
printf 'old A\n' >"$HOME/.config/quickshell/A.qml"
printf 'same B\n' >"$HOME/.config/quickshell/B.qml"
printf 'old shell\n' >"$HOME/.config/quickshell/shell.qml"
for f in A.qml B.qml shell.qml; do
  printf '%s  %s\n' "$(sha256sum <"$HOME/.config/quickshell/$f" | cut -c1-64)" ".config/quickshell/$f" >>"$SUMS"
done
printf 'my A\n' >"$HOME/.config/quickshell/A.qml"          # edited after the installer wrote it
printf 'my shell\n' >"$HOME/.config/quickshell/shell.qml"
printf 'new A\n' >"$SRC/A.qml"
printf 'new B\n' >"$SRC/B.qml"
printf 'new shell\n' >"$SRC/shell.qml"
printf 'new C\n' >"$SRC/C.qml"
copy_tree "$SRC" "$HOME/.config/quickshell"
EOS
if bash "$tmp/edits/run.sh" "$tmp/edits/home" "$root" "$tmp/edits/src" 2>/dev/null &&
   [ "$(cat "$tmp/edits/home/.config/quickshell/A.qml")" = "my A" ] &&
   [ "$(cat "$tmp/edits/home/.config/quickshell/A.qml.rice-update")" = "new A" ] &&
   [ "$(cat "$tmp/edits/home/.config/quickshell/B.qml")" = "new B" ] &&
   [ ! -e "$tmp/edits/home/.config/quickshell/B.qml.rice-update" ] &&
   [ "$(cat "$tmp/edits/home/.config/quickshell/C.qml")" = "new C" ] &&
   [ "$(cat "$tmp/edits/home/.config/quickshell/shell.qml")" = "my shell" ] &&
   grep -q '.config/quickshell/A.qml' "$tmp/edits/home/.cache/rice/kept-edits" &&
   grep -q '.config/quickshell/shell.qml' "$tmp/edits/home/.cache/rice/kept-edits"; then
  ok "your QML edit survives an update as FILE.rice-update; an unchanged file is replaced"
else
  bad "copy_tree overwrote a user's QML edit"
fi

# ---- rice-walls: "a different wallpaper at every login" is off by default, migrates the old on, and only spends
# the login's one chance when it really sets a new picture (a start before awww-daemon is up no longer eats it)
python3 - "$root/bin/rice-walls" "$tmp/rw" <<'PYW' && ok "login wallpaper: off by default, migrated, and not spent too early" || bad "login-random is broken"
import importlib.machinery, importlib.util, json, os, sys
ldr = importlib.machinery.SourceFileLoader("rw", sys.argv[1])
spec = importlib.util.spec_from_loader("rw", ldr); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
t = sys.argv[2]; os.makedirs(t, exist_ok=True)
m.CONF = t + "/cfg.json"
# fresh install: off
if os.path.exists(m.CONF): os.remove(m.CONF)
assert m.load()["login_random"] is False, "fresh config should be off"
# an old config (no rev) that had it on: turned off once, and the rev is set
json.dump({"login_random": True}, open(m.CONF, "w"))
c = m.load(); assert c["login_random"] is False and c["rev"] == 2, "old on should migrate off"
# a deliberate on afterwards sticks
json.dump({"login_random": True, "rev": 2}, open(m.CONF, "w"))
assert m.load()["login_random"] is True, "a saved on must stick"
# login_random: awww not up and no commands.sh -> no mark, no set
m.RUN = t + "/run"; os.makedirs(m.RUN, exist_ok=True)
m.CURRENT = t + "/cur"; open(m.CURRENT, "w").write("/walls/a.jpg")
m.APPLY = t + "/commands.sh"
if os.path.exists(m.APPLY): os.remove(m.APPLY)
m.all_files = lambda c: ["/walls/a.jpg", "/walls/b.jpg"]
m.is_video = lambda f: False
m.live_now = lambda: False
m.shown_picture = lambda: None
calls = []
m.cmd_set = lambda f: calls.append(f)
cfg = {"login_random": True, "slideshow": {"on": False}}
assert m.login_random(cfg) is False and not os.path.exists(m.RUN + "/rice-walls-login") and not calls, "spent too early"
# commands.sh can set it even when awww is not up: now it works, and marks the login
open(m.APPLY, "w").write("")
assert m.login_random(cfg) is True and calls and os.path.exists(m.RUN + "/rice-walls-login"), "should set and mark"
assert m.login_random(cfg) is False and len(calls) == 1, "once a session"
PYW

# V7.49: a live wallpaper is a local video on a loop: mpv's 150+50 MiB demuxer read-ahead was most of its memory
grep -q 'demuxer-max-bytes=64MiB' "$root/bin/rice-walls" \
  && grep -q 'demuxer-max-back-bytes=16MiB' "$root/bin/rice-walls" \
  && grep -q 'hwdec=auto-safe' "$root/bin/rice-walls" \
  && ok "the live wallpaper keeps its quality but not 200 MB of packet buffer" \
  || bad "mpvpaper still buffers mpv's default demuxer cache"

# ---- V7.51: a zip cannot smuggle a symlink that writes through itself: the link target counts, not just the name
python3 - "$root/bin/rice-apps-helper" "$root/bin/rice-cursor" "$tmp/link.zip" <<'PYL' && ok "an escaping zip symlink is refused (helper and cursor)" || bad "rice-apps-helper or rice-cursor accepted an escaping zip symlink"
import importlib.machinery, importlib.util, sys, zipfile, stat, tempfile
with zipfile.ZipFile(sys.argv[3], "w") as z:
    zi = zipfile.ZipInfo("d"); zi.create_system = 3
    zi.external_attr = (stat.S_IFLNK | 0o777) << 16
    z.writestr(zi, "/etc")            # a symlink member pointing at /
    z.writestr("d/x", "x")            # a file written through it
def load(name, path):
    l = importlib.machinery.SourceFileLoader(name, path)
    s = importlib.util.spec_from_loader(name, l)
    m = importlib.util.module_from_spec(s); l.exec_module(m); return m
assert load("ah", sys.argv[1]).safe_names(sys.argv[3]) is False, "helper accepted an escaping zip symlink"
try:
    load("rc", sys.argv[2]).safe_extract(sys.argv[3], "zip", tempfile.mkdtemp())
except ValueError:
    pass
else:
    raise AssertionError("rice-cursor accepted an escaping zip symlink")
PYL
# ---- V7.51: a notification's links are data, not instructions: only http(s) may leave through xdg-open
grep -qE 'onLinkActivated:.*https\?:' "$root/quickshell/rice-desktop/NotifCard.qml" \
  && ok "a notification link only opens http(s), never a file:// or a custom scheme" \
  || bad "a notification link opens any URI through xdg-open"
# ---- V7.51: nothing predictable in the shared /tmp: the runtime fallback stays under the user's own cache
if grep -qE 'XDG_RUNTIME_DIR:-/tmp|or "/tmp"' "$root/bin/rice-hotcorner" "$root/bin/rice-canvasd" "$root/bin/rice-infinite"; then
  bad "a runtime file still falls back to the shared /tmp"
else
  ok "runtime files never fall back to the shared /tmp"
fi

# ---- rice-security / Auto secure: kernel hardening (V7.57) ----
# the config it writes must be one setting per line; a literal \n (printf %s) made sysctl reject the whole file
hout="$(python3 "$root/bin/rice-security" hardening on)"
printfpart="${hout%%| sudo tee*}"
bash -c "$printfpart" >"$tmp/harden.conf"
hl="$(grep -c ' = ' "$tmp/harden.conf")"; ht="$(grep -o ' = ' "$tmp/harden.conf" | wc -l | tr -d ' ')"
[ "$hl" = "$ht" ] && [ "$hl" -ge 5 ] && ok "hardening writes each setting on its own line ($hl)" || bad "hardening config is not one setting per line"
grep -q '\\n' "$tmp/harden.conf" && bad "hardening config holds a literal \\n (sysctl would reject it)" || ok "hardening config holds no literal \\n"
grep -q 'hardening on' "$root/bin/rice-autosecure" && ok "Auto secure applies the kernel hardening too" || bad "Auto secure does not apply the kernel hardening"

# the input group reads every keyboard: nothing may put anyone in it, and an update takes them out
grep -q 'usermod -aG input' "$root/install.sh" && bad "install.sh joins the input group (every key, by any program)" \
  || ok "install.sh never joins the input group"
grep -q 'gpasswd -d' "$root/install.sh" && grep -q 'leave_input_group' "$root/install.sh" \
  && ok "an update leaves the input group (those who were put in it)" || bad "an update does not take the input group out"
rg=''
sed -n '/^leave_input_group()/,/^}/p' "$root/install.sh" > "$tmp/leave.sh"
bash -n "$tmp/leave.sh" && ok "the input-group removal is valid bash" || bad "the input-group removal is not valid bash"
grep -q 'sudo -n gpasswd -d' "$tmp/leave.sh" && ok "it removes the group without a new password prompt" \
  || bad "it would ask for a password again"
grep -q 'nixos-rebuild' "$tmp/leave.sh" && ok "NixOS gets the line to remove (groups live in its config)" \
  || bad "NixOS is left with the group and no word about it"
grep -q 'return 0' "$tmp/leave.sh" && ! grep -q 'usermod' "$tmp/leave.sh" && ok "the removal never adds anyone to anything" \
  || bad "the removal runs usermod"
bash -n "$root/install.sh" && ok "install.sh parses" || bad "install.sh syntax"
echo "# $n checks passed"
