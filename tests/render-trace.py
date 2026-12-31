#!/usr/bin/env python3
"""Wayland layer tracing only counts rendered submissions on the correct surface."""
from collections import Counter
from contextlib import redirect_stdout
from io import StringIO
import importlib.machinery
import importlib.util
from pathlib import Path
import sys

sys.dont_write_bytecode = True
root = Path(__file__).resolve().parents[1]
loader = importlib.machinery.SourceFileLoader("render_trace", str(root / "bin/rice-render-trace"))
module = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
loader.exec_module(module)
trace = module.Trace()

for line in (
    '[  10.1]  -> zwlr_layer_shell_v1@7.get_layer_surface(new id zwlr_layer_surface_v1@21, wl_surface@20, wl_output@8, 2, "rice-bar")',
    '[  10.2]  -> zwlr_layer_surface_v1@21.set_size(0, 520)',
    '[  10.2] {Default Queue} zwlr_layer_surface_v1@21.configure(1, 2560, 520)',
    '[  10.3]  -> wl_surface@20.commit()',
    '[  10.4]  -> wl_surface@20.attach(wl_buffer@50, 0, 0)',
    '[  10.5]  -> wl_surface@20.damage_buffer(0, 0, 50, 50)',
    '[  10.6]  -> wl_surface@20.commit()',
    '[  10.7]  -> wl_surface@20.set_input_region(wl_region@51)',
    '[  10.8]  -> wl_surface@20.commit()',
    '[  10.9] {Default Queue} -> zwlr_layer_shell_v1#7.get_layer_surface(new id zwlr_layer_surface_v1#25, wl_surface#26, nil, 2, "rice-widget")',
    '[  11.0] {Default Queue} -> wl_surface#26.damage(0, 0, 22, 46)',
    '[  11.1] {Default Queue} -> wl_surface#26.commit()',
    '[  11.2] {Default Queue} -> wl_surface#26.attach(nil, 0, 0)',
    '[  11.3] {Default Queue} -> wl_surface#26.commit()',
    '[  11.4] -> wl_surface#26.destroy()',
    '[  11.5] -> wl_surface#26.damage(0, 0, 22, 46)',
    '[  11.6] -> wl_surface#26.commit()',
    '[  11.7] -> xdg_toplevel#71.set_title("private -> wl_surface@20.commit()")',
):
    trace.take(line)

draws, state = trace.snapshot()
bar = ("rice-bar", "20", "8", ("2560", "520"), ("0", "520"))
widget = ("rice-widget", "26", None, None, None)
assert draws == {bar: 1, widget: 1}, draws
assert state == {bar: 2, widget: 1}, state
assert trace.snapshot() == ({}, {})
print("render-trace: layer names, buffer damage, state-only commits and destroyed surfaces")

trace = module.Trace()
trace.take('Quickshell failed to load configuration')
assert trace.status() == "waiting for Wayland protocol traffic"
trace.take('[12:34:56.100000] wl_display#1.delete_id(15)')
assert trace.status() == "Wayland trace active, waiting for rice-* layers"

for line in (
    '\x1b[90m[12:34:56.123456] TID#987 \x1b[0m{Default Queue}  -> \x1b[32mzwlr_layer_shell_v1#7\x1b[0m.get_layer_surface(new id zwlr_layer_surface_v1#25, wl_surface#26, nil, 2, "rice-widget")',
    '[12:34:56.123457] TID#987 {Default Queue} zwlr_layer_surface_v1#25.configure(16, 320, 180)',
    '[12:34:56.123458] TID#987 {Default Queue} -> wl_surface#26.attach(wl_buffer#17, 0, 0)',
    '[12:34:56.123459] TID#987 {Default Queue} -> wl_surface#26.commit()',
):
    trace.take(line)

draws, state = trace.snapshot()
assert draws == {("rice-widget", "26", None, ("320", "180"), None): 1}, draws
assert not state, state
assert trace.status() == "tracked layers idle (0 commits)"
trace.take('[12:34:56.123460] TID#987 {Default Queue} -> wl_surface#26.destroy()')
assert trace.status() == "no active rice-* layers"
print("render-trace: wall-clock timestamps, thread identifiers, terminal colors and startup status")

meter = ("rice-island-beat", "30", "8", ("22", "14"), None)
frames = Counter({bar: 6, meter: 90})
result = StringIO()
with redirect_stdout(result):
    module.report(module.time.monotonic() - 1, frames, Counter(), sort_by="area")
lines = result.getvalue().splitlines()
assert "rice-bar" in lines[0] and "surface-Mpx/s=" in lines[0], lines
assert "rice-island-beat" in lines[1], lines
print("render-trace: sort large layer submissions ahead of tiny frequent meters")
