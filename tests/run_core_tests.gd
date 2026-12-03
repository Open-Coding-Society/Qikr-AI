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
		_test_bad_lessons_reported, _test_lessons_that_could_never_work, _test_bad_lesson_left_out,
		_test_fit_rules, _test_real_rules_on_real_objects, _test_step_checker,
		_test_runner_order, _test_runner_requirements, _test_runner_judge, _test_runner_score,
		_test_runner_result, _test_runner_pause, _test_runner_reopen, _test_runner_after_done,
		_test_runner_on_real_lessons, _test_core_names_no_lesson]


func before_each() -> void:
	now = 0.0


func _runner() -> LessonRunner:
	var catalog = LessonCatalog.load_from(FIXTURE)
	return LessonRunner.new(catalog.lesson(LESSON), func() -> float: return now)


func _lesson(changes: Dictionary) -> Dictionary:
	var lesson := {
		"id": "a.b", "title": "T", "subject": "a", "scene": "res://x.tscn", "goal": "G",
		"objects": {"Thing": {"type": "thing", "name": "thing", "spec": {"size": 1}}, "Box": {"type": "box", "name": "box", "spec": {"size": 1}}},
		"steps": [{"id": "a.b.one", "title": "One", "type": "place", "zone": "Z", "zone_name": "spot", "accepts": "thing"}],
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
	var config_keys := ",".join(config.keys()).to_lower()
	var secrets := ["password", "token", "key", "secret", "jwt", "auth", "bearer", "credential"].filter(
		func(word) -> bool: return config_keys.contains(word))
	check("no setting in the config is a key, token or password", secrets.is_empty(), secrets)
	check("the config file is there to be checked", text.contains("api_enabled"))
	var newer: Dictionary = AppConfig.load_from("res://tests/fixtures/odd_config.json")
	check("a setting of the wrong type gets its default", newer.api_enabled == false and newer.tutor_timeout_s == 4, newer)
	check("an unknown setting is kept for whoever knows it", newer.get("extra") == "kept")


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
	check("a score rule that isn't a whole number is named", _errors_of(_lesson({"score": {"per_mistake": 0.5}})).contains("a.b.score.per_mistake"))
	check("a minimum above the start is named", _errors_of(_lesson({"score": {"start": 50, "min": 80}})).contains("a.b.score.min"))
	check("no steps is named", _errors_of(_lesson({"steps": []})).contains("a.b.steps"))
	var step := {"id": "a.b.one", "title": "One", "type": "place", "zone": "Z", "zone_name": "spot", "accepts": "thing"}
	var with := func(changes: Dictionary) -> Array:
		var copy := step.duplicate()
		copy.merge(changes, true)
		return [copy]
	check("a step id outside its lesson is named", _errors_of(_lesson({"steps": with.call({"id": "x.y.one"})})).contains("steps[0].id"))
	check("an unknown step type is named", _errors_of(_lesson({"steps": with.call({"type": "dance"})})).contains("a.b.one.type"))
	check("a place step with no zone is named", _errors_of(_lesson({"steps": with.call({"zone": ""})})).contains("a.b.one.zone"))
	check("a place step with no name for its zone is named", _errors_of(_lesson({"steps": with.call({"zone_name": 7})})).contains("a.b.one.zone_name"))
	check("a rule that doesn't exist is named", _errors_of(_lesson({"steps": with.call({"rule": "ghost"})})).contains("a.b.one.rule"))
	check("requiring a later or unknown step is named", _errors_of(_lesson({"steps": with.call({"requires": ["a.b.two"]})})).contains("a.b.one.requires"))
	check("requiring itself is named", _errors_of(_lesson({"steps": with.call({"requires": ["a.b.one"]})})).contains("a.b.one.requires"))
	check("two steps with one id are named", _errors_of(_lesson({"steps": [step, step]})).contains("two steps"))
	check("only optional steps is named", _errors_of(_lesson({"steps": with.call({"optional": true})})).contains("must not be optional"))
	check("a bad rule is named", _errors_of(_lesson({"rules": {"r": {"field": "f"}}})).contains("a.b.rules.r.with"))
	check("an object with no type is named", _errors_of(_lesson({"objects": {"Thing": {"name": "thing"}}})).contains("a.b.objects.Thing.type"))
	check("an object's fact that isn't text is named",
		_errors_of(_lesson({"objects": {"Thing": {"type": "t", "name": "thing", "fact": 7}}})).contains("a.b.objects.Thing.fact"))


## Data that is fine field by field, but whose pieces don't fit together.
func _test_lessons_that_could_never_work() -> void:
	var step := {"id": "a.b.one", "title": "One", "type": "place", "zone": "Z", "zone_name": "spot", "accepts": "ghost"}
	check("a step that takes a kind of object the lesson doesn't have is named",
		_errors_of(_lesson({"steps": [step]})).contains("a.b.one.accepts"), _errors_of(_lesson({"steps": [step]})))
	var rule := {"field": "size", "with": "box", "message": "{object.name} vs {other.name}"}
	var with := func(changes: Dictionary) -> String:
		var copy := rule.duplicate()
		copy.merge(changes, true)
		return _errors_of(_lesson({"rules": {"r": copy}}))
	check("a good rule has no errors", with.call({}) == "", with.call({}))
	check("a rule that compares with a type nothing has is named", with.call({"with": "ghost"}).contains("a.b.rules.r.with"))
	check("a rule on a field no object has is named", with.call({"field": "sizee"}).contains("a.b.rules.r.field"))
	check("a rule on a field the other object lacks is named", with.call({"other_field": "weight"}).contains("a.b.rules.r:"))
	check("a message slot nothing fills is named", with.call({"message": "{object.nmae} is wrong"}).contains("nothing fills {object.nmae}"))
	check("a message slot of an unknown kind is named", with.call({"message": "{hint} no"}).contains("nothing fills {hint}"))
	var newer = LessonCatalog.load_from("res://tests/fixtures/newer_lessons.json")
	check("a lessons file from a newer app is refused, not half read", newer.lessons.is_empty() and newer.errors.size() == 1, newer.errors)


func _test_bad_lesson_left_out() -> void:
	var catalog = LessonCatalog.new()
	catalog.read({"lessons": [_lesson({"title": ""}), _lesson({"id": "c.d", "subject": "c",
		"steps": [{"id": "c.d.one", "title": "One", "type": "place", "zone": "Z", "zone_name": "spot", "accepts": "thing"}]}), "nonsense"]})
	check("a bad lesson is left out and the good one stays", catalog.ids() == PackedStringArray(["c.d"]), catalog.ids())
	check("every problem is reported", catalog.errors.size() == 2, catalog.errors)
	var twice = LessonCatalog.new()
	twice.read({"lessons": [_lesson({}), _lesson({})]})
	check("two lessons with one id: the second is refused", twice.lessons.size() == 1 and twice.errors.size() == 1, twice.errors)


func _test_fit_rules() -> void:
	var lesson: Dictionary = LessonCatalog.load_from(FIXTURE).lesson(LESSON)
	var spec := func(path: String) -> Dictionary: return LessonCatalog.object_spec(lesson, path)
	check("an object's spec is flat: its fields, type, name and path",
		spec.call("Cube") == {"size": "small", "color": "red", "type": "cube", "name": "small cube", "label": "small cube", "path": "Cube"}, spec.call("Cube"))
	check("an unknown object has no spec", spec.call("Ghost").is_empty())
	check("an object's fact is in its spec when the data gives one",
		LessonCatalog.object_spec({"objects": {"T": {"type": "t", "name": "t", "fact": "T: does a thing"}}}, "T").get("fact") == "T: does a thing")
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


## Every rule of every real lesson must turn away at least one of the
## lesson's own objects and let at least one in, with a finished sentence.
func _test_real_rules_on_real_objects() -> void:
	for lesson in LessonCatalog.load_from().lessons:
		var specs := []
		for path in lesson.objects:
			specs.append(LessonCatalog.object_spec(lesson, path))
		for step in lesson.steps:
			if not step.has("rule"):
				continue
			var fits := []
			var misfits := []
			for spec in specs:
				if not StepChecker.accepts(step, spec):
					continue
				var problem := FitRules.check(lesson.rules[step.rule], spec, specs)
				if problem == "":
					fits.append(spec.name)
				else:
					misfits.append(problem)
			check("%s: its rule lets a real object in" % step.id, fits.size() >= 1, fits)
			check("%s: its rule turns a real object away" % step.id, misfits.size() >= 1)
			for problem in misfits:
				check("%s: the reason is a finished sentence" % step.id, not problem.contains("{") and problem.ends_with("."), problem)


func _test_step_checker() -> void:
	check("a place step takes its kind of object", StepChecker.accepts({"type": "place", "accepts": "cube"}, {"type": "cube"}))
	check("...and no other", not StepChecker.accepts({"type": "place", "accepts": "cube"}, {"type": "ball"})
		and not StepChecker.accepts({"type": "place"}, {}) and not StepChecker.accepts({"type": "dance"}, {"type": "cube"}))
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


func _test_runner_judge() -> void:
	var runner := _runner()
	var lesson: Dictionary = runner.lesson
	var spec := func(path: String) -> Dictionary: return LessonCatalog.object_spec(lesson, path)
	var tray: Dictionary = spec.call("Tray")
	check("the right object on an open step is ok", runner.judge(TRAY, tray).outcome == "ok")
	check("the wrong kind of object is wrong_object", runner.judge(TRAY, spec.call("Ball")).outcome == "wrong_object")
	var early: Dictionary = runner.judge(CUBE, spec.call("Cube"), [])
	check("the right object too soon is too_early, with what comes first by title",
		early.outcome == "too_early" and early.missing == PackedStringArray(["Set down the tray"]), early)
	check("the wrong kind is reported before too early", runner.judge(CUBE, spec.call("Ball")).outcome == "wrong_object")
	check("judging changes nothing", runner.done_count() == 0 and runner.mistakes() == 0 and runner.state == LessonRunner.State.READY)
	runner.complete_step(TRAY)
	var misfit: Dictionary = runner.judge(CUBE, spec.call("BigCube"), [tray])
	check("the right kind that breaks the step's rule is wrong_fit, with the reason",
		misfit.outcome == "wrong_fit" and misfit.problem == "The big cube is big; the blue tray is small.", misfit)
	check("the right kind that passes the rule is ok", runner.judge(CUBE, spec.call("Cube"), [tray]).outcome == "ok")
	check("a step with no rule only checks the kind", runner.judge(BALL, spec.call("Ball"), [tray]).outcome == "ok")
	runner.complete_step(CUBE)
	check("a finished step has nothing to judge", runner.judge(CUBE, spec.call("Cube"), [tray]).outcome == "ignored")
	check("an unknown step has nothing to judge", runner.judge("shapes.sorting.ghost", tray).outcome == "ignored")
	check("a step is found by the place it is about", runner.step_for_zone("Tray/CubeHole") == CUBE and runner.step_for_zone("Nowhere") == "")
	runner.lesson.title = "changed"
	check("the runner works on its own copy of the lesson", LessonCatalog.load_from(FIXTURE).lesson(LESSON).title == "Sort the shapes")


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
	check("the result says when it started", result.started_at.ends_with("Z") and result.started_at.length() == 20, result.started_at)
	check("the result counts hints", result.hints == 0 and result.step_results[1].hints == 0)
	check("the time stops at the end", result.duration_s == 31, result.duration_s)
	check("the result has the score and mistakes", result.score == 75 and result.mistakes == 1, result)
	check("each step was announced as it was done", done_steps == [TRAY, CUBE, BALL], done_steps)
	var cube: Dictionary = result.step_results[1]
	check("a step result has when it was done", cube.step_id == CUBE and cube.done and cube.time_s == 20, cube)
	check("a step result has its mistakes: kind, detail and when", cube.mistakes == [{"kind": "wrong_fit", "detail": "big cube", "at_s": 12}], cube.mistakes)
	check("a step left undone is in the result too", result.step_results[3].step_id == BONUS and not result.step_results[3].done)
	check("the finished signal carried the same result", results[0].score == 75 and results[0].step_results.size() == 4)
	check("the result is plain data that survives JSON", JSON.parse_string(JSON.stringify(result)) != null)


func _test_runner_pause() -> void:
	var runner := _runner()
	runner.pause()
	check("pausing before the start does nothing", not runner.is_paused())
	now = 10.0
	runner.start()
	now = 20.0
	runner.pause()
	runner.pause()
	now = 320.0
	check("time doesn't run while paused", runner.is_paused() and runner.duration_s() == 10, runner.duration_s())
	runner.resume()
	now = 325.0
	check("it runs again after resume", not runner.is_paused() and runner.duration_s() == 15, runner.duration_s())
	runner.complete_step(TRAY)
	check("a step's time leaves the pause out", runner.result().step_results[0].time_s == 15)
	runner.pause()
	now = 400.0
	for step_id in [CUBE, BALL]:
		runner.complete_step(step_id)
	now = 900.0
	check("finishing while paused ends the pause; the total leaves pauses out", runner.duration_s() == 15, runner.duration_s())


func _test_runner_reopen() -> void:
	var runner := _runner()
	runner.complete_step(TRAY)
	runner.complete_step(CUBE)
	check("a done step can be reopened", runner.reopen_step(CUBE) and not runner.is_done(CUBE))
	check("...and is current again", runner.current_step_id() == CUBE)
	check("a step that isn't done can't be reopened", not runner.reopen_step(BALL))
	check("...and can be done again", runner.complete_step(CUBE))
	check("reopening a step others needed leaves them done", runner.reopen_step(TRAY) and runner.is_done(CUBE) and runner.current_step_id() == TRAY)
	check("...but a step that needs it must wait again", not runner.complete_step(BALL))
	check("...and the lesson ends once it and the rest are done", runner.complete_step(TRAY) and runner.state == LessonRunner.State.RUNNING
		and runner.complete_step(BALL) and runner.state == LessonRunner.State.DONE)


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


## Every real lesson can be played start to finish by the runner alone, in
## teaching order, with the lesson's own objects.
func _test_runner_on_real_lessons() -> void:
	for lesson in LessonCatalog.load_from().lessons:
		var runner := LessonRunner.new(lesson, func() -> float: return now)
		var specs := []
		for path in lesson.objects:
			specs.append(LessonCatalog.object_spec(lesson, path))
		var placed := []
		var guard := 0
		while runner.state != LessonRunner.State.DONE and guard < 100:
			guard += 1
			var step_id := runner.current_step_id()
			var took := false
			# A question needs no object: it is done by picking its answer.
			if runner.step(step_id).type == "answer":
				took = StepChecker.is_done(runner.step(step_id), {"answers": {step_id: runner.step(step_id).answer}}) and runner.complete_step(step_id)
				continue
			for spec in specs:
				if not placed.has(spec) and runner.judge(step_id, spec, placed).outcome == "ok":
					# An object that only passes through stays free for the next step.
					if not runner.step(step_id).get("pass_through", false):
						placed.append(spec)
					took = runner.complete_step(step_id)
					break
			if not took:
				break
		check("%s can be finished with its own objects" % lesson.id, runner.state == LessonRunner.State.DONE, runner.current_step_id())
		check("%s played right scores full marks" % lesson.id, runner.score() == int(lesson.score.start))


## Rule: nothing in scripts/core may mention a specific lesson.
func _test_core_names_no_lesson() -> void:
	var words := PackedStringArray()
	for lesson in LessonCatalog.load_from().lessons:
		words.append(lesson.id)
		words.append(lesson.subject)
		for path in lesson.objects:
			words.append(lesson.objects[path].type)
			words.append(path.get_file())
			for key in lesson.objects[path].get("spec", {}):
				words.append(key)
		for rule_name in lesson.rules:
			words.append(rule_name)
		for step in lesson.steps:
			words.append(step.id.get_slice(".", 2))
			if step.has("zone"):
				words.append(str(step.zone).get_file())
	var hits := []
	var scanned := 0
	for folder in ["res://scripts/core", "res://scripts/save", "res://scripts/tutor", "res://scripts/ui", "res://scripts/input"]:
		var dir := DirAccess.open(folder)
		if dir == null:
			continue
		scanned += 1
		for file in dir.get_files():
			if not file.ends_with(".gd"):
				continue
			var code := _code_only(FileAccess.get_file_as_string(folder + "/" + file)).to_lower()
			for word in words:
				if _has_word(code, word.to_lower()):
					hits.append("%s/%s: %s" % [folder, file, word])
	check("the engine's folders were found to be checked", scanned >= 3, scanned)
	check("the engine's code names no lesson, subject, step, rule or lesson object", hits.is_empty(), hits)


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
