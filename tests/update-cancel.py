#!/usr/bin/env python3
"""A foreground installer interruption lets the package manager release its own lock."""
import os
from pathlib import Path
import signal
import subprocess
import tempfile
import time

root = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as temp:
    temp = Path(temp)
    pacman = temp / "pacman"
    pacman.write_text("""#!/usr/bin/env python3
import os
from pathlib import Path
import signal
import sys
import time

lock = Path(os.environ["TEST_LOCK"])
def stop(*_):
    time.sleep(0.10)
    lock.unlink()
    print("Transaction released", flush=True)
    sys.exit(130)

signal.signal(signal.SIGINT, stop)
lock.touch()
while True:
    signal.pause()
""")
    pacman.chmod(0o755)
    lock = temp / "db.lck"
    log = temp / "install.log"
    env = {**os.environ, "PATH": f"{temp}:{os.environ['PATH']}", "TEST_LOCK": str(lock), "LOG": str(log)}
    for fn, tty in (("live", "1"), ("task", "0"), ("task", "1")):
        log.write_text("")
        child = subprocess.Popen(
            ["bash", "-c", 'source "$1"; IS_TTY="$2"; trap "exit 130" INT; "$3" test pacman -Syu; echo resumed',
             "_", str(root / "install/lib/ui.sh"), tty, fn],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, env=env, start_new_session=True,
        )
        try:
            until = time.monotonic() + 3
            while not lock.exists() and child.poll() is None and time.monotonic() < until:
                time.sleep(0.01)
            assert lock.exists(), (fn, child.poll(), child.communicate(timeout=1)[0], log.read_text())
            os.killpg(child.pid, signal.SIGINT)
            out, _ = child.communicate(timeout=5)
            assert child.returncode == 130 and "resumed" not in out
            assert not lock.exists() and "Transaction released" in log.read_text()
        finally:
            if child.poll() is None:
                os.killpg(child.pid, signal.SIGTERM)
                child.wait(timeout=3)

print("update-cancel: interrupted foreground and installer jobs release the package lock")
