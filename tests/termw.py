#!/usr/bin/env python3
"""rice-termw, the terminal of the Terminal widget: what programs write lands in the right place, keys arrive, it stands still when no one
looks and leaves nothing running; and there is none on the lock screen"""
import importlib.machinery
import importlib.util
import json
import os
import re
import subprocess
import sys
import tempfile
import threading
import time

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
home = tempfile.mkdtemp(prefix="termw-")
os.environ.update(HOME=home, LC_ALL="C.UTF-8")
me = root + "/bin/rice-termw"
ld = importlib.machinery.SourceFileLoader("termw", me)
m = importlib.util.module_from_spec(importlib.util.spec_from_loader("termw", ld))
ld.exec_module(m)


def screen(*parts, cols=20, rows=5):
    t = m.Term(cols, rows)
    for p in parts:
        t.feed(p)
    return t


def lines(t):
    return ["".join(ln[0]).rstrip() for ln in t.buf]


assert lines(screen("ab\r\ncd\x1b[1;5Hx\x1b[Ky\x1b[3;1H\x1b[31mred")) == ["ab  xy", "cd", "red", "", ""]
assert lines(screen("0123456789" * 3))[:2] == ["01234567890123456789", "0123456789"], "a long line goes on in the next one"
t = screen("".join("%d\r\n" % i for i in range(9)))
assert lines(t) == ["5", "6", "7", "8", ""] and ["".join(h[0]).strip() for h in t.hist] == ["0", "1", "2", "3", "4"], "it scrolls and remembers"
assert lines(screen("a\r\nb\r\nc\r\nd\r\ne\x1b[2;4r\x1b[4;1H\n\x1b[r"))[:5] == ["a", "c", "d", "", "e"], "a scroll region"
assert lines(screen("abcdef\x1b[1;3H\x1b[2P\x1b[1@X"))[0] == "abXef"
t = screen("main\x1b[?1049h\x1b[2J\x1b[Hsecond")
assert lines(t)[0] == "second"
t.feed("\x1b[?1049l")
assert lines(t)[0] == "main" and t.x == 4, "back from the second screen"
t = screen("\x1b", "[3", "1mhi\x1b]0;a ti", "tle\x07!")
assert lines(t)[0] == "hi!" and t.row(0)["t"].startswith('<font color="%s">hi' % m.PALETTE[1]), "pieces that come one by one"
assert "&lt;b&gt;&amp;" in screen("<b>&").row(0)["t"], "what a program writes is never markup"
r = screen("\x1b[38;2;1;2;3mA\x1b[0m   B\x1b[48;5;196m \x1b[7mC").row(0)
assert "#010203" in r["t"] and "&nbsp;" in r["t"] and r["b"][0] == [5, 1, "#ff0000"], r
r = screen("┌──┐█⣿語\x1b(0qx").row(0)
assert [e[:3] for e in r["l"]] == [[0, 1, 2 << 1 | 64], [1, 2, 1 | 4], [3, 1, 1 | 64], [4, 1, 0x2588], [5, 1, 0x28ff], [8, 1, 5], [9, 1, 80]], r["l"]
assert r["o"][0][0] == 6 and r["o"][0][3] == 2
t = screen("\x1b[6n\x1b[c\x1b]11;?\x07")
assert t.reply.startswith(b"\x1b[1;1R\x1b[?62;22c\x1b]11;rgb:")
t = screen("one\r\ntwo\r\nthree")
t.resize(10, 2)
assert lines(t) == ["two", "three"]


class Run:
    def __init__(self, cmd, cols=60, rows=8):
        self.p = subprocess.Popen([sys.executable, me, "run", str(cols), str(rows)] + ([cmd] if cmd else []), stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
        self.rows, self.x = {}, None
        threading.Thread(target=self.read, daemon=True).start()

    def read(self):
        for ln in self.p.stdout:
            j = json.loads(ln)
            self.x = j.get("x", self.x)
            for k, v in j.get("r", {}).items():
                self.rows[int(k)] = re.sub("<[^>]*>", "", v.get("t", "")).replace("&nbsp;", " ")

    def say(self, o):
        self.p.stdin.write(json.dumps(o) + "\n")
        self.p.stdin.flush()

    def wait(self, f, what):
        end = time.time() + 10
        while time.time() < end:
            if f():
                return
            time.sleep(0.05)
        raise AssertionError((what, self.rows, self.x))


r = Run("cat")
r.say({"k": "hej"})
r.say({"key": "enter"})
r.wait(lambda: r.rows.get(1) == "hej", "what you type arrives, and comes back")
r.say({"k": "\x04"})
r.wait(lambda: r.x == 0, "it ends")
r.p.stdin.close()
r.p.wait(5)

r = Run("nosuchprogramhere")
r.wait(lambda: r.x == 127, "a program that is not there says so")
r.p.stdin.close()

r = Run("echo $$; while :; do sleep 0.1; done")
r.wait(lambda: (r.rows.get(0) or "").strip().isdigit(), "it says its number")
pid = r.rows[0].strip()


def state():
    try:
        with open("/proc/%s/stat" % pid) as f:
            return f.read().rsplit(")", 1)[1].split()[0]
    except OSError:
        return ""


r.say({"sleep": 1})
r.wait(lambda: state() == "T", "it stands still")
r.say({"sleep": 0})
r.wait(lambda: state() in ("S", "R"), "it goes on")
r.p.stdin.close()                                        # the shell is gone
r.wait(lambda: state() in ("", "Z"), "nothing is left running")

ds = lambda *a: subprocess.run([sys.executable, root + "/bin/desktop-set", *a], capture_output=True, text=True)
ds("widget", "term", "on")
ds("wset", "term", "cmd", "btop\n")
ds("wset", "term", "px", "99")
ds("term-fav", "add", "watch date")
ds("term-fav", "add", "watch date")
ds("wset", "count", "cmd", "x")
st = json.loads(ds("state").stdout)
assert st["widgets"]["term"] == {"enabled": True, "cmd": "btop", "px": 28} and st["termFavs"] == ["watch date"] and "cmd" not in st["widgets"]["count"], st["widgets"]["term"]
ds("wset", "term", "cmd", "")
assert json.loads(ds("state").stdout)["widgets"]["term"]["cmd"] == "", "your shell"
read = lambda p: open(root + "/" + p, encoding="utf-8").read()
assert "term" not in re.search(r"readonly property var ids: \[(.*?)\]", read("quickshell/rice-desktop/LockWidgets.qml"), re.S).group(1)
assert '"term"' not in read("bin/rice-lock") and read("quickshell/rice-desktop/LockDesk.qml").count("!w.term") == 2, "no terminal on the lock screen"
print("termw: ok")
