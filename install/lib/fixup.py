"""Make a copied Hyprland config work on this computer.

- require("x") lines whose x.lua does not exist here are commented out (instead of breaking the config)
- values that newer Hyprland versions reject are clamped (shadow render_power 1..4)
- V3.17, V8.00: the Hyprland autostart has no Waybar and
  ALT + Space opens the DarkShadow Launcher (rice-launch: Rofi if you chose Rofi). A copy of the file is kept next to it
Prints one line per change. Safe to run many times.

Every file is read and written while holding hypr-set's lock (~/.config/rice/.hypr.lock), so an update that runs
while Settings changes a value cannot put an old copy back over the change; each write goes to FILE.tmp and is then
swapped in, so a stopped install never leaves a half-written or empty config behind (notwafel, #25).
"""
import fcntl
import json
import os
import re
import sys

home = os.path.expanduser("~")
hypr = home + "/.config/hypr"
changes = []
BK = os.environ.get("RICE_BK", "")
rice = home + "/.config/rice"
for _d in (hypr, rice):
    try:
        os.makedirs(_d, exist_ok=True)
    except OSError:
        pass
_lock = open(os.path.join(rice, ".hypr.lock"), "w")
fcntl.flock(_lock, fcntl.LOCK_EX)     # the same lock hypr-set takes (one writer at a time)


def write_atomic(path, text):
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        f.write(text)
    try:
        os.chmod(tmp, os.stat(path).st_mode & 0o7777)     # os.replace would make it 0644 and lose 0600
    except OSError:
        pass
    os.replace(tmp, path)


def keep(path):
    """V6.80: before a file is changed here, a copy goes into the installer's backup of this run"""
    if not BK or not os.path.isfile(path) or not path.startswith(home + "/"):
        return
    # V6.83: only a file you had before this run (one the installer just wrote is not yours)
    pre = os.environ.get("RICE_PRE")
    if pre:
        try:
            if path not in set(open(pre).read().splitlines()):
                return
        except OSError:
            pass
    dst = os.path.join(BK, os.path.relpath(path, home))
    if os.path.exists(dst):
        return
    try:
        import shutil
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copy2(path, dst)
    except OSError:
        pass


def fix_requires(path):
    try:
        s = open(path).read()
    except OSError:
        return
    def repl(m):
        indent, name = m.group(1), m.group(2)
        base = os.path.join(hypr, *name.split("."))
        if os.path.exists(base + ".lua") or os.path.exists(os.path.join(base, "init.lua")):
            return m.group(0)
        changes.append("%s: module '%s' is not on this computer, turned it off" % (os.path.basename(path), name))
        return "%s-- [DarkShadow's Shell] missing on this computer: %s" % (indent, m.group(0).strip())
    n = re.sub(r'^([ \t]*)require\(\s*"([^"]+)"\s*\)[^\n]*$', repl, s, flags=re.M)
    if n != s:
        keep(path)
        write_atomic(path, n)


def clamp_lua(path):
    try:
        s = open(path).read()
    except OSError:
        return
    def repl(m):
        v = int(m.group(2))
        nv = max(1, min(4, v))
        if nv != v:
            changes.append("%s: shadow render_power %d -> %d (allowed 1..4)" % (os.path.basename(path), v, nv))
        return m.group(1) + str(nv)
    n = re.sub(r'(render_power"?\]?\s*[=,:]\s*)(\d+)', repl, s)
    if n != s:
        keep(path)
        write_atomic(path, n)


def clamp_json(path):
    try:
        j = json.load(open(path))
    except Exception:
        return
    hit = False
    def walk(o):
        nonlocal hit
        if isinstance(o, dict):
            for k, v in o.items():
                if "render_power" in k and isinstance(v, (int, float)) and not 1 <= v <= 4:
                    o[k] = max(1, min(4, int(v)))
                    hit = True
                else:
                    walk(v)
    walk(j)
    if hit:
        keep(path)
        write_atomic(path, json.dumps(j, indent=2))
        changes.append("%s: shadow render_power clamped to 1..4" % os.path.basename(path))


def wire_blur_profile(path):
    try:
        text = open(path).read()
    except OSError:
        return
    if '"rice-settings"' not in text:
        return
    line = 'pcall(require, "rice-blur-profile")'
    user = r'^[ \t]*(?:pcall\(require,\s*|require\()["\']user["\']\)[ \t]*$'
    profile = r'^[ \t]*pcall\(require,\s*["\']rice-blur-profile["\']\)[ \t]*\n?'
    match = re.search(user, text, re.M)
    existing = re.search(profile, text, re.M)
    if existing and (not match or existing.start() < match.start()):
        return
    new = re.sub(r'^-- The shell applies its four blur tuning values after user overrides\.\n', "", text, flags=re.M)
    new = re.sub(profile, "", new, flags=re.M)
    if match:
        new = re.sub(user, lambda m: line + "\n\n" + m[0], new, count=1, flags=re.M)
    else:
        new = new.rstrip() + "\n\n" + line + "\n"
    if new != text:
        keep(path)
        write_atomic(path, new)
        changes.append("hyprland.lua: shell blur profile before user settings")


def migrate_main(path):
    try:
        s = open(path).read()
    except OSError:
        return
    n = s
    if '"waybar"' in n:
        n = re.sub(r'^[ \t]*hl\.exec_cmd\(\s*"waybar"\s*\)[ \t]*\n', "", n, flags=re.M)      # the bar is the shell's own
    # Remove legacy Waybar, canvas and dashboard hooks. The current canvas loads through rice-keymap.
    n = re.sub(r'^[ \t]*hl\.exec_cmd\("\$HOME/\.local/bin/(ws-watch|rice-bar start)"\)[ \t]*\n', "", n, flags=re.M)
    n = re.sub(r'^(-- Infinite Desktop[^\n]*\n)?[ \t]*(pcall\(require, *|require\()"(rice-infinite|rice-canvas|rice-dashboard)"\)[ \t]*\n+', "", n, flags=re.M)
    n = re.sub(r'^hl\.layer_rule\(\{\s*name\s*=\s*"waybar-(blur|slide)",[^{}]*\{[^{}]*\}[^{}]*\}\)\n+', "", n, flags=re.M)
    # V3.24: swaync starts through rice-notifyd, which leaves it off when the shell shows notifications itself
    if "rice-notifyd" not in n:
        n = re.sub(r'hl\.exec_cmd\(\s*"swaync"\s*\)', 'hl.exec_cmd("$HOME/.local/bin/rice-notifyd")', n)
    if "rice-launch" not in n:
        n = re.sub(r'(hl\.bind\(\s*"ALT \+ Space"\s*,\s*hl\.dsp\.exec_cmd\()\s*"[^"]*rofi[^"]*"(\s*\))',
                   r'\1"$HOME/.local/bin/rice-launch"\2', n)
    # V3.19: the volume keys go through rice-volume, so the shell can show how loud it is
    for old, new in (("pamixer -i 5", "up"), ("pamixer -d 5", "down"), ("swayosd-client --output-volume raise", "up"),
                     ("swayosd-client --output-volume lower", "down"), ("swayosd-client --output-volume mute-toggle", "mute")):
        n = n.replace('hl.dsp.exec_cmd("%s")' % old, 'hl.dsp.exec_cmd("$HOME/.local/bin/rice-volume %s")' % new)
    # V6.80: rice-keys.lua binds the volume keys (since V6.56 only there): the block below was added again on every
    # install, so each press ran two volume programs (and stepped twice). It is taken out when rice-keys.lua has them
    keys = os.path.join(hypr, "rice-keys.lua")
    keys_has = os.path.exists(keys) and "XF86AudioRaiseVolume" in open(keys).read()
    if keys_has:
        n = re.sub(r'\n*-- volume keys of laptops, keyboards and headphones \(added by DarkShadow\'s Shell V3\.19\)\n'
                   r'(hl\.bind\("XF86Audio(RaiseVolume|LowerVolume|Mute|MicMute)"[^\n]*\n?)+', "\n", n)
        n = re.sub(r'^hl\.bind\("XF86Audio(RaiseVolume|LowerVolume|Mute|MicMute)",\s*hl\.dsp\.exec_cmd\("\$HOME/\.local/bin/rice-volume [a-z]+"\)[^\n]*\n',
                   "", n, flags=re.M)
        n = re.sub(r'^-- volume keys of laptops, keyboards and headphones \(the shell shows how loud it is\)\n(?=\s*(\n|--|$))',
                   "", n, flags=re.M)
    if "XF86AudioRaiseVolume" not in n and not keys_has:
        n = n.rstrip("\n") + """

-- volume keys of laptops, keyboards and headphones (added by DarkShadow's Shell V3.19)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("$HOME/.local/bin/rice-volume up"),   { locked = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("$HOME/.local/bin/rice-volume down"), { locked = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("$HOME/.local/bin/rice-volume mute"), { locked = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("$HOME/.local/bin/rice-volume mic"),  { locked = true })
"""
    # V9.9.0: an older update wrote a drag block with an event Hyprland's lua does not have (dragactive): drop it
    # (its comment and the `do` ... `end` at the same indent), a newer note stays
    m = re.search(r'^[ \t]*-- V9\.9\.0: dragging a window(?:[^\n]*\n(?:[ \t]*--[^\n]*\n)*)', n, flags=re.M)
    if m and "dragactive" in m.group(0):
        e = n.find("\n  end\n", m.end())
        if e >= 0:
            n = n[:m.start()] + n[e + 7:]
    # V3.45: SUPER + L and friends lock with the shell's lock screen (rice-lock now; hyprlock is its fallback)
    n = n.replace('hl.dsp.exec_cmd("hyprlock")', 'hl.dsp.exec_cmd("$HOME/.local/bin/rice-lock now")')
    # V3.43: settings this Hyprland does not know are skipped instead of stopping the whole config (rice-guard.lua)
    if "rice-guard" not in n and os.path.exists(os.path.join(hypr, "rice-guard.lua")):
        n = '-- DarkShadow\'s Shell: settings this Hyprland does not know are skipped instead of stopping the config\npcall(require, "rice-guard")\n\n' + n
    # V3.22: outer gaps 5 by default (only when it still has the old default 12; Settings > Hyprland changes it)
    n = re.sub(r'^(\s*gaps_out\s*=\s*)12(\s*,)', r'\g<1>5\2', n, count=1, flags=re.M)
    # V8.40: the popup blur came after your own settings and overruled "Blur popups"; it goes before them
    m = re.search(r'^(--[^\n]*popups\)\n)?pcall\(hl\.config, \{ decoration = \{ blur = \{ popups = true, popups_ignorealpha = [\d.]+ \} \} \}\)\n+', n, flags=re.M)
    first = re.search(r'^(for _, m in ipairs\(\{[^\n]*"rice-settings"|(pcall\(require, *|require\()"rice-settings")', n, flags=re.M)
    if m and first and first.start() < m.start():
        blk = m.group(0).rstrip("\n") + "\n\n"
        n = n[:first.start()] + blk + n[first.start():m.start()] + n[m.end():]
    if n != s:
        bak = path + ".bak-bar"
        if not os.path.exists(bak):
            write_atomic(bak, s)
        keep(path)
        write_atomic(path, n)
        changes.append("hyprland.lua: bar, launcher and volume keys of DarkShadow's Shell (copy: hyprland.lua.bak-bar)")


if sys.argv[1:] == ["update"]:
    wire_blur_profile(os.path.join(hypr, "hyprland.lua"))
elif os.path.isdir(hypr):
    for f in sorted(os.listdir(hypr)):
        if f.endswith(".lua") and f != "user.lua":
            clamp_lua(os.path.join(hypr, f))
    fix_requires(os.path.join(hypr, "hyprland.lua"))
    migrate_main(os.path.join(hypr, "hyprland.lua"))
    wire_blur_profile(os.path.join(hypr, "hyprland.lua"))
    for extra in ("hyprland-gui.lua",):
        pth = os.path.join(hypr, extra)
        try:
            t = open(pth).read()
            t2 = t.replace('hl.dsp.exec_cmd("hyprlock")', 'hl.dsp.exec_cmd("$HOME/.local/bin/rice-lock now")')
            if t2 != t:
                keep(pth)
                write_atomic(pth, t2)
                changes.append(extra + ": SUPER + L uses the new lock screen")
        except OSError:
            pass
if sys.argv[1:] != ["update"]:
    clamp_json(home + "/.config/rice/hypr.json")

for c in changes:
    print(c)
if not changes:
    print("nothing to fix")
sys.exit(0)
