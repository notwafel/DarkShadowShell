#!/usr/bin/env python3
"""The lock screen's starter (bin/rice-lock): Rust first when it is chosen, then Quickshell, then hyprlock; a lock screen that
does not lock, or stops without opening the session, is always followed by the next one. And rice-pam's way of talking."""
import os
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
bad = []


def run(name, rust, qs, engine, want, pam=True):
    """rust/qs: what these do: ok (locks and opens), crash (locks, then stops), dead (never locks), keys (no keyboard)"""
    with tempfile.TemporaryDirectory() as d:
        d = pathlib.Path(d)
        for p in (".local/bin", ".config/quickshell/rice-lockscreen", ".config/rice", ".cache/rice", "sys"):
            (d / p).mkdir(parents=True)
        (d / ".config/quickshell/rice-lockscreen/shell.qml").write_text("")
        (d / ".config/rice/lock.json").write_text('{"style": "classic", "d_look": "line", "background": "color"}')
        if engine:
            (d / ".config/rice/engine").write_text(engine + "\n")
        act = {"ok": 'touch "$A"; sleep 0.3; rm -f "$A"; exit 0', "crash": 'touch "$A"; sleep 0.3; exit 134', "dead": "exit 1",
               "keys": 'touch "$A" "$HOME/.cache/rice/lock-fallback"; sleep 0.3; exit 3'}
        for path, who, what in ((".local/bin/rice-settings-rs", "rust", rust), ("sys/qs", "qs", qs), ("sys/hyprlock", "hyprlock", "ok")):
            if what:
                f = d / path
                f.write_text('#!/bin/sh\nA="$HOME/.cache/rice/lock-active"\necho %s >>"$HOME/log"\n%s\n' % (who, act[what] if who != "hyprlock" else "exit 0"))
                f.chmod(0o755)
        if pam:
            (d / ".local/bin/rice-pam").write_text("#!/bin/sh\n")
            (d / ".local/bin/rice-pam").chmod(0o755)
        for t in ("bash", "sh", "env", "touch", "sleep", "rm", "pgrep", "python3"):
            r = subprocess.run(["which", t], capture_output=True, text=True).stdout.strip()
            if r:
                os.symlink(r, d / "sys" / t)
        env = {"HOME": str(d), "PATH": str(d / "sys"), "LANG": "C.UTF-8"}
        subprocess.run([sys.executable, str(ROOT / "bin/rice-lock"), "now"], env=env, timeout=40, stderr=subprocess.DEVNULL)
        got = (d / "log").read_text().split() if (d / "log").exists() else []
        left = [f for f in ("lock-active", "lock-fallback") if (d / ".cache/rice" / f).exists()]
        if got != want or left:
            bad.append("%s: %s, not %s %s" % (name, got, want, left))


run("Quickshell", "ok", "ok", "", ["qs"])
run("Rust", "ok", "ok", "rust", ["rust"])
run("Rust stops", "crash", "ok", "rust", ["rust", "qs"])
run("Rust never locks", "dead", "ok", "rust", ["rust", "qs"])
run("Rust has no keyboard", "keys", "ok", "rust", ["rust", "qs"])
run("both stop", "crash", "crash", "rust", ["rust", "qs", "hyprlock"])
run("Quickshell never locks", "ok", "dead", "", ["qs", "hyprlock"])
run("no Quickshell", "ok", "", "rust", ["rust"])
run("no rice-pam", "ok", "ok", "rust", ["qs"], pam=False)
run("nothing at all", "", "", "rust", ["hyprlock"])

# a service that is not there is never a yes, and no answer is not one either
for a in (["no-such-service-%d" % os.getpid()], ["other"]):
    p = subprocess.run([sys.executable, str(ROOT / "bin/rice-pam"), *a], stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=30)
    if "END 0" in p.stdout or not p.stdout.strip().split("\n")[-1].startswith("END "):
        bad.append("rice-pam %s: %r" % (a, p.stdout))
if subprocess.run([sys.executable, str(ROOT / "bin/rice-pam"), "../x"], stdin=subprocess.DEVNULL, capture_output=True).returncode == 0:
    bad.append("rice-pam takes a path for a name")
print("\n".join(bad) if bad else "lock: 10 ways, and PAM says no when it should")
sys.exit(1 if bad else 0)
