#!/bin/sh
# Headless test runner for Fragmented Sky (test-v-1).
#
#   ./scripts/test.sh                     # every suite
#   ./scripts/test.sh --filter=map        # suites whose filename contains "map"
#   GODOT=/path/to/godot ./scripts/test.sh
#
# stdout carries the results, stderr carries engine noise.
# Exit codes: 0 all passed, 1 failures, 127 engine missing, 124 timeout.
set -eu

PROJECT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
GODOT=${GODOT:-"$HOME/.local/bin/godot"}
TIMEOUT=${TIMEOUT:-180}

if [ ! -x "$GODOT" ]; then
	echo "test.sh: no executable Godot at $GODOT (set GODOT=...)" >&2
	exit 127
fi

set -- --script res://tests/run_all.gd -- "$@"
exec timeout "$TIMEOUT" "$GODOT" --headless --path "$PROJECT" "$@"
