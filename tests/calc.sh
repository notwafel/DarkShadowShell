#!/usr/bin/env bash
# tests/calc.sh: the Calculator's maths — the parser in CalcApp.qml, run by node (skipped when node is missing)
set -u
command -v node >/dev/null 2>&1 || { echo "calc: skipped (no node)"; exit 0; }
exec node "$(cd "$(dirname "$0")" && pwd)/calc.js"
