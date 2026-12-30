#!/usr/bin/env python3
"""V9.8.5: choosing something in the clipboard history does not wait for wl-copy, which stays behind and keeps its output open"""
import os
import subprocess
import sys
import tempfile
import time

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
d = tempfile.mkdtemp(prefix="clip-")
os.makedirs(d + "/bin")
for n, t in {"wl-copy": "cat > \"$D/copied\"; sleep 6 &", "cliphist": "case \"$*\" in *decode*) cat > /dev/null; printf 'one\\0two' ;; *) printf '7\\tone\\n' ;; esac",
             "wtype": "echo pasted > \"$D/pasted\""}.items():
    with open(d + "/bin/" + n, "w") as f:
        f.write("#!/bin/sh\n" + t + "\n")
    os.chmod(d + "/bin/" + n, 0o755)
env = dict(os.environ, HOME=d, D=d, PATH=d + "/bin:" + os.environ["PATH"], PYTHONDONTWRITEBYTECODE="1")
for a, want in ((["copy", "7"], b"one\0two"), (["copy-text", "--za\u017c\u00f3\u0142\u0107"], "--za\u017c\u00f3\u0142\u0107".encode())):
    t0 = time.time()
    subprocess.run([sys.executable, root + "/bin/rice-clip"] + a, env=env, check=True, timeout=20, stdout=subprocess.DEVNULL)
    took = time.time() - t0
    assert took < 2, "%s took %.1f s" % (a[0], took)
    with open(d + "/copied", "rb") as f:
        assert f.read() == want, a
    end = time.time() + 5
    while not os.path.exists(d + "/pasted") and time.time() < end:
        time.sleep(0.05)
    os.remove(d + "/pasted")
print("clip: ok")
