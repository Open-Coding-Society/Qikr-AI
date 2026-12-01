#!/bin/bash
# Runs every headless test suite. Usage: GODOT=/path/to/godot tests/run_all.sh
# Saves go to a throwaway file (QIKR_SAVE_PATH), never the real save.
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
if ! "$GODOT" --version >/dev/null 2>&1; then
	echo "Godot not found: set GODOT to your Godot 4.7.2 binary"
	exit 2
fi
export QIKR_SAVE_PATH="user://test_autoload_save.json"
# macOS has no `timeout`; run without one there.
command -v timeout >/dev/null || timeout() { shift; "$@"; }
"$GODOT" --headless --import >/dev/null 2>&1
failed=0
for suite in tests/run_*_tests.gd; do
	out=$(timeout 600 "$GODOT" --headless --script "res://$suite" 2>&1)
	code=$?
	passes=$(echo "$out" | grep -c "^PASS")
	if [ $code -ne 0 ] || ! echo "$out" | grep -q "^ALL PASSED" || echo "$out" | grep -q "SCRIPT ERROR"; then
		echo "FAILED  $suite (exit $code)"
		echo "$out" | grep -E "^FAIL|SCRIPT ERROR|Parse Error" | head -20
		failed=1
	else
		echo "passed  $suite ($passes checks)"
	fi
done
exit $failed
