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

var tutor: Node


func tests() -> Array:
	return [_test_next_and_ask, _test_step_done, _test_wrong_object, _test_wrong_fit, _test_too_early,
		_test_intro_and_done, _test_unknown_lesson_or_event, _test_real_lessons_answer_every_event,
		_test_provider_by_name, _test_other_provider_plugs_in, _test_silent_provider_falls_back,
		_test_hint_announced]


func before_each() -> void:
	if tutor == null:
		tutor = service("TutorService", TutorServiceScript)
	tutor.use_catalog(LessonCatalog.load_from("res://tests/fixtures/lessons.json"))
	tutor.use_provider("local")


func _test_next_and_ask() -> void:
	var next: String = await tutor.get_hint(LESSON, CUBE, {"event": "next"})
	check("the next step is named with its hint", next == "Next: Place the cube. The cube goes in the square hole.", next)
	var ask: String = await tutor.get_hint(LESSON, CUBE, {"event": "ask"})
	check("with no shared text for an event, the built-in one is used", ask == "The cube goes in the square hole.", ask)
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
	check("the intro is the lesson's goal", intro == "Sort every shape.", intro)
	var done: String = await tutor.get_hint(LESSON, "", {"event": "lesson_done", "score": 90})
	check("the end uses the lesson's own last words", done == "All sorted!", done)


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


func _test_provider_by_name() -> void:
	check("the local provider is the default", tutor.provider is LocalTutorProvider and tutor.provider_name == "local")
	tutor.use_provider("ghost")
	check("an unknown provider falls back to local", tutor.provider is LocalTutorProvider and tutor.provider_name == "local")


func _test_other_provider_plugs_in() -> void:
	TutorServiceScript.providers["fake_api"] = SlowProvider
	tutor.use_provider("fake_api")
	var text: String = await tutor.get_hint(LESSON, CUBE, {"event": "ask", "object": "ball"})
	TutorServiceScript.providers.erase("fake_api")
	check("another provider answers through the same call, even after a wait",
		text == "AI says: Place the cube (ask, ball) in Sort the shapes", text)


func _test_silent_provider_falls_back() -> void:
	TutorServiceScript.providers["silent"] = SilentProvider
	tutor.use_provider("silent")
	var text: String = await tutor.get_hint(LESSON, CUBE, {"event": "ask"})
	TutorServiceScript.providers.erase("silent")
	check("a provider with no answer falls back to the lesson's hint", text == "The cube goes in the square hole.", text)


func _test_hint_announced() -> void:
	var heard := []
	var listen := func(lesson_id, step_id, text) -> void: heard.append([lesson_id, step_id, text])
	tutor.hint_given.connect(listen)
	await tutor.get_hint(LESSON, CUBE, {"event": "ask"})
	tutor.hint_given.disconnect(listen)
	check("each hint is announced for the tutor panel", heard == [[LESSON, CUBE, "The cube goes in the square hole."]], heard)


## Stands in for an HTTP provider: it answers after a wait, like a request.
class SlowProvider:
	extends RefCounted

	func get_hint(lesson: Dictionary, step: Dictionary, context: Dictionary) -> String:
		await Engine.get_main_loop().process_frame
		return "AI says: %s (%s, %s) in %s" % [step.title, context.event, context.object, lesson.title]


## A provider whose request failed.
class SilentProvider:
	extends RefCounted

	func get_hint(_lesson: Dictionary, _step: Dictionary, _context: Dictionary) -> String:
		return ""
