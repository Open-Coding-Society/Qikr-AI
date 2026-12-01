extends SceneTree
## What every test suite shares: run the tests one by one, print PASS or FAIL
## for each check, and exit 1 if anything failed.
##
##   godot --headless --script res://tests/run_core_tests.gd
##
## A suite extends this script and returns its tests from tests().

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


## The suite's tests: an Array of Callables. Override it.
func tests() -> Array:
	return []


## Runs before each test. Override it to reset state.
func before_each() -> void:
	pass


## Runs once after the last test. Override it to clean up files.
func after_all() -> void:
	pass


func _run() -> void:
	for test in tests():
		before_each()
		await test.call()
	after_all()
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func check(label: String, ok: bool, detail = "") -> void:
	var why := str(detail)
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or why == "" else "   [%s]" % why))
	if not ok:
		_failures.append(label)


## An autoload, or a fresh copy of its script when the test run has none.
func service(node_name: String, script: Script) -> Node:
	var node := root.get_node_or_null(node_name)
	if node == null:
		node = script.new()
		node.name = node_name
		root.add_child(node)
	return node
