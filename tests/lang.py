#!/usr/bin/env python3
"""V9.8.0: the language you pick stays: an update does not rewrite it from the old settings, English chosen in
Settings stays English even when the system speaks Polish, and the TUI passes the language you pick to install.sh."""
import json
import os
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
print("1..%d" % n)
