#!/usr/bin/env python3
"""Every function the QML files call is one the Rust engine has, JavaScript has, or the files make themselves. (A screenshot could
be chosen but not saved in Rust: saveToFile was not there, and nothing that only looks at the windows could see it.)"""
import collections
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
src = "".join(f.read_text() for f in (ROOT / "rust/settings/src").iterdir() if f.suffix in (".rs", ".js"))
have = set(re.findall(r"[A-Za-z_]\w*", src))
have |= set("""push pop shift unshift slice splice map filter forEach find findIndex some every reduce join split concat indexOf lastIndexOf
includes sort reverse keys values entries assign parse stringify abs min max round floor ceil pow sqrt sin cos tan atan2 atan hypot sign random
log exp test exec match replace replaceAll substring substr trim padStart padEnd startsWith endsWith charAt charCodeAt codePointAt fromCharCode
fromCodePoint toUpperCase toLowerCase toString toFixed toPrecision toExponential repeat getTime getDay getDate getMonth getFullYear getHours
getMinutes getSeconds getMilliseconds setDate setMonth setHours setMinutes setSeconds setFullYear toISOString now UTC fill flat flatMap from of
isArray isInteger call apply bind has get set add delete clear localeCompare normalize hasOwnProperty fromEntries getTimezoneOffset trunc cbrt
search getUTCDate getUTCDay getUTCFullYear setUTCDate""".split())
# small Python programs inside the files, and a function that a caller may hand over
have |= set("dirname expanduser float flock loads makedirs quote onCancel".split())
calls = collections.defaultdict(set)
for d in (ROOT / "quickshell").iterdir():
    for f in list(d.rglob("*.qml")) + list(d.rglob("*.js")):
        if d.name in ("rice-tray", "rice-rescue", "hyprquickpaper"):
            continue                                    # (these are always Quickshell)
        t = re.sub(r'//[^\n"]*\n', "\n", f.read_text())
        for p in (r"function\s+(\w+)", r"signal\s+(\w+)", r"property\s+\w+(?:<\w+>)?\s+(\w+)", r"(\w+)\s*[:=]\s*(?:function|\()"):
            have |= set(re.findall(p, t))
        for m in re.findall(r"\.(\w+)\s*\(", t):
            calls[m].add(f.name)
bad = ["%s (%s)" % (m, ", ".join(sorted(f)[:4])) for m, f in sorted(calls.items()) if m not in have]
print("\n".join("the Rust engine does not have " + b for b in bad) if bad else "rust: %d functions are all there" % len(calls))
sys.exit(1 if bad else 0)
