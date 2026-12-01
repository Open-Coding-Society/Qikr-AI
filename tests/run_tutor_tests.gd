extends "res://tests/suite.gd"
## TutorService and the local provider, on a made-up lesson.
##
##   godot --headless --script res://tests/run_tutor_tests.gd

const TutorServiceScript := preload("res://scripts/tutor/tutor_service.gd")
const LocalTutorProvider := preload("res://scripts/tutor/local_tutor_provider.gd")
const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")

const LESSON := "shapes.sorting"
const TRAY := "shapes.sorting.place_tray"
const CUBE := "shapes.sorting.place_cube"
const BONUS := "shapes.sorting.bonus"
const SLOW := "res://tests/fixtures/slow_tutor.gd"

var tutor: Node


func tests() -> Array:
	return [_test_next_and_ask, _test_step_done, _test_wrong_object, _test_wrong_fit, _test_too_early,
		_test_intro_and_done, _test_unknown_lesson_or_event, _test_real_lessons_answer_every_event,
		_test_missing_words_leave_no_gap, _test_provider_by_name, _test_other_provider_plugs_in,
		_test_silent_provider_falls_back, _test_slow_provider_times_out, _test_stale_answer_not_announced,
		_test_hint_announced]


func before_each() -> void:
	if tutor == null:
		tutor = service("TutorService", TutorServiceScript)
	tutor.use_catalog(LessonCatalog.load_from("res://tests/fixtures/lessons.json"))
	tutor.timeout_s = 4.0
	tutor.use_provider("local")


func _test_next_and_ask() -> void:
	var next: String = await tutor.get_hint(LESSON, CUBE, {"event": "next"})
	check("the next step is named with its hint", next == "Next: Place the cube. The cube goes in the square hole.", next)
	var ask: String = await tutor.get_hint(LESSON, CUBE, {"event": "ask"})
	check("a lesson's own wording for an event wins over the shared text", ask == "Look at the holes. The cube goes in the square hole.", ask)
	var plain: String = await tutor.get_hint(LESSON, CUBE)
	check("with no context it gives the next-step hint", plain == next, plain)


func _test_step_done() -> void:
	var own: String = await tutor.get_hint(LESSON, CUBE, {"event": "step_done"})
	check("a step's own tutor text wins", own == "Cube sorted.", own)
	var shared: String = await tutor.get_hint(LESSON, TRAY, {"event": "step_done"})
	check("otherwise it says why the step matters", shared == "Yes! Everything sits on the tray.", shared)
	var bare: String = await tutor.get_hint(LESSON, BONUS, {"event": "step_done"})
	check("a step with no why leaves no gap", bare == "Yes!", bare)


func _test_wrong_object() -> void:
	var text: String = await tutor.get_hint(LESSON, CUBE, {"event": "wrong_object", "object": "ball", "zone": "square hole"})
	check("a wrong object is named with where it was put and the hint",
		text == "The ball doesn't go in the square hole. The cube goes in the square hole.", text)
	var from_step: String = await tutor.get_hint(LESSON, CUBE, {"event": "wrong_object", "object": "ball"})
	check("the place comes from the step when the context has none", from_step.contains("in the square hole."), from_step)


func _test_wrong_fit() -> void:
	var text: String = await tutor.get_hint(LESSON, CUBE, {"event": "wrong_fit", "object": "big cube", "problem": "The big cube is big; the blue tray is small."})
	check("a part that doesn't fit gets the reason, then the hint",
		text == "The big cube is big; the blue tray is small. The cube goes in the square hole.", text)


func _test_too_early() -> void:
	var text: String = await tutor.get_hint(LESSON, CUBE, {"event": "too_early", "missing": ["Set down the tray"]})
	check("too early says what comes first", text == "Not yet. First: Set down the tray. The cube goes in the square hole.", text)


func _test_intro_and_done() -> void:
	var intro: String = await tutor.get_hint(LESSON, "", {"event": "intro"})
	check("the intro is the lesson's intro lines", intro == "Put each shape in its hole.", intro)
	var done: String = await tutor.get_hint(LESSON, "", {"event": "lesson_done", "score": 90})
	check("the end uses the lesson's own last words, with the score", done == "All sorted! Score 90.", done)


func _test_unknown_lesson_or_event() -> void:
	var nothing: String = await tutor.get_hint("nope.nope", "nope.nope.x", {"event": "next"})
	check("an unknown lesson gives text, not a crash", typeof(nothing) == TYPE_STRING)
	var odd: String = await tutor.get_hint(LESSON, CUBE, {"event": "confetti"})
	check("an unknown event falls back to the step's hint", odd == "The cube goes in the square hole.", odd)


func _test_real_lessons_answer_every_event() -> void:
	var catalog = LessonCatalog.load_from()
	tutor.use_catalog(catalog)
	var gaps := []
	for lesson in catalog.lessons:
		for step in lesson.steps:
			for event in LocalTutorProvider.FALLBACKS:
				var text: String = await tutor.get_hint(lesson.id, step.id, {"event": event, "object": "thing",
					"zone": "place", "problem": "It doesn't fit.", "missing": ["something"], "score": 100, "time": "1:00", "mistakes": 0})
				if text == "" or text.contains("{") or text.contains("}"):
					gaps.append("%s %s: %s" % [step.id, event, text])
	check("every step of every real lesson answers every event, with no empty slots", gaps.is_empty(), gaps)


func _test_missing_words_leave_no_gap() -> void:
	var text: String = await tutor.get_hint(LESSON, BONUS, {"event": "wrong_object"})
	check("with no object named, the sentence still reads", text == "The part doesn't go in the spare spot.", text)
	var nowhere: String = await tutor.get_hint("nope.nope", "", {"event": "wrong_object", "object": "ball"})
	check("with no step, the place still has a name", nowhere == "The ball doesn't go in the that spot." or nowhere.contains("that spot"), nowhere)


func _test_provider_by_name() -> void:
	check("the local provider is the default", tutor.provider is LocalTutorProvider and tutor.provider_name == "local")
	tutor.use_provider("ghost")
	check("an unknown provider falls back to local", tutor.provider is LocalTutorProvider and tutor.provider_name == "local")


func _test_other_provider_plugs_in() -> void:
	tutor.use_provider(SLOW, {"tutor_timeout_s": 9})
	check("a provider is picked by its script path alone", tutor.provider_name == SLOW)
	check("...and is handed the config and the service to hang requests on",
		tutor.provider.host == tutor and tutor.provider.timeout_from_config == 9.0)
	var text: String = await tutor.get_hint(LESSON, CUBE, {"event": "ask", "object": "ball"})
	check("another provider answers through the same call, even after a wait",
		text == "AI says: Place the cube (ask, ball) in Sort the shapes", text)


func _test_silent_provider_falls_back() -> void:
	tutor.use_provider(SLOW)
	var text: String = await tutor.get_hint(LESSON, CUBE, {"event": "ask", "say_nothing": true})
	check("a provider with no answer falls back to the lesson's hint", text == "Look at the holes. The cube goes in the square hole.", text)


func _test_slow_provider_times_out() -> void:
	tutor.use_provider(SLOW)
	tutor.timeout_s = 0.05
	var before := Time.get_ticks_msec()
	var text: String = await tutor.get_hint(LESSON, CUBE, {"event": "ask", "wait_frames": -1})
	check("a provider that never answers is given up on", Time.get_ticks_msec() - before < 2000)
	check("...and the lesson's own hint is used", text == "Look at the holes. The cube goes in the square hole.", text)


func _test_stale_answer_not_announced() -> void:
	tutor.use_provider(SLOW)
	var heard := []
	var listen := func(_lesson_id, _step_id, text) -> void: heard.append(text)
	tutor.hint_given.connect(listen)
	tutor.get_hint(LESSON, TRAY, {"event": "next", "object": "old", "wait_frames": 6})
	var newer: String = await tutor.get_hint(LESSON, CUBE, {"event": "ask", "object": "new", "wait_frames": 1})
	for i in 10:
		await process_frame
	tutor.hint_given.disconnect(listen)
	check("the newest question is answered", newer == "AI says: Place the cube (ask, new) in Sort the shapes", newer)
	check("an older answer that arrives late is not shown over it", heard == [newer], heard)


func _test_hint_announced() -> void:
	var heard := []
	var listen := func(lesson_id, step_id, text) -> void: heard.append([lesson_id, step_id, text])
	tutor.hint_given.connect(listen)
	await tutor.get_hint(LESSON, CUBE, {"event": "ask"})
	tutor.hint_given.disconnect(listen)
	check("each hint is announced for the tutor panel", heard == [[LESSON, CUBE, "Look at the holes. The cube goes in the square hole."]], heard)

