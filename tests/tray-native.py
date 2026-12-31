#!/usr/bin/env python3
"""Run inside dbus-run-session to exercise the tray registry on a fresh bus."""
from pathlib import Path
import subprocess
import sys
import time

root = Path(__file__).resolve().parents[1]
watcher = "org.kde.StatusNotifierWatcher"
ready = "org.darkshadowshell.Tray"
bus = "org.freedesktop.DBus"


def call(dest, path, method, *args):
    return subprocess.check_output(
        ["gdbus", "call", "--session", "--dest", dest, "--object-path", path,
         "--method", method, *args], text=True, timeout=3,
    ).strip()


def tray(method, *args):
    return call(watcher, "/StatusNotifierWatcher", method, *args)


def prop(name):
    return tray("org.freedesktop.DBus.Properties.Get", watcher, name)


with subprocess.Popen([sys.executable, str(root / "bin/rice-trayd")]) as daemon:
    try:
        for _ in range(50):
            if call(bus, "/org/freedesktop/DBus", bus + ".NameHasOwner", ready) == "(true,)":
                break
            assert daemon.poll() is None, "native watcher exited"
            time.sleep(0.02)
        else:
            raise AssertionError("native watcher did not start")

        assert prop("IsStatusNotifierHostRegistered") == "(<true>,)"
        assert prop("ProtocolVersion") == "(<0>,)"
        assert prop("RegisteredStatusNotifierItems") == "(<@as []>,)"
        for _ in range(2):
            assert tray(watcher + ".RegisterStatusNotifierItem", ready) == "()"
        assert prop("RegisteredStatusNotifierItems") == "(<['org.darkshadowshell.Tray/StatusNotifierItem']>,)"

        # Transient clients represent the visual host restarting and an app disconnecting.
        # The registry keeps the preexisting item, but drops the one exported by the transient app.
        assert tray(watcher + ".RegisterStatusNotifierHost", ready) == "()"
        assert tray(watcher + ".RegisterStatusNotifierItem", "/OtherItem") == "()"
        assert tray(watcher + ".RegisterStatusNotifierItem", "invalid/no-such-item") == "()"
        for _ in range(50):
            if prop("RegisteredStatusNotifierItems") == "(<['org.darkshadowshell.Tray/StatusNotifierItem']>,)":
                break
            time.sleep(0.02)
        else:
            raise AssertionError("disconnected item remained in registry")
    finally:
        if daemon.poll() is None:
            daemon.terminate()
            daemon.wait(timeout=3)

print("tray-native: registration, deduplication and client disconnects")
