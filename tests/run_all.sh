#!/bin/bash
# Runs every headless test suite. Usage: GODOT=/path/to/godot tests/run_all.sh
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$GODOT" --headless --import >/dev/null 2>&1
failed=0
for suite in tests/run_*_tests.gd; do
	out=$("$GODOT" --headless --script "res://$suite" 2>&1)
	code=$?
	passes=$(echo "$out" | grep -c "^PASS")
	if [ $code -ne 0 ] || ! echo "$out" | grep -q "^ALL PASSED" || echo "$out" | grep -q "SCRIPT ERROR"; then
		echo "FAILED  $suite"
		echo "$out" | grep -E "^FAIL|SCRIPT ERROR|Parse Error" | head -20
		failed=1
	else
		echo "passed  $suite ($passes checks)"
	fi
done
exit $failed
