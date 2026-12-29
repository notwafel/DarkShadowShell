"""Exercise the graphical update choice with fake account and privilege tools."""
import os
from pathlib import Path
import subprocess
import tempfile

SCRIPT = Path(__file__).resolve().parents[1] / "install/lib/input-group.sh"

with tempfile.TemporaryDirectory() as tmp:
    tools = Path(tmp)
    log = tools / "log"
    commands = {
        "id": """case "$1" in
  -un) echo tester ;;
  -nG) if [ -e "$TEST_LOG.removed" ]; then echo users; else echo "$TEST_GROUPS"; fi ;;
  -gn) echo users ;;
esac""",
        "zenity": """printf '%s\n' "$@" >> "$TEST_LOG"; exit "$TEST_ANSWER" """,
        "sudo": """if [ "$2" = true ]; then exit 0; fi; shift; exec "$@" """,
        "gpasswd": """echo "gpasswd $*" >> "$TEST_LOG"; touch "$TEST_LOG.removed" """,
        "groupdel": """echo "groupdel $*" >> "$TEST_LOG" """,
        "getent": """case "$1" in
  group) echo "input:x:987:$TEST_MEMBERS" ;;
  passwd) echo "tester:x:1000:$TEST_GID::/home/tester:/bin/sh" ;;
esac""",
        "grep": """case "$1" in
  -Fxq) exit 0 ;;
  -Eq) [ "$TEST_RULE" = 1 ] ;;
esac""",
        "find": """[ "$TEST_DEVICE" = 0 ] || echo /dev/input/event0""",
        "notify-send": "exit 0",
    }
    for name, body in commands.items():
        path = tools / name
        path.write_text("#!/bin/sh\n" + body + "\n")
        path.chmod(0o755)
    base = dict(os.environ, PATH=f"{tools}:{os.environ['PATH']}", TEST_LOG=str(log),
                WAYLAND_DISPLAY="mock", LC_ALL="pl_PL.UTF-8", TEST_GROUPS="users input",
                TEST_ANSWER="0", TEST_MEMBERS="", TEST_GID="1000", TEST_RULE="0", TEST_DEVICE="0")

    def update(family="arch", **env):
        log.write_text("")
        (tools / "log.removed").unlink(missing_ok=True)
        result = subprocess.run(["bash", str(SCRIPT), family], env={**base, **env},
                                stdin=subprocess.DEVNULL, capture_output=True, text=True, check=True)
        return log.read_text(), result.stdout

    actions, _ = update(TEST_GROUPS="users")
    assert not actions, actions
    actions, _ = update(TEST_ANSWER="1")
    assert "Usuń (rekomendowane)" in actions and "Zostaw" in actions and "gpasswd" not in actions, actions
    actions, output = update()
    assert "gpasswd -d tester input" in actions and "groupdel input" in actions, (actions, output)
    for condition in ({"TEST_MEMBERS": "another"}, {"TEST_GID": "987"},
                      {"TEST_RULE": "1"}, {"TEST_DEVICE": "1"}):
        actions, output = update(**condition)
        assert "gpasswd -d tester input" in actions and "groupdel" not in actions, (actions, output)
    actions, output = update("nixos")
    assert "nixos-rebuild switch" in output and "gpasswd" not in actions, (actions, output)

print("input-group: ok")
