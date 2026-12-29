#!/usr/bin/env python3
"""The desktop reloads with the tray watcher already running and leaves it running."""
import os
from pathlib import Path
import subprocess
import tempfile


root = Path(__file__).resolve().parents[1]
installer = (root / "install.sh").read_text()
apps_step = installer[installer.index("step_apps() {"):installer.index("copy_bins() {")]
assert (
    apps_step.index('copy_tree "$ROOT/quickshell/rice-tray"')
    < apps_step.index('t "$BIN/rice-desktop" tray')
    < apps_step.index('t "$BIN/rice-desktop" stop')
)

with tempfile.TemporaryDirectory() as temp:
    home = Path(temp)
    user_bin = home / ".local/bin"
    user_bin.mkdir(parents=True)
    (home / ".config/quickshell/rice-tray").mkdir(parents=True)
    (home / ".config/quickshell/rice-tray/shell.qml").touch()

    def stub(name, script):
        path = user_bin / name
        path.write_text("#!/bin/sh\n" + script)
        path.chmod(0o755)

    stub("setsid", 'shift\nexec "$@"\n')
    stub("flock", 'shift 3\nexec "$@"\n')
    stub("pkill", "exit 0\n")
    stub("timeout", 'shift\nexec "$@"\n')
    stub("rice-running", '''
case "$1:$2" in
  rice-tray:) test -e "$HOME/watcher" ;;
  rice-desktop:kill) echo desktop-stop >>"$HOME/events" ;;
  *) exit 1 ;;
esac
''')
    stub("qs", '''
case "$1" in
  -n) echo tray-start >>"$HOME/events"; touch "$HOME/watcher" ;;
  -p) if [ -e "$HOME/watcher" ]; then echo true; fi ;;
  *) exit 1 ;;
esac
''')
    stub("rice-desktop", 'echo desktop-start >>"$HOME/events"\n')

    env = {**os.environ, "HOME": str(home), "PATH": f"{user_bin}:{os.environ['PATH']}", "RICE_FORCE_SHELL": "1"}
    for mode in ("tray", "restart", "restart", "stop"):
        subprocess.run(["bash", str(root / "bin/rice-desktop"), mode], env=env, check=True, timeout=10)
    assert (home / "events").read_text().splitlines() == [
        "tray-start", "desktop-stop", "desktop-start", "desktop-stop", "desktop-start", "desktop-stop",
    ]

    (home / "events").unlink()
    (home / "watcher").unlink()
    stub("rice-trayd", 'echo native-start >>"$HOME/events"; touch "$HOME/native"\n')
    stub("gdbus", 'if [ -e "$HOME/native" ]; then echo "(true,)"; else echo "(false,)"; fi\n')
    for mode in ("tray", "restart", "restart", "stop"):
        subprocess.run(["bash", str(root / "bin/rice-desktop"), mode], env=env, check=True, timeout=10)
    assert (home / "events").read_text().splitlines() == [
        "native-start", "desktop-stop", "desktop-start", "desktop-stop", "desktop-start", "desktop-stop",
    ]

print("tray: kept across desktop restarts")
