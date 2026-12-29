#!/usr/bin/env python3
"""rice-hud, the keys on your screen: a gamepad alone does not count as "it can read", "Allow" works while the reader runs already,
and only the keys you chose come through"""
import importlib.machinery
import importlib.util
import os
import struct
import subprocess
import sys
import tempfile
import threading
import time

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
home = tempfile.mkdtemp(prefix="hud-")
os.environ["HOME"] = home


def load():
    ld = importlib.machinery.SourceFileLoader("hud", root + "/bin/rice-hud")
    m = importlib.util.module_from_spec(importlib.util.spec_from_loader("hud", ld))
    ld.exec_module(m)
    return m


h = load()
# what the kernel says a device can do
real = open
caps = {"event0": "10000 0", "event1": "402000007 ff803078f800d001 feffffdfffefffff fffffffffffffffe", "event2": "7fdb000000000000 0 0 0 0", "event3": "1f0000 0 0 0 0"}


def fake(p, *a, **k):
    for e, c in caps.items():
        if str(p) == "/sys/class/input/%s/device/capabilities/key" % e:
            import io
            return io.StringIO(c + "\n")
    return real(p, *a, **k)


h.open = fake
assert [h.types("/dev/input/event%d" % i) for i in range(4)] == [False, True, False, False]

d = tempfile.mkdtemp()
pad, kb = d + "/event2", d + "/event1"
for f in (pad, kb):
    os.mkfifo(f)
os.chmod(kb, 0)
h.boards = lambda: [pad, kb]
access = h.os.access
if os.getuid() == 0:                 # root may read all: pretend
    locked = {kb}
    h.os = type("O", (), {n: getattr(os, n) for n in dir(os)})
    h.os.access = staticmethod(lambda p, m: p not in locked and access(p, m))
assert h.can_read() is False, "a gamepad is not a keyboard"

# "Allow" while it runs: with the group it starts again with it
ran = []


class Gone(Exception):
    pass


def ex(f, a):
    ran.append(a)
    raise Gone


asked = [0]


def member():
    asked[0] += 1
    return asked[0] > 1              # the first look: not yet


h.sg_works, h.in_group = member, lambda now: False
h.os.execvp = staticmethod(ex) if os.getuid() == 0 else ex
try:
    h.keys(["44", "45"])
except Gone:
    pass
assert ran and ran[0][:3] == ["sg", "input", "-c"] and ran[0][3].endswith("keys 44 45"), ran

# only your keys come through (a program of its own reads a keyboard made of a pipe)
code = r"""
import importlib.machinery, importlib.util, sys
sys.dont_write_bytecode = True
ld = importlib.machinery.SourceFileLoader("hud", sys.argv[1]); m = importlib.util.module_from_spec(importlib.util.spec_from_loader("hud", ld)); ld.exec_module(m)
m.boards = lambda: [sys.argv[2]]
m.types = lambda p: True
m.keys(["44", "45"])
"""
os.chmod(kb, 0o600)
p = subprocess.Popen([sys.executable, "-c", code, root + "/bin/rice-hud", kb], stdout=subprocess.PIPE, text=True)
got = []
threading.Thread(target=lambda: [got.append(x.strip()) for x in p.stdout], daemon=True).start()
w = os.open(kb, os.O_RDWR)
time.sleep(1.2)
for c, v in ((44, 1), (30, 1), (44, 2), (30, 0), (44, 0), (45, 1)):
    os.write(w, struct.pack("llHHi", 0, 0, 1, c, v))
end = time.time() + 5
while time.time() < end and len(got) < 4:
    time.sleep(0.05)
p.kill()
assert got == ["ready", "44 1", "44 0", "45 1"], got
print("hud: ok")
