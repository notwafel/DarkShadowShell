#!/usr/bin/env python3
"""install/lua.sums: the sha256 of every version of lua/*.lua the shell ever shipped, so an update can tell its own old file
from one you changed (install.sh, copy_lua). Run with --write after a change in lua/ (it wants the whole git history)."""
import glob, hashlib, os, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SUMS = os.path.join(ROOT, "install", "lua.sums")


def now():
    return {hashlib.sha256(open(p, "rb").read()).hexdigest() + "  " + os.path.basename(p) for p in glob.glob(ROOT + "/lua/*.lua")}


def git(*a):
    return subprocess.run(["git", "-C", ROOT, *a], capture_output=True).stdout


def old():
    out = set()
    for p in sorted(glob.glob(ROOT + "/lua/*.lua")):
        rel = "lua/" + os.path.basename(p)
        for c in git("log", "--all", "--format=%H", "--", rel).decode().split():
            data = git("show", c + ":" + rel)
            if data:
                out.add(hashlib.sha256(data).hexdigest() + "  " + os.path.basename(p))
    return out


have = set(open(SUMS).read().splitlines()) if os.path.exists(SUMS) else set()
if "--write" in sys.argv:
    have |= now() | old()
    open(SUMS, "w").write("\n".join(sorted(have, key=lambda l: (l[66:], l))) + "\n")
    print(len(have), "versions written")
    sys.exit(0)
missing = now() - have
for m in missing:
    print("BAD not in install/lua.sums:", m[66:], "(python3 tests/luasums.py --write)")
print("ok  every lua file of this version is known to the installer" if not missing else "")
sys.exit(1 if missing else 0)
