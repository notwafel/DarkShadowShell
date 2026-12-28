#!/usr/bin/env python3
"""rice-entries: icons of your own and apps of your own; rice-look term; a layout for a workspace; the copy before an update"""
import http.server
import json
import os
import tarfile
import re
import subprocess
import sys
import tempfile
import threading

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
n = 0


def ok(good, what):
    global n
    n += 1
    print("%s %d - %s" % ("ok" if good else "not ok", n, what))
    if not good:
        sys.exit(1)


def put(p, t):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w" if isinstance(t, str) else "wb") as f:
        f.write(t)


PNG = bytes.fromhex("89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c4890000000d49444154789c6360f8cfc0000003010100c9fe92ef0000000049454e44ae426082")


class Site(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        body = b'<html><link rel="icon" sizes="16x16" href="/s.png"><link rel="apple-touch-icon" href="big.png"></html>' if self.path == "/" else PNG if self.path == "/big.png" else None
        self.send_response(200 if body else 404)
        self.end_headers()
        self.wfile.write(body or b"")

    def log_message(self, *a):
        pass


def args(ex):
    """what a launcher makes of an Exec line (the desktop entry specification)"""
    ex = ex.replace("\\\\", "\\")
    return [re.sub(r'\\(["`$\\])', r"\1", a or b).replace("%%", "%") for a, b in re.findall(r'"((?:[^"\\]|\\.)*)"|(\S+)', ex)]


def key(t, k):
    return next((l.split("=", 1)[1] for l in t.split("[Desktop Action")[0].split("\n") if l.startswith(k + "=")), None)


with tempfile.TemporaryDirectory() as h:
    sysd, me = h + "/sys/share", h + "/.local/share/applications/"
    src = "[Desktop Entry]\nName=Paint\nIcon=paint\nExec=paint %U\n\n[Desktop Action new]\nName=New\nIcon=new-icon\nExec=paint -n\n"
    put(sysd + "/applications/paint.desktop", src)
    put(sysd + "/applications/gone.desktop", "[Desktop Entry]\nName=Gone\nIcon=x\nExec=x\n")
    put(sysd + "/applications/hid.desktop", "[Desktop Entry]\nName=Hidden\nNoDisplay=true\nExec=x\n")
    put(me + "mine.desktop", "[Desktop Entry]\nName=Mine\nIcon=was\nExec=mine\n")
    put(sysd + "/icons/hicolor/index.theme", "[Icon Theme]\nName=Hicolor\n")
    put(sysd + "/icons/hicolor/64x64/apps/paint-new.png", PNG)
    put(sysd + "/icons/hicolor/16x16/apps/paint-tiny.png", PNG)
    put(h + "/pic.png", PNG)
    os.makedirs(h + "/bin")
    for x in ("python3", "sh", "env"):
        os.symlink(subprocess.check_output(["which", x], text=True).strip(), h + "/bin/" + x)
    env = {"HOME": h, "XDG_DATA_DIRS": sysd, "PATH": h + "/bin", "LANG": "C.UTF-8", "no_proxy": "127.0.0.1", "NO_PROXY": "127.0.0.1"}

    def run(*a):
        return subprocess.run([sys.executable, ROOT + "/bin/" + a[0], *a[1:]], env=env, capture_output=True, text=True)

    def apps():
        return {a["id"]: a for a in json.loads(run("rice-entries", "list").stdout)}

    def read(p):
        return open(p).read()

    ok(set(apps()) == {"paint", "gone", "mine"}, "the apps of the menu, not the hidden ones")
    ok([i["name"] for i in json.loads(run("rice-entries", "icons", "Paint app").stdout)] == ["paint-new"], "icons that fit the words, none too small")
    run("rice-entries", "icon", "paint", "paint-new")
    t = read(me + "paint.desktop")
    ok(key(t, "Icon") == "paint-new" and "Icon=new-icon" in t and key(t, "Exec") == "paint %U", "a new icon; the rest and its actions stay")
    ok(read(sysd + "/applications/paint.desktop") == src and apps()["paint"]["changed"], "the system's file is not touched")
    put(sysd + "/applications/paint.desktop", src.replace("paint %U", "paint2 %U"))
    os.utime(sysd + "/applications/paint.desktop", (1, 1))
    run("rice-entries", "sync")
    t = read(me + "paint.desktop")
    ok(key(t, "Icon") == "paint-new" and key(t, "Exec") == "paint2 %U", "the app was updated: it is new, your icon stays")
    run("rice-entries", "icon", "paint", h + "/pic.png")
    pic = key(read(me + "paint.desktop"), "Icon")
    os.remove(h + "/pic.png")
    ok(pic.startswith(h + "/.local/share/icons/rice-apps/") and os.path.isfile(pic), "a picture of yours is kept")
    run("rice-entries", "icon-reset", "paint")
    ok(not os.path.exists(me + "paint.desktop") and not os.path.exists(pic), "its own icon again, nothing is left behind")
    run("rice-entries", "icon", "mine", "paint-new")
    run("rice-entries", "icon", "mine", "paint")
    ok(key(read(me + "mine.desktop"), "Icon") == "paint", "a file of your own")
    run("rice-entries", "icon-reset", "mine")
    ok(read(me + "mine.desktop") == "[Desktop Entry]\nIcon=was\nName=Mine\nExec=mine\n", "... is as it was")
    run("rice-entries", "icon", "gone", "paint")
    os.remove(sysd + "/applications/gone.desktop")
    run("rice-entries", "sync")
    ok("gone" not in apps(), "an app that was removed does not stay in the menu")
    ok(run("rice-entries", "icon", "../../evil", "x").returncode == 1 and run("rice-entries", "icon", "mine", "a\nExec=rm").returncode == 1, "nonsense is refused")

    srv = http.server.HTTPServer(("127.0.0.1", 0), Site)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    url = "http://127.0.0.1:%d/" % srv.server_port
    i = run("rice-entries", "web", url, "My site").stdout.strip()
    t = read(me + i + ".desktop")
    ok(key(t, "Exec") == 'xdg-open "%s"' % url and key(t, "Icon").endswith(".png") and os.path.getsize(key(t, "Icon")) == len(PNG), "a website, with the big icon it names")
    put(h + "/bin/chromium", "#!/bin/sh\n")
    os.chmod(h + "/bin/chromium", 0o755)
    i2 = run("rice-entries", "web", url + "a%20b?x=$HOME`id`", "My site").stdout.strip()
    ex = key(read(me + i2 + ".desktop"), "Exec")
    ok(i2 != i and args(ex) == ["chromium", "--app=" + url + "a%20b?x=$HOME`id`"], "in a window of its own; signs in the address stay signs")
    i3 = run("rice-entries", "web", "http://127.0.0.1:1", "Zero").stdout.strip()
    ok(key(read(me + i3 + ".desktop"), "Icon").endswith(".svg"), "no icon there: a letter")
    ok(run("rice-entries", "web", "file:///etc/passwd").returncode == 1 and run("rice-entries", "web", "javascript:alert(1)").returncode == 1, "only web addresses")
    c = run("rice-entries", "cmd", 'echo "a b" > "$HOME/x"; echo 5%', "Say\nExec=evil").stdout.strip()
    t = read(me + c + ".desktop")
    ex = key(t, "Exec")
    ok(args(ex) == ["sh", "-c", 'echo "a b" > "$HOME/x"; echo 5%'] and t.count("\nExec=") == 1, "a command, as you typed it")
    ok(run("rice-entries", "remove", "mine").returncode == 1, "only yours can be removed")
    icon = key(t, "Icon")
    run("rice-entries", "remove", c)
    ok(c not in apps() and not os.path.exists(icon), "one you made goes, with its picture")

    # the look of the terminal
    put(h + "/.config/kitty/kitty.conf", "font_size 13\n")
    for x in ("foot", "alacritty", "ghostty"):
        put(h + "/.config/%s/%s" % (x, {"foot": "foot.ini", "alacritty": "alacritty.toml", "ghostty": "config"}[x]), "# darkshadow\n")
    run("rice-look", "colors")
    ok(not os.path.exists(h + "/.config/kitty/rice-term.conf") and "size=11" in read(h + "/.config/foot/darkshadow.ini"), "nothing set: nothing changes")
    run("rice-look", "term", "size", "14")
    run("rice-look", "term", "cursor", "beam")
    run("rice-look", "term", "blink", "off")
    k, f, a, g = [read(h + "/.config/" + x) for x in ("kitty/rice-term.conf", "foot/darkshadow.ini", "alacritty/darkshadow.toml", "ghostty/darkshadow")]
    ok("font_size 14\n" in k and "cursor_shape beam" in k and "cursor_blink_interval 0" in k and "scrollback" not in k and read(h + "/.config/kitty/kitty.conf").endswith("include rice-term.conf\n"), "kitty: only what you set")
    ok(":size=14\n" in f and "[cursor]\nstyle=beam\nblink=no" in f, "foot")
    ok("size = 14\n" in a and 'style = { shape = "Beam", blinking = "Off" }' in a, "Alacritty")
    try:
        import tomllib
        d = tomllib.loads(a)
        ok(d["font"]["size"] == 14 and d["cursor"]["style"]["shape"] == "Beam" and d["terminal"]["shell"]["program"], "... and it is a whole file")
    except ImportError:
        pass
    ok("font-size = 14\n" in g and "cursor-style = bar\n" in g and "cursor-style-blink = false" in g, "Ghostty")
    ok(run("rice-look", "term", "size", "big").returncode == 1 and run("rice-look", "term", "shell", "x").returncode == 1, "nonsense is refused")
    run("rice-look", "term", "reset")
    ok("font_size" not in read(h + "/.config/kitty/rice-term.conf") and "size=11" in read(h + "/.config/foot/darkshadow.ini"), "and back to the defaults")

    # a layout for a workspace
    run("rice-rules", "save", json.dumps({"rules": [], "gaming": {}, "spaces": {"3": "master", "4": "evil\")", "5; x": "master"}}))
    ok(json.loads(run("rice-rules", "list").stdout)["spaces"] == {"3": "master"} and 'workspace = "3", layout = "master"' in read(h + "/.config/hypr/rice-rules.lua"), "workspace 3 has a layout of its own")

    # a copy before an update
    put(h + "/.config/rice/desktop.json", '{"widgets": {"clock": {"enabled": true}}}')
    put(h + "/.config/rice/wallpapers-defaults.json", '{"aurora.jpg": {"w": 2560}}')
    for k in range(7):
        run("rice-backup", "auto")
    l = sorted(os.listdir(h + "/DarkShadow-backups/before-updates"))
    ok(len(l) == 5 and all(x.endswith(".dsbackup") for x in l), "the last five copies are kept")
    # the newest copy has your settings, the config ones too (restore brings them back)
    t = tarfile.open(h + "/DarkShadow-backups/before-updates/" + l[-1])
    names = t.getnames()
    ok("home/.config/rice/desktop.json" in names and "home/.config/rice/wallpapers-defaults.json" in names, "the copy holds your settings and the default config ones")
    ok(t.extractfile("home/.config/rice/desktop.json").read().decode() == '{"widgets": {"clock": {"enabled": true}}}', "and their content")
print("1..%d" % n)
