#!/usr/bin/env python3
"""Exercise the launcher filename cache from the same CLI the desktop uses."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

finder = Path(__file__).resolve().parents[1] / "bin/rice-find"

with tempfile.TemporaryDirectory() as tmp:
    home = Path(tmp)
    env = dict(os.environ, HOME=tmp)

    def call(*args):
        return json.loads(subprocess.check_output([sys.executable, finder, *args], env=env))

    docs = home / "Docs"
    docs.mkdir()
    exact = docs / "ŁÓDŹ"
    exact.touch()
    prefix = home / "łódź notes"
    prefix.mkdir()
    hidden = home / ".private"
    hidden.mkdir()
    (hidden / "łódź secret").touch()

    assert call("index") is True
    assert call("index") is False
    assert [r["path"] for r in call("files", "łódź")] == [str(exact), str(prefix)]
    assert call("files", "łódź")[1]["dir"] is True

    exact.unlink()
    replacement = docs / "łódź replacement"
    replacement.touch()
    assert [r["path"] for r in call("files", "łódź")] == [str(prefix)]
    db = home / ".cache/rice/launcher-files.sqlite"
    os.utime(db, (0, 0))
    assert call("index") is True
    assert [r["path"] for r in call("files", "łódź")] == [str(prefix), str(replacement)]
    assert call("files", "%_") == []

print("launcher file index: ok")
