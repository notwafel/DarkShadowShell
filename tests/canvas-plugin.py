"""Test the plugin installer without loading a compositor."""
import json
import os
from pathlib import Path
import runpy
import subprocess
import tempfile
from unittest.mock import patch

helper = runpy.run_path(str(Path(__file__).resolve().parents[1] / "bin/rice-canvas-plugin"))
sync = helper["sync"]
version = "efb50993780079460b0cbed1363e2166a2de1d9f"

with tempfile.TemporaryDirectory() as temp:
    home = Path(temp)
    src = home / ".local/share/rice/hypr-canvas"
    src.mkdir(parents=True)
    for name in ("canvas.hpp", "canvas.cpp", "main.cpp"):
        (src / name).write_text(name)
    state = home / ".config/rice/infinite.state"
    state.parent.mkdir(parents=True)
    cache = home / ".cache/rice/hypr-canvas"
    builds = []
    calls = []
    fail = False
    load_result = "ok"
    original = None
    running = "0.57.1"
    headers = running

    def command(*args):
        calls.append(args)
        if args == ("hyprctl", "-j", "version"):
            return json.dumps({"commit": version, "version": running})
        if args == ("hyprctl", "-j", "instances"):
            return json.dumps([{"instance": "test"}])
        if args == ("pkg-config", "--modversion", "hyprland"):
            return headers
        if args[0] == "pkg-config":
            return ""
        if args[:2] == ("hyprctl", "eval"):
            wanted(1 if args[-1] == "RiceInfinite.finish_build(true)" else 0)
            return "ok"
        if args[0] == "notify-send":
            return "42"
        if args[0] == "c++":
            assert "on=0" in state.read_text()
            assert not list(cache.glob("session-*"))
            builds.append(args)
            if fail:
                raise subprocess.CalledProcessError(1, args)
            Path(args[-1]).write_text("library")
        if args[:3] == ("hyprctl", "plugin", "load"):
            return "ok" if original and Path(args[-1]) == original else load_result
        return "ok"

    with (patch.dict(os.environ, {"HYPRLAND_INSTANCE_SIGNATURE": "test"}),
          patch("pathlib.Path.home", return_value=home),
          patch("platform.machine", return_value="x86_64"),
          patch.dict(sync.__globals__, {"command": command})):
        def wanted(value):
            state.write_text(f"on={value}\nsig=test\n")

        wanted(1)
        sync()
        original, = cache.glob("canvas-*.so")
        sync()
        assert len(builds) == 1
        notices = [args[-2] for args in calls if args[0] == "notify-send"]
        assert notices == ["Building canvas zoom", "Canvas zoom is ready"]
        wanted(0)
        sync()
        assert ("hyprctl", "plugin", "unload", str(original)) in calls

        wanted(1)
        sync()
        assert len(builds) == 1
        marker, = cache.glob("session-*")
        (src / "main.cpp").write_text("changed")
        calls.clear()
        fail = True
        try:
            sync()
        except subprocess.CalledProcessError:
            pass
        else:
            raise AssertionError("failed compilation must propagate")
        assert list(cache.glob("canvas-*.so")) == [original]
        assert not marker.exists() and "on=0" in state.read_text()
        assert ("hyprctl", "plugin", "unload", str(original)) in calls
        assert calls[-1] == ("hyprctl", "eval", "RiceInfinite.finish_build(false)")
        wanted(1)

        fail = False
        load_result = "plugin could not be loaded"
        try:
            sync()
        except ValueError:
            pass
        else:
            raise AssertionError("Hyprland rejection must propagate")
        assert original.exists() and not marker.exists()
        assert calls[-1] == ("hyprctl", "eval", "RiceInfinite.finish_build(false)")
        wanted(1)

        calls.clear()
        sync()
        assert not any(args[:3] == ("hyprctl", "plugin", "load") for args in calls)
        load_result = "ok"
        sync(prepare=True)
        assert not original.exists()
        assert len(list(cache.glob("canvas-*.so"))) == 1
        assert len(builds) == 3

        running = "0.57.2"
        try:
            sync()
        except ValueError as exc:
            assert "Restart Hyprland" in str(exc)
        else:
            raise AssertionError("running and installed Hyprland must match before compiling")
        assert len(builds) == 3
        headers = running
        sync()
        assert len(builds) == 4

        wanted(0)
        sync()
        (src / "main.cpp").write_text("new update")
        calls.clear()
        sync(prepare=True)
        assert len(builds) == 5
        assert "on=0" in state.read_text()
        assert not any(args[:2] == ("hyprctl", "eval") or args[:3] == ("hyprctl", "plugin", "load")
                       for args in calls)
        wanted(1)
        sync()
        assert len(builds) == 5

print("canvas plugin cache, build failures, and load/unload verified")
