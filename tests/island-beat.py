#!/usr/bin/env python3
"""The island only meters its player and updates on changes in audio level."""
import importlib.machinery
import importlib.util
import math
from pathlib import Path
import sys
from unittest.mock import patch

sys.dont_write_bytecode = True
root = Path(__file__).resolve().parents[1]
loader = importlib.machinery.SourceFileLoader("island_beat", str(root / "bin/rice-island-beat"))
module = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
loader.exec_module(module)

streams = [
    {"index": 10, "properties": {"application.process.id": "100", "media.role": "music"}},
    {"index": 20, "properties": {"application.process.id": "101", "media.role": "communication"}},
    {"index": 21, "properties": {"application.process.id": "500", "media.role": "music"}},
]
with patch.object(module, "belongs_to", side_effect=lambda pid, owner: pid in (owner, owner + 1)):
    assert module.pick_stream(streams, 100) == 10
    assert module.pick_stream(streams, 999) is None
    assert module.pick_stream(streams + [{"index": 22, "properties": {"application.process.id": "101"}}], 100) is None

meter = module.Meter()
silent = [0] * (module.BLOCK_BYTES // 2)
assert meter.frame(silent) == (0, 0, 0, 0)
bass = [round(14000 * math.sin(2 * math.pi * 90 * i / module.RATE)) for i in range(len(silent))]
levels = meter.frame(bass)
assert levels[0] > levels[2], levels
assert all(meter.frame(silent)[0] < levels[0] for _ in range(3))
for _ in range(20):
    levels = meter.frame(silent)
assert levels == (0, 0, 0, 0), levels
print("island beat: only unambiguous player streams, bass response and decay to silence")
