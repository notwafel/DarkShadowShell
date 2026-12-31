#!/usr/bin/env python3
"""V9.8.0: the language you pick stays: an update does not rewrite it from the old settings, English chosen in
Settings stays English even when the system speaks Polish, and the TUI passes the language you pick to install.sh."""
import glob
import json
import re
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
n = 0


def ok(good, what, more=""):
    global n
    n += 1
    print("%s %d - %s" % ("ok" if good else "not ok", n, what))
    if not good:
        print(more)
        sys.exit(1)


def put(p, t):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, "w").write(t)


tui = open(ROOT + "/install/tui.py").read()
ok("if self.ch.mode != \"update\":\n                self.save_lang()" in tui, "an update does not write the language from the old settings")
ok("c.append(\"--lang=\" + lang)" in tui, "the language picked in the TUI goes to install.sh")

sh = open(ROOT + "/install.sh").read()
ok("--lang=*) LANG_ARG=" in sh and "remember_lang" in sh, "install.sh takes --lang and remembers it")
ok("task \"Shell language\" remember_lang" in sh, "and the finish step writes it")

with tempfile.TemporaryDirectory() as h:
    put(h + "/.config/rice/settings-app.json", json.dumps({"lang": "en", "other": 1}))
    put(h + "/.config/rice/region.json", json.dumps({"lang": "pl"}))
    env = dict(os.environ, HOME=h, LANG="pl_PL.UTF-8", LANGUAGE="pl")
    r = subprocess.run([sys.executable, ROOT + "/bin/rice-region", "env"], env=env, capture_output=True, text=True)
    ok("LANGUAGE=\"en" in r.stdout and "pl" not in r.stdout, "English chosen in Settings stays English (the system speaks Polish)", r.stdout)
    # the finish step of install.sh, taken out of the file
    a = sh.index("remember_lang() {")
    b = sh.index("remember_version() {")
    put(h + "/lang.sh", "HOME=%s; LANG_ARG=de\n%s\nremember_lang\n" % (h, sh[a:b]))
    r = subprocess.run(["bash", h + "/lang.sh"], capture_output=True, text=True)
    j = json.load(open(h + "/.config/rice/settings-app.json"))
    ok(r.returncode == 0 and j.get("lang") == "de" and j.get("other") == 1, "install.sh --lang=de writes the language, keeps the rest", r.stderr)
    put(h + "/lang.sh", "HOME=%s; LANG_ARG=../bad\n%s\nremember_lang\n" % (h, sh[a:b]))
    subprocess.run(["bash", h + "/lang.sh"], capture_output=True, text=True)
    ok(json.load(open(h + "/.config/rice/settings-app.json")).get("lang") == "de", "a bad code is ignored")
    # the TUI's own language choice: the review page names it, an update page does not touch it

with tempfile.TemporaryDirectory() as h:
    root = Path(h)
    put(h + "/Pulpit/note.txt", "retained")
    put(h + "/Dokumenty/local.txt", "local")
    put(h + "/Documents/existing.txt", "collision")
    dirs = root / ".config/user-dirs.dirs"
    put(str(dirs), 'XDG_DESKTOP_DIR="$HOME/Pulpit"\nXDG_DOCUMENTS_DIR="$HOME/Dokumenty"\n')
    tool = root / "bin/xdg-user-dirs-update"
    put(str(tool), """#!/bin/sh
cat >"$3" <<'EOF'
XDG_DESKTOP_DIR="$HOME/Desktop"
XDG_DOCUMENTS_DIR="$HOME/Documents"
EOF
""")
    tool.chmod(0o755)
    # The session environment is tested without touching a real user manager.
    for name in ("systemctl", "dbus-update-activation-environment"):
        put(h + "/bin/" + name, "#!/bin/sh\nexit 0\n")
        (root / "bin" / name).chmod(0o755)
    env = dict(os.environ, HOME=h, XDG_CONFIG_HOME=h + "/.config", PATH=h + "/bin:" + os.environ["PATH"])
    for key in ("HYPRLAND_INSTANCE_SIGNATURE", "NIRI_SOCKET", "MANGO_INSTANCE_SIGNATURE"):
        env.pop(key, None)

    def region(*args):
        return subprocess.run([sys.executable, ROOT + "/bin/rice-region", *args], env=env, capture_output=True, text=True)

    plan = json.loads(region("dirs-plan", "en").stdout)
    ok(plan["moves"] == [{"key": "DESKTOP", "from": "Pulpit", "to": "Desktop"}] and len(plan["blocked"]) == 1,
       "preview includes the desktop, skips the destination collision")
    ok((root / "Pulpit").is_dir() and not (root / "Desktop").exists(), "preview does not move folders")
    ok(region("set", "lang", "en").returncode == 0 and not (root / "Desktop").exists(), "language alone does not move folders")
    p = region("set", "lang", "en", json.dumps(plan["moves"]))
    ok(p.returncode == 0 and 'XDG_DESKTOP_DIR="$HOME/Desktop"' in dirs.read_text(), "confirmation updates the XDG desktop path", p.stderr)
    ok((root / "Pulpit").is_symlink() and (root / "Pulpit/note.txt").read_text() == (root / "Desktop/note.txt").read_text(),
       "old desktop paths still open the same files")
    ok((root / "Documents/existing.txt").read_text() == "collision" and (root / "Dokumenty/local.txt").read_text() == "local",
       "a target collision preserves both directories")
src = ""
for d in ("rice-settings", "rice-desktop", "rice-welcome", "rice-lock", "rice-taskview", "hyprquickpaper"):
    for f in glob.glob(ROOT + "/quickshell/" + d + "/**/*.qml", recursive=True) + glob.glob(ROOT + "/quickshell/" + d + "/*.json"):
        src += open(f, errors="ignore").read()
src = src.replace('\\"', '"')
wrong = []
for f in sorted(glob.glob(ROOT + "/quickshell/*/lang/*.json")):
    t = json.load(open(f))
    for k, v in t.items():
        if not isinstance(v, str) or not v.strip() or sorted(re.findall(r"%\d", k)) != sorted(re.findall(r"%\d", v)) \
                or re.findall(r"<[^>]+>", k) != re.findall(r"<[^>]+>", v):
            wrong.append((os.path.relpath(f, ROOT), k))
ok(not wrong, "every text keeps its %1 and its tags", wrong[:5])
for d in ("rice-settings", "rice-desktop", "rice-welcome"):
    p = ROOT + "/quickshell/" + d + "/lang/"
    pl, ru = json.load(open(p + "pl.json")), json.load(open(p + "ru.json"))
    used = [k for k in pl if k in src]
    gone = [k for k in used if k not in ru]
    ok(len(gone) <= len(used) * 0.03, "%s speaks Russian (%d texts)" % (d, len(used)), gone[:8])
desk = Path(ROOT) / "quickshell/rice-desktop"
spanish = json.loads((desk / "lang/es.json").read_text())
dock_menu = (desk / "DockEdit.qml").read_text()
dock_labels = set(re.findall(r'Tr\.t\("([^"]+)"\)', dock_menu))
ok(dock_labels <= spanish.keys(), "the dock menu has Spanish labels", sorted(dock_labels - spanish.keys()))
print("1..%d" % n)
