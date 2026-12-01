extends "res://tests/suite.gd"
## The core engine with no scene: config, lesson data, fit rules, the step
## checker and the lesson runner. Uses a made-up lesson
## (tests/fixtures/lessons.json), and checks the real data file loads cleanly.
##
##   godot --headless --script res://tests/run_core_tests.gd

const AppConfig := preload("res://scripts/core/app_config.gd")
const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")
const LessonRunner := preload("res://scripts/core/lesson_runner.gd")
const StepChecker := preload("res://scripts/core/step_checker.gd")
const FitRules := preload("res://scripts/core/fit_rules.gd")

const FIXTURE := "res://tests/fixtures/lessons.json"
const LESSON := "shapes.sorting"
const TRAY := "shapes.sorting.place_tray"
const CUBE := "shapes.sorting.place_cube"
const BALL := "shapes.sorting.place_ball"
const BONUS := "shapes.sorting.bonus"

var now := 0.0


func tests() -> Array:
	return [_test_config_defaults, _test_config_file, _test_real_lessons_load, _test_fixture_loads,
		_test_bad_lessons_reported, _test_bad_lesson_left_out, _test_fit_rules, _test_step_checker,
		_test_runner_order, _test_runner_requirements, _test_runner_score, _test_runner_result,
		_test_runner_reopen, _test_runner_after_done, _test_core_names_no_lesson]


func before_each() -> void:
	now = 0.0


func _runner() -> LessonRunner:
	var catalog = LessonCatalog.load_from(FIXTURE)
	return LessonRunner.new(catalog.lesson(LESSON), func() -> float: return now)


func _lesson(changes: Dictionary) -> Dictionary:
	var lesson := {
		"id": "a.b", "title": "T", "subject": "a", "scene": "res://x.tscn", "goal": "G",
		"steps": [{"id": "a.b.one", "title": "One", "type": "place", "zone": "Z", "accepts": "thing"}],
	}
	lesson.merge(changes, true)
	return lesson


func _errors_of(lesson: Dictionary) -> String:
	var catalog = LessonCatalog.new()
	catalog.read({"lessons": [lesson]})
	return "\n".join(catalog.errors)


func _test_config_defaults() -> void:
	var config: Dictionary = AppConfig.load_from("res://tests/fixtures/no_such_config.json")
	check("a missing config falls back to the defaults", config == AppConfig.DEFAULTS, config)


func _test_config_file() -> void:
	var config: Dictionary = AppConfig.load_from()
	check("the app's config keeps the backend off", config.api_enabled == false and config.backend_url == "", config)
	check("the app's config uses the local tutor", config.tutor_provider == "local", config)
	var text := FileAccess.get_file_as_string(AppConfig.DEFAULT_PATH).to_lower()
	var secrets := ["password", "token\"", "api_key", "secret"].filter(func(word) -> bool: return text.contains("\"" + word))
	check("the config holds no keys, tokens or passwords", secrets.is_empty(), secrets)


func _test_real_lessons_load() -> void:
	var catalog = LessonCatalog.load_from()
	check("data/lessons.json loads with no errors", catalog.errors.is_empty(), catalog.errors)
	check("data/lessons.json has at least one lesson", catalog.lessons.size() >= 1)
	for lesson in catalog.lessons:
		for step in lesson.steps:
			check("%s has a hint" % step.id, step.hint != "")
			check("%s says why it matters" % step.id, step.why != "")


func _test_fixture_loads() -> void:
	var catalog = LessonCatalog.load_from(FIXTURE)
	check("the fixture loads with no errors", catalog.errors.is_empty(), catalog.errors)
	var lesson: Dictionary = catalog.lesson(LESSON)
	check("a lesson is found by id", lesson.get("title") == "Sort the shapes")
	check("score rules left out get their defaults", lesson.score.min == 0 and lesson.score.per_mistake == 25, lesson.score)
	check("a step is found by id", catalog.step(LESSON, CUBE).get("title") == "Place the cube")
	check("a step with no requires gets an empty list", catalog.step(LESSON, TRAY).requires == [])
	check("an unknown lesson is {}", catalog.lesson("nope.nope").is_empty() and catalog.step("nope.nope", "x").is_empty())
	check("shared messages are read", catalog.messages.has("too_early"))
	var missing = LessonCatalog.load_from("res://tests/fixtures/nope.json")
	check("a missing lessons file is an error, not a crash", missing.errors.size() == 1 and missing.lessons.is_empty(), missing.errors)


func _test_bad_lessons_reported() -> void:
	check("a good lesson has no errors", _errors_of(_lesson({})) == "", _errors_of(_lesson({})))
	check("a bad lesson id is named", _errors_of(_lesson({"id": "Bad Id"})).contains("lessons[0].id"))
	check("a subject that isn't the id's start is named", _errors_of(_lesson({"subject": "z"})).contains("a.b.subject"))
	check("a scene outside res:// is named", _errors_of(_lesson({"scene": "C:/x.tscn"})).contains("a.b.scene"))
	check("a missing title is named", _errors_of(_lesson({"title": ""})).contains("a.b.title"))
	check("an unknown score rule is named", _errors_of(_lesson({"score": {"bonus": 5}})).contains("a.b.score.bonus"))
	check("a negative score rule is named", _errors_of(_lesson({"score": {"per_mistake": -1}})).contains("a.b.score.per_mistake"))
	check("no steps is named", _errors_of(_lesson({"steps": []})).contains("a.b.steps"))
	var step := {"id": "a.b.one", "title": "One", "type": "place", "zone": "Z", "accepts": "thing"}
	var with := func(changes: Dictionary) -> Array:
		var copy := step.duplicate()
		copy.merge(changes, true)
		return [copy]
	check("a step id outside its lesson is named", _errors_of(_lesson({"steps": with.call({"id": "x.y.one"})})).contains("steps[0].id"))
	check("an unknown step type is named", _errors_of(_lesson({"steps": with.call({"type": "dance"})})).contains("a.b.one.type"))
	check("a place step with no zone is named", _errors_of(_lesson({"steps": with.call({"zone": ""})})).contains("a.b.one.zone"))
	check("a rule that doesn't exist is named", _errors_of(_lesson({"steps": with.call({"rule": "ghost"})})).contains("a.b.one.rule"))
	check("requiring a later or unknown step is named", _errors_of(_lesson({"steps": with.call({"requires": ["a.b.two"]})})).contains("a.b.one.requires"))
	check("requiring itself is named", _errors_of(_lesson({"steps": with.call({"requires": ["a.b.one"]})})).contains("a.b.one.requires"))
	check("two steps with one id are named", _errors_of(_lesson({"steps": [step, step]})).contains("two steps"))
	check("only optional steps is named", _errors_of(_lesson({"steps": with.call({"optional": true})})).contains("must not be optional"))
	check("a bad rule is named", _errors_of(_lesson({"rules": {"r": {"field": "f"}}})).contains("a.b.rules.r.with"))
	check("an object with no type is named", _errors_of(_lesson({"objects": {"Thing": {"name": "thing"}}})).contains("a.b.objects.Thing.type"))


func _test_bad_lesson_left_out() -> void:
	var catalog = LessonCatalog.new()
	catalog.read({"lessons": [_lesson({"title": ""}), _lesson({"id": "c.d", "subject": "c",
		"steps": [{"id": "c.d.one", "title": "One", "type": "place", "zone": "Z", "accepts": "thing"}]}), "nonsense"]})
	check("a bad lesson is left out and the good one stays", catalog.ids() == PackedStringArray(["c.d"]), catalog.ids())
	check("every problem is reported", catalog.errors.size() == 2, catalog.errors)
	var twice = LessonCatalog.new()
	twice.read({"lessons": [_lesson({}), _lesson({})]})
	check("two lessons with one id: the second is refused", twice.lessons.size() == 1 and twice.errors.size() == 1, twice.errors)


func _test_fit_rules() -> void:
	var lesson: Dictionary = LessonCatalog.load_from(FIXTURE).lesson(LESSON)
	var spec := func(path: String) -> Dictionary:
		var object: Dictionary = lesson.objects[path]
		var out: Dictionary = object.spec.duplicate()
		out.type = object.type
		out.name = object.name
		return out
	var tray: Dictionary = spec.call("Tray")
	var size_rule: Dictionary = lesson.rules.same_size
	check("an object that matches fits", FitRules.check(size_rule, spec.call("Cube"), [tray]) == "")
	check("an object that doesn't match gets the rule's sentence, filled in",
		FitRules.check(size_rule, spec.call("BigCube"), [tray]) == "The big cube is big; the blue tray is small.",
		FitRules.check(size_rule, spec.call("BigCube"), [tray]))
	check("with nothing to compare against, it fits", FitRules.check(size_rule, spec.call("BigCube"), []) == "")
	check("an object without the field fits", FitRules.check(size_rule, spec.call("Ball"), [tray]) == "")
	var color_rule: Dictionary = lesson.rules.known_color
	check('"in" passes when the other\'s list has the value', FitRules.check(color_rule, spec.call("Cube"), [tray]) == "")
	check('"in" fails when it doesn\'t', FitRules.check(color_rule, spec.call("BigCube"), [tray]) == "The tray has no blue.")
	check("whole numbers print without .0", FitRules.fill("{object.weight} kg", spec.call("Ball"), {}) == "2 kg")
	check("a rule with a bad op is reported", FitRules.problems({"field": "a", "with": "b", "message": "m", "op": "near"}, "r").size() == 1)


func _test_step_checker() -> void:
	var step := {"type": "place", "zone": "Tray/CubeHole", "accepts": "cube"}
	check("a place step isn't done while its zone is empty", not StepChecker.is_done(step, {"zones": {"Tray/CubeHole": {"filled": false}}}))
	check("a place step is done once its zone is full", StepChecker.is_done(step, {"zones": {"Tray/CubeHole": {"filled": true}}}))
	check("a place step isn't done when the world has no such zone", not StepChecker.is_done(step, {}))
	check("an unknown type is never done", not StepChecker.is_done({"type": "dance"}, {}))


func _test_runner_order() -> void:
	var runner := _runner()
	check("a new runner is ready, with nothing done", runner.state == LessonRunner.State.READY and runner.done_count() == 0 and runner.total() == 4)
	check("the first step is the current one", runner.current_step_id() == TRAY)
	check("a step can be done", runner.complete_step(TRAY) and runner.is_done(TRAY))
	check("doing a step starts the lesson", runner.state == LessonRunner.State.RUNNING)
	check("the next step in teaching order is current", runner.current_step_id() == CUBE)
	check("steps can be done out of order when nothing stops them", runner.complete_step(BALL))
	check("the current step is still the first one left", runner.current_step_id() == CUBE)
	check("a step can't be done twice", not runner.complete_step(TRAY))
	check("an unknown step can't be done", not runner.complete_step("shapes.sorting.ghost"))


func _test_runner_requirements() -> void:
	var runner := _runner()
	check("a step whose requirement is missing isn't available", not runner.is_available(CUBE))
	check("...and can't be done", not runner.complete_step(CUBE) and not runner.is_done(CUBE))
	check("...and says what it waits for", runner.missing_requirements(CUBE) == PackedStringArray([TRAY]))
	runner.complete_step(TRAY)
	check("once the requirement is done it's available", runner.is_available(CUBE) and runner.missing_requirements(CUBE).is_empty())


func _test_runner_score() -> void:
	var runner := _runner()
	var seen := []
	runner.mistake_made.connect(func(step_id, kind) -> void: seen.append([step_id, kind]))
	check("the score starts full", runner.score() == 100)
	runner.record_mistake(CUBE, "wrong_object", "ball in the square hole")
	check("a mistake costs the lesson's per_mistake", runner.score() == 75 and runner.mistakes() == 1)
	check("a mistake is announced with its step and kind", seen == [[CUBE, "wrong_object"]], seen)
	runner.record_hint(CUBE)
	check("a hint costs the lesson's per_hint", runner.score() == 70 and runner.hints() == 1)
	runner.record_mistake("", "too_early")
	check("a mistake with no step goes to the current step", seen.back() == [TRAY, "too_early"], seen)
	for i in 5:
		runner.record_mistake(CUBE, "wrong_object")
	check("the score never goes below the minimum", runner.score() == 0, runner.score())


func _test_runner_result() -> void:
	var runner := _runner()
	var results := []
	var done_steps := []
	runner.finished.connect(func(result) -> void: results.append(result))
	runner.step_completed.connect(func(step_id) -> void: done_steps.append(step_id))
	now = 100.0
	runner.start()
	now = 110.0
	runner.complete_step(TRAY)
	now = 112.4
	runner.record_mistake(CUBE, "wrong_fit", "big cube")
	now = 120.0
	runner.complete_step(CUBE)
	check("the time runs while the lesson does", runner.duration_s() == 20, runner.duration_s())
	check("it isn't finished while a required step is left", results.is_empty())
	now = 131.0
	runner.complete_step(BALL)
	check("it finishes once every required step is done, the optional one left", results.size() == 1 and runner.state == LessonRunner.State.DONE)
	now = 500.0
	var result: Dictionary = runner.result()
	check("the result says which lesson and that it was completed", result.lesson_id == LESSON and result.completed)
	check("the time stops at the end", result.duration_s == 31, result.duration_s)
	check("the result has the score and mistakes", result.score == 75 and result.mistakes == 1, result)
	check("each step was announced as it was done", done_steps == [TRAY, CUBE, BALL], done_steps)
	var cube: Dictionary = result.step_results[1]
	check("a step result has when it was done", cube.step_id == CUBE and cube.done and cube.time_s == 20, cube)
	check("a step result has its mistakes: kind, detail and when", cube.mistakes == [{"kind": "wrong_fit", "detail": "big cube", "at_s": 12}], cube.mistakes)
	check("a step left undone is in the result too", result.step_results[3].step_id == BONUS and not result.step_results[3].done)
	check("the finished signal carried the same result", results[0].score == 75 and results[0].step_results.size() == 4)
	check("the result is plain data that survives JSON", JSON.parse_string(JSON.stringify(result)) != null)


func _test_runner_reopen() -> void:
	var runner := _runner()
	runner.complete_step(TRAY)
	runner.complete_step(CUBE)
	check("a done step can be reopened", runner.reopen_step(CUBE) and not runner.is_done(CUBE))
	check("...and is current again", runner.current_step_id() == CUBE)
	check("a step that isn't done can't be reopened", not runner.reopen_step(BALL))
	check("...and can be done again", runner.complete_step(CUBE))


func _test_runner_after_done() -> void:
	var runner := _runner()
	var finishes := []
	runner.finished.connect(func(result) -> void: finishes.append(result))
	for step_id in [TRAY, CUBE, BALL]:
		runner.complete_step(step_id)
	check("once the lesson is over there is no current step", runner.current_step_id() == "")
	check("nothing more is scored after the end", not runner.record_mistake(CUBE, "late") and not runner.record_hint(CUBE) and runner.score() == 100)
	check("no step is done or reopened after the end", not runner.complete_step(BONUS) and not runner.reopen_step(CUBE))
	check("it finishes exactly once", finishes.size() == 1)
	var empty := LessonRunner.new({})
	check("a runner with no lesson is harmless", empty.total() == 0 and empty.current_step_id() == "" and not empty.complete_step("x") and empty.score() == 100)


## Rule: nothing in scripts/core may mention a specific lesson.
func _test_core_names_no_lesson() -> void:
	var words := PackedStringArray()
	for lesson in LessonCatalog.load_from().lessons:
		words.append(lesson.id)
		words.append(lesson.subject)
		for path in lesson.objects:
			words.append(lesson.objects[path].type)
	var hits := []
	for folder in ["res://scripts/core", "res://scripts/save", "res://scripts/tutor", "res://scripts/ui", "res://scripts/input"]:
		var dir := DirAccess.open(folder)
		if dir == null:
			continue
		for file in dir.get_files():
			if not file.ends_with(".gd"):
				continue
			var code := _code_only(FileAccess.get_file_as_string(folder + "/" + file)).to_lower()
			for word in words:
				if _has_word(code, word.to_lower()):
					hits.append("%s/%s: %s" % [folder, file, word])
	check("the engine's code names no lesson, subject or lesson object", hits.is_empty(), hits)


## A script without its comments (they may give examples).
func _code_only(source: String) -> String:
	var lines := PackedStringArray()
	for line in source.split("\n"):
		var at := line.find("#")
		lines.append(line.left(at) if at >= 0 else line)
	return "\n".join(lines)


func _has_word(text: String, word: String) -> bool:
	var pattern := RegEx.new()
	pattern.compile("(?<![a-z0-9_])" + word.replace(".", "\\.") + "(?![a-z0-9_])")
	return pattern.search(text) != null
