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
    {"index": 23, "mute": True, "properties": {"application.process.id": "100"}},
]
with patch.object(module, "belongs_to", side_effect=lambda pid, owner: pid in (owner, owner + 1)):
    assert module.player_streams(streams, 100) == [10]
    assert module.player_streams(streams, 999) == []
    browser = {"index": 24, "properties": {"application.process.id": "501", "application.id": "org.mozilla.firefox"}}
    assert module.player_streams(streams + [browser], 999, "org.mozilla.firefox.desktop") == [24]
    assert module.player_streams(streams + [browser], 100, "org.mozilla.firefox") == [10]
    assert module.player_streams(streams + [{"index": 22, "properties": {"application.process.id": "101"}}], 100) == [10, 22]

assert module.sink_monitors([
    {"index": 1, "name": "speakers", "monitor_source": "speakers-output.monitor"},
    {"index": 2, "name": "headset", "monitor_source": 4},
    {"index": 3},
]) == {1: "speakers-output.monitor", 2: "headset.monitor"}

meter = module.Meter()
silent = [0] * (module.BLOCK_BYTES // 2)
assert meter.frame(silent, 0) == (0, 0, 0, 0)
bass = [round(14000 * math.sin(2 * math.pi * 90 * i / module.RATE)) for i in range(len(silent))]
levels = meter.frame(bass, 1)
assert levels[0] > levels[2], levels
assert all(meter.frame(silent, 0)[0] < levels[0] for _ in range(3))
for _ in range(20):
    levels = meter.frame(silent, 0)
assert levels == (0, 0, 0, 0), levels
quiet, loud = module.Meter(), module.Meter()
quiet.frame([sample // 4 for sample in bass], 2)
loud.frame(bass, 2)
assert quiet.bars == loud.bars, (quiet.bars, loud.bars)
mixed = [a + round(4500 * math.sin(2 * math.pi * 1600 * i / module.RATE)) for i, a in enumerate(bass)]
mixed_bars = module.Meter().frame(mixed, 2)
assert len(set(mixed_bars)) >= 3 and mixed_bars != loud.bars, mixed_bars
assert module.loudest([quiet, loud], 2) == loud.bars
assert module.loudest([loud, quiet], 2) == loud.bars
assert module.loudest([quiet, loud], 2.2) == module.SILENT
print("island beat: loudest player stream, stale samples, bass response and silence")
