extends SceneTree
## Checks data/lessons.json and every lesson's scene, and says what is wrong
## in plain lines. Run it after editing a lesson, before opening the app.
##
##   godot --headless --script res://tools/check_lessons.gd
##   godot --headless --script res://tools/check_lessons.gd -- res://path/to/lessons.json
##
## It exits 1 when there is an error, so it can also guard a pull request.
## Warnings (a missing hint, a missing picture) don't fail it.

const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")
const LessonCheck := preload("res://tools/lesson_check.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var path: String = args[0] if args.size() > 0 else LessonCatalog.DEFAULT_PATH
	var checker := LessonCheck.new()
	checker.check(LessonCatalog.load_from(path), root)
	for line in checker.errors:
		print("error    " + line)
	for line in checker.warnings:
		print("warning  " + line)
	print(checker.summary())
	quit(1 if not checker.errors.is_empty() else 0)
