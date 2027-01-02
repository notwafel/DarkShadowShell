#!/usr/bin/env python3
"""V10: the styles (rice-theme, Skins.js, Skin.qml): every style goes on and off, Material gives your look back, and the three
copies of the drawing parts (the desktop, Settings, the apps) say the same."""
import json
import os
import re
import shutil
import stat
import subprocess
import tempfile

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
H = tempfile.mkdtemp()
R, B = H + "/.config/rice", H + "/.local/bin"
for d in (R, B, H + "/.cache/rice"):
    os.makedirs(d)
LOG = H + "/log"


def put(p, t):
    open(p, "w").write(t)


def script(n, body):
    put(B + "/" + n, "#!/bin/sh\n" + body)
    os.chmod(B + "/" + n, stat.S_IRWXU)


# the other tools: they write down what they are asked, and keep the values rice-theme reads again
script("hypr-set", 'f="$HOME/hy.json"; if [ "$1" = state ]; then cat "$f"; else echo "hypr-set $*" >> %s; python3 - "$2" "$3" <<P\nimport json,sys\nj=json.load(open("$f"));j["opts"][sys.argv[1]]=int(sys.argv[2]);json.dump(j,open("$f","w"))\nP\nfi\n' % LOG)
script("rice-colors", 'echo "rice-colors $*" >> %s; echo "$2" > "$HOME/.config/rice/color-mode"\n' % LOG)
script("font-set", 'echo "font-set $*" >> %s; python3 - "$2" "$3" <<P\nimport json,sys\nf="$HOME/.config/rice/fonts.json";j=json.load(open(f));j[sys.argv[1]]=sys.argv[2];json.dump(j,open(f,"w"))\nP\n' % LOG)
script("rice-tone", 'echo "rice-tone $*" >> %s; l=false; [ "$1" = light ] && l=true; echo "{\\"mode\\":\\"$1\\",\\"light\\":$l}" > "$HOME/.config/rice/tone.json"\n' % LOG)
script("fc-list", 'echo "Gelasio"; echo "Noto Sans"\n')
def setter(n, file, at):
    script(n, 'echo "%s $*" >> %s; python3 - "%s" "$2" "$3" <<P\nimport json,sys\nf="$HOME/.config/rice/%s"\ntry: j=json.load(open(f))\nexcept Exception: j={}\nd=j.setdefault("clock",{}) if "%s" else j\nd[sys.argv[2]]=sys.argv[3]\njson.dump(j,open(f,"w"))\nP\n' % (n, LOG, at, file, at))


setter("rice-bar", "bar.json", "")
setter("rice-lock", "lock.json", "")
setter("desktop-set", "desktop.json", "clock")
put(R + "/bar.json", json.dumps({"style": "flow", "clock_look": "line"}))
put(R + "/lock.json", json.dumps({"style": "depth"}))
put(R + "/desktop.json", json.dumps({"clock": {"style": "bubble"}}))
mine = {"cornerScale": 0.9, "accentShape": "heart", "wavy": False, "motion": "standard", "bounce": 0.7, "lang": "pl"}
put(R + "/settings-app.json", json.dumps(mine))
put(R + "/fonts.json", json.dumps({"main": "Rubik", "title": "Rubik"}))
put(R + "/tone.json", json.dumps({"mode": "dark", "light": False}))
put(R + "/color-mode", "teal\n")
put(H + "/hy.json", json.dumps({"opts": {"decoration.rounding": 11, "general.border_size": 3}}))
put(R + "/theme.json", json.dumps({"theme": "neon", "apps": {"vscode": False}, "pics": True}))
env = dict(os.environ, HOME=H, PATH=B + ":" + os.environ["PATH"])
env.pop("XDG_CONFIG_HOME", None)


def run(*a, ok=True):
    r = subprocess.run(["python3", root + "/bin/rice-theme"] + list(a), capture_output=True, text=True, env=env)
    assert (r.returncode == 0) == ok, (a, r.stdout, r.stderr)
    return r.stdout


def prefs():
    return json.load(open(R + "/settings-app.json"))


def look():
    p = prefs()
    o = json.load(open(H + "/hy.json"))["opts"]
    f = json.load(open(R + "/fonts.json"))
    j = lambda n: json.load(open(R + "/" + n))
    return {"bar": j("bar.json"), "lock": j("lock.json")["style"], "desk": j("desktop.json")["clock"]["style"], "window": p.get("window") == "dynamic", **{k: p.get(k) for k in mine}, "font": f["main"], "title": f["title"], "tone": json.load(open(R + "/tone.json"))["mode"],
            "mode": open(R + "/color-mode").read().strip(), "r": o["decoration.rounding"], "b": o["general.border_size"]}


l = json.loads(run("list"))
ALL = [s["key"] for s in l["styles"]]
assert ALL == ["material", "dynamic", "fluid", "paper", "terminal", "liquid", "aero", "luxe", "manga"], ALL
assert l["current"] == "material"                     # an old theme: how it left the desktop is your look
before = look()
for k in ALL[1:] + ["paper", "luxe", "manga", "liquid"]:
    run("apply", k)
    p = prefs()
    assert p["skin"] == k and p["lang"] == "pl", p
    assert json.load(open(R + "/theme.json"))["theme"] == k
run("apply", "dynamic")
n = look()
assert n["tone"] == "wall" and n["bar"] == {"style": "dynamic", "clock_look": "soft"} and n["lock"] == "dynamic" and n["desk"] == "card" and n["window"] is True and n["r"] == 16, n
run("apply", "paper")
n = look()
assert n["bar"] == before["bar"] and n["lock"] == "depth" and n["desk"] == "bubble" and n["window"] is False, n      # the next style does not keep the parts of the one before
assert n["font"] == "Gelasio" and n["tone"] == "light" and n["mode"] == "sienna" and n["r"] == 2, n
run("colors", "wall")
assert prefs()["skinWall"] is True and look()["mode"] == "teal"
run("colors", "own")
assert prefs()["skinWall"] is False and look()["mode"] == "sienna"
run("apply", "terminal")
assert look()["font"] == "JetBrainsMono Nerd Font" and look()["tone"] == "dark"
run("apply", "material")
assert look() == before, (look(), before)
assert prefs()["skin"] == "material" and "look_was" not in json.load(open(R + "/theme.json"))
put(LOG, "")
run("apply", "material")
assert open(LOG).read() == "", open(LOG).read()       # nothing to do: nothing is done
# a look of your own, with its style
run("apply", "luxe")
key = run("save", "Evening").strip()
run("apply", "material")
run("apply", key)
assert prefs()["skin"] == "luxe"
run("delete", key)
run("apply", "neon", ok=False)

# the palettes: every color there, and text that can be read
js = open(root + "/quickshell/rice-desktop/Skins.js").read()
S = json.loads(re.sub(r"(\w+):", r'"\1":', re.sub(r"//.*", "", js[js.index("const S = {") + 10:js.index("\n}", js.index("const S = {")) + 2])))


def lum(c):
    v = [int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    v = [x / 12.92 if x <= 0.03928 else ((x + 0.055) / 1.055) ** 2.4 for x in v]
    return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]


def contrast(a, b):
    a, b = sorted((lum(a), lum(b)))
    return (b + 0.05) / (a + 0.05)


for n, s in S.items():
    for side in "dl":
        c = s[side]
        for a, b, need in (("fg", "card", 7), ("fg", "surface", 7), ("dim", "card", 4), ("ink", "key", 4.3), ("inkSoft", "soft", 4.5), ("key", "card", 3), ("inkWarm", "warm", 4)):
            assert contrast(c[a], c[b]) >= need, (n, side, a, b, round(contrast(c[a], c[b]), 2))

# Dynamic makes its colors from the wallpaper: readable for every hue, pale or strong, dark or light
if shutil.which("node"):
    t = js.replace(".pragma library", "") + """
function hsl2(h,s,l){const a=s*Math.min(l,1-l),f=n=>{const k=(n+h*12)%12;return Math.round(255*(l-a*Math.max(-1,Math.min(k-3,9-k,1)))).toString(16).padStart(2,"0")};return "#"+f(0)+f(8)+f(4)}
const out=[];for(const d of [false,true])for(let h=0;h<24;h++)for(const s of [0,0.3,0.9])for(const l of [0.3,0.7]){out.push([d,h,s,of("dynamic",d,hsl2(h/24,s,l))])}
console.log(JSON.stringify(out))"""
    put(H + "/s.js", t)
    for day, h, s, c in json.loads(subprocess.run(["node", H + "/s.js"], capture_output=True, text=True, check=True).stdout):
        for a, b, need in (("fg", "card", 7), ("fg", "surface", 7), ("dim", "card", 4), ("ink", "key", 4.3), ("inkSoft", "soft", 4.5), ("key", "card", 3), ("inkWarm", "warm", 4), ("inkTile", "tile", 3)):
            assert contrast(c[a], c[b]) >= need, ("dynamic", day, h, s, a, b, round(contrast(c[a], c[b]), 2))

# one drawing, three folders
Q = root + "/quickshell/"
for n in ["Skins.js", "glass.frag.qsb"] + ["skins/" + x for x in os.listdir(Q + "rice-desktop/skins")]:
    a = open(Q + "rice-desktop/" + n, "rb").read()
    for d in ("rice-settings", "rice-apps"):
        assert open(Q + d + "/" + n, "rb").read() == a, (d, n)


def bare(d):
    return [x for x in open(Q + d + "/Skin.qml") if not re.search(r"property (bool day|string look|bool still|string wallpaper|color own|var pal)\b", x.replace("readonly ", ""))]


assert bare("rice-desktop") == bare("rice-settings") == bare("rice-apps")
subprocess.run(["rm", "-rf", H])
print("styles: ok")
