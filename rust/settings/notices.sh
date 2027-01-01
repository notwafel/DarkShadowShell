#!/usr/bin/env bash
# rust/settings/notices.sh: writes CRATES.md, what the program is made of and under which licence
cd "$(dirname "$0")" || exit 1
{ echo "# What rice-settings-rs is made of"; echo; echo "| Crate | Version | Licence | Where |"; echo "|---|---|---|---|"
cargo metadata --format-version 1 --filter-platform x86_64-unknown-linux-gnu | python3 -c '
import json,sys
m=json.load(sys.stdin); used={n["id"] for n in m["resolve"]["nodes"]}
for p in sorted((p for p in m["packages"] if p["id"] in used and p["source"]), key=lambda p: p["name"]): print("| %s | %s | %s | %s |" % (p["name"], p["version"], p["license"] or "see the crate", p["repository"] or ""))'
echo; echo "rquickjs-sys brings QuickJS-ng with it (MIT, https://github.com/quickjs-ng/quickjs): it runs the JavaScript in the QML files."; echo; echo "protocols/ has two Wayland protocols of Hyprland (BSD-3-Clause, https://github.com/hyprwm/hyprland-protocols): the pictures of windows and the focus grab. Their licences are at the top of the files."; } >CRATES.md
