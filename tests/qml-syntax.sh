#!/usr/bin/env bash
# Every QML file parses (qmllint only for syntax: the Quickshell types are not installed here, so their names are not
# checked). A duplicate property binding is reported here too: the engine refuses that component, so a menu that is
# loaded with the bar (BarPop.qml) takes the whole shell down with it. Needs qmllint (Arch: qt6-declarative); skipped
# when it is not there.
set -Euo pipefail
command -v qmllint >/dev/null || { echo "qmllint is not installed: skipped"; exit 0; }
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# no list of files is a failed check, not a pass (a wrong root used to print find's error and then "ok")
list="$(mktemp)"; trap 'rm -f "$list"' EXIT
if ! find "$root/quickshell" -name '*.qml' -print0 >"$list" 2>/dev/null || [ ! -s "$list" ]; then
  echo "not ok - no QML files under $root/quickshell"
  exit 1
fi
bad=0
while IFS= read -r -d '' f; do
  # qmllint's own exit code too: it found "if (a) x else y" and the check above read only the text it prints (a
  # warning about the Quickshell types that is not a syntax error must not fail the file)
  out="$(qmllint "$f" 2>&1)"; rc=$?
  if printf '%s\n' "$out" | grep -qE 'syntax\]|duplicate-property-binding' || [ "$rc" = 255 ]; then
    echo "not ok - ${f#"$root"/}"
    printf '%s\n' "$out" | grep -E 'syntax\]|duplicate-property-binding' | head -3
    bad=1
  fi
done <"$list"
# V7.52: a Quickshell Singleton base needs import Quickshell; without it the file fails to load at run time and every
# component that reads it fails too (the V7.50 bar/dock bug). qmllint cannot see the Quickshell types here, so read imports.
while IFS= read -r f; do
  if grep -q '^Singleton' "$f" && ! grep -q '^import Quickshell' "$f"; then
    echo "not ok - $f uses Singleton but does not import Quickshell"
    bad=1
  fi
done < <(find "$root/quickshell" -name '*.qml' -print)
# a type of another module (MultiEffect is QtQuick.Effects, Singleton is Quickshell) with its import missing: qmllint
# cannot see it here, and at run time the component does not load ("This app could not start")
while IFS= read -r f; do
  for pair in "MultiEffect:QtQuick.Effects" "Singleton:Quickshell"; do
    ty="${pair%%:*}"; mod="${pair#*:}"
    grep -qE "(^|[^A-Za-z])$ty *\{" "$f" || continue
    grep -qE "^import $mod( |$)" "$f" || { echo "not ok - ${f#"$root"/}: $ty without import $mod"; bad=1; }
  done
done < <(find "$root/quickshell" -name '*.qml' -print)
[ "$bad" = 0 ] && echo "ok - every QML file parses, nothing bound twice"
exit "$bad"
