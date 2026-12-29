#!/usr/bin/env python3
"""Wayland layer tracing only counts rendered submissions on the correct surface."""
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
