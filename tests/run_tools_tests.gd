extends "res://tests/suite.gd"
## The lesson checker (tools/lesson_check.gd): quiet on the real lessons,
## and loud about each kind of mistake it is there to catch.
##
##   godot --headless --script res://tests/run_tools_tests.gd

const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")
const LessonCheck := preload("res://tools/lesson_check.gd")

const FIXTURE := "res://tests/fixtures/lessons.json"


func tests() -> Array:
	return [_test_real_lessons_are_clean, _test_missing_scene, _test_scene_and_data_disagree,
		_test_bad_data_is_passed_on, _test_unfinished_words_are_warnings, _test_summary]


func _checked(catalog) -> LessonCheck:
	var checker := LessonCheck.new()
	checker.check(catalog, root)
	return checker


func _has(lines: PackedStringArray, part: String) -> bool:
	for line in lines:
		if line.contains(part):
			return true
	return false


func _test_real_lessons_are_clean() -> void:
	var before := root.get_child_count()
	var checker := _checked(LessonCatalog.load_from())
	check("the real lessons have no errors", checker.errors.is_empty(), checker.errors)
	check("...and no warnings", checker.warnings.is_empty(), checker.warnings)
	check("every real lesson was looked at", checker.checked == LessonCatalog.load_from().lessons.size() and checker.checked > 0)
	check("the checker leaves no scene behind", root.get_child_count() == before, root.get_child_count())


func _test_missing_scene() -> void:
	var checker := _checked(LessonCatalog.load_from(FIXTURE))
	check("a lesson whose scene isn't there is an error", _has(checker.errors, "shapes.sorting: scene res://tests/fixtures/sorting.tscn not found"), checker.errors)
	check("...for each such lesson", _has(checker.errors, "shapes.path: scene"), checker.errors)


func _test_scene_and_data_disagree() -> void:
	var catalog = LessonCatalog.load_from()
	var lesson: Dictionary = catalog.lessons[0]
	lesson.objects["Ghost"] = {"type": "ghost", "name": "ghost"}
	lesson.steps[0].effects.append({"node": "Nowhere/Light", "show": true})
	lesson.steps[0].zone = "Nowhere/Slot"
	var checker := _checked(catalog)
	check("an object the scene doesn't have is an error", _has(checker.errors, "\"Ghost\" isn't a GrabbableObject"), checker.errors)
	check("a zone the scene doesn't have is an error", _has(checker.errors, "\"Nowhere/Slot\" isn't a SnapZone"), checker.errors)
	check("an effect on a node the scene doesn't have is an error", _has(checker.errors, "effect node \"Nowhere/Light\""), checker.errors)
	check("each error names the lesson or the step", _has(checker.errors, lesson.id + ": ") and _has(checker.errors, str(lesson.steps[0].id) + ": "), checker.errors)

	var other = LessonCatalog.load_from()
	other.lessons[0].id = "biology.other"
	check("a scene made for another lesson is an error", _has(_checked(other).errors, "has lesson_id"), _checked(other).errors)


func _test_bad_data_is_passed_on() -> void:
	var catalog = LessonCatalog.new()
	catalog.read({"lessons": [{"id": "Bad Id"}]})
	var checker := _checked(catalog)
	check("what the catalog found wrong is reported too", _has(checker.errors, "data: lessons[0].id"), checker.errors)


func _test_unfinished_words_are_warnings() -> void:
	var checker := _checked(LessonCatalog.load_from(FIXTURE))
	check("a step with no hint is a warning", _has(checker.warnings, "shapes.sorting.bonus: no hint"), checker.warnings)
	check("a step that teaches nothing is a warning", _has(checker.warnings, "shapes.sorting.place_ball: no why"), checker.warnings)
	check("a step with its own praise needs no why", not _has(checker.warnings, "shapes.sorting.place_cube: no why"), checker.warnings)
	check("a picture that isn't there is a warning", _has(checker.warnings, "no_picture.png not found"), checker.warnings)
	check("a lesson with no intro is a warning", _has(checker.warnings, "shapes.path: no intro"), checker.warnings)
	check("warnings are not errors", not _has(checker.errors, "no hint") and not _has(checker.errors, "picture"))


func _test_summary() -> void:
	check("a clean run says so", _checked(LessonCatalog.load_from()).summary() == "1 lesson checked, no problems", _checked(LessonCatalog.load_from()).summary())
	var text := _checked(LessonCatalog.load_from(FIXTURE)).summary()
	check("a run with problems counts them", text == "2 lessons checked: 2 errors, 7 warnings", text)
