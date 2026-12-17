extends "res://tests/suite.gd"
## Controls: the dial (scripts/core/tempo.gd), the row of choices
## (scripts/ui/choice_bar.gd), how a lesson's data wires them together, and
## the heart's rest and exercise pace.
##
##   godot --headless --script res://tests/run_controls_tests.gd

const Tempo := preload("res://scripts/core/tempo.gd")
const Pulse := preload("res://scripts/core/pulse.gd")
const ChoiceBar := preload("res://scripts/ui/choice_bar.gd")
const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")
const LessonCheck := preload("res://tools/lesson_check.gd")
const TutorServiceScript := preload("res://scripts/tutor/tutor_service.gd")

const HEART := "res://lessons/biology/heart/heart.tscn"
const OPTIONS := [{"id": "slow", "label": "Slow", "value": 30}, {"id": "fast", "label": "Fast", "value": 90}]

var made: Array[Node] = []


func tests() -> Array:
	return [_test_pulse_rate, _test_tempo_sets_rates, _test_tempo_eases, _test_tempo_odd_values,
		_test_bar_shows_choices, _test_bar_press, _test_bad_controls_reported,
		_test_heart_opens_at_rest, _test_heart_exercise, _test_heart_back_to_rest,
		_test_pace_is_not_scored, _test_scene_without_its_panel_is_reported]


func before_each() -> void:
	for node in made:
		if is_instance_valid(node):
			node.free()
	made.clear()


func after_all() -> void:
	before_each()


func _add(node: Node) -> Node:
	root.add_child(node)
	made.append(node)
	return node


func _pulse(node_name: String) -> Node:
	var pulse := Pulse.new()
	pulse.name = node_name
	pulse.period = 1.0
	_add(pulse)
	pulse.set_process(false)
	return pulse


func _tempo(setup := Callable()) -> Node:
	var tempo := Tempo.new()
	var both: Array[NodePath] = [NodePath("../A"), NodePath("../B")]
	tempo.targets = both
	if setup.is_valid():
		setup.call(tempo)
	_add(tempo)
	tempo.set_process(false)
	return tempo


func _test_pulse_rate() -> void:
	var pulse := _pulse("A")
	var beats := [0]
	pulse.beat.connect(func() -> void: beats[0] += 1)
	for i in 20:
		pulse._process(0.097)
	check("at rate 1 a one second pulse beats once a second", beats[0] == 2, beats[0])
	pulse.rate = 2.0
	beats[0] = 0
	for i in 20:
		pulse._process(0.097)
	check("at rate 2 it beats twice as often", beats[0] == 4, beats[0])
	pulse.rate = 0.0
	beats[0] = 0
	pulse._process(5.0)
	check("at rate 0 it stops", beats[0] == 0, beats[0])


func _test_tempo_sets_rates() -> void:
	var a := _pulse("A")
	var b := _pulse("B")
	var tempo := _tempo()
	check("at its base value everything runs as built", a.rate == 1.0 and b.rate == 1.0 and tempo.current == 60.0, [a.rate, tempo.current])
	tempo.set_value(120.0, true)
	check("twice the base runs every target at rate 2, together", a.rate == 2.0 and b.rate == 2.0, [a.rate, b.rate])
	check("rate_for says what a value means", is_equal_approx(tempo.rate_for(90.0), 1.5))


func _test_tempo_eases() -> void:
	var a := _pulse("A")
	_pulse("B")
	var tempo := _tempo(func(node) -> void: node.ease_time = 1.0)
	var heard := []
	tempo.changed.connect(func(now: float) -> void: heard.append(now))
	tempo.set_value(120.0)
	check("a change doesn't arrive at once", a.rate == 1.0 and tempo.is_processing(), a.rate)
	tempo._process(0.5)
	check("half way there it is in between", a.rate > 1.2 and a.rate < 1.8, a.rate)
	tempo._process(0.6)
	check("then it arrives and rests", a.rate == 2.0 and not tempo.is_processing(), a.rate)
	check("it says where it is as it moves", heard.size() == 2 and heard[-1] == 120.0, heard)
	tempo.set_value(60.0)
	tempo._process(0.25)
	tempo.set_value(120.0)
	var mid: float = a.rate
	tempo._process(0.01)
	check("turning it again mid way carries on from where it was", absf(a.rate - mid) < 0.05, [mid, a.rate])


func _test_tempo_odd_values() -> void:
	var a := _pulse("A")
	_pulse("B")
	var tempo := _tempo(func(node) -> void:
		var paths: Array[NodePath] = [NodePath("../A"), NodePath("../B"), NodePath("../Nobody")]
		node.targets = paths)
	tempo.set_value(-40.0, true)
	check("it never goes below zero", tempo.value == 0.0 and a.rate == 0.0, [tempo.value, a.rate])
	tempo.set_value(90.0, true)
	check("a target that isn't there doesn't stop the others", is_equal_approx(a.rate, 1.5), a.rate)
	tempo.base = 0.0
	check("a base of zero leaves things as built", tempo.rate_for(90.0) == 1.0)


func _bar() -> Node3D:
	var bar := ChoiceBar.new()
	bar.size = Vector2(0.7, 0.24)
	bar.pixels_per_meter = 900.0
	_add(bar)
	return bar


func _test_bar_shows_choices() -> void:
	var bar := _bar()
	bar.set_choices("Speed", OPTIONS)
	bar.select("slow")
	bar.set_note("30 a minute")
	await process_frame
	await process_frame
	check("it shows the title, the note and each choice, with the picked one marked", bar.text() == "Speed (30 a minute): [Slow] Fast", bar.text())
	check("the picked choice looks picked", bar.buttons.slow.get_meta("picked") and not bar.buttons.fast.get_meta("picked"))
	var inside := true
	for id in bar.buttons:
		var rect: Rect2 = bar.buttons[id].get_global_rect()
		inside = inside and Rect2(Vector2.ZERO, Vector2(bar.viewport.size)).encloses(rect) and rect.size.x > 150 and rect.size.y >= 60
	check("every choice fits on the panel and is big enough to point at", inside)
	bar.set_choices("Speed", [{"id": "a", "label": "A"}, {"id": "b", "label": "B"}, {"id": "c", "label": "C"}])
	await process_frame
	check("new choices replace the old ones", bar.buttons.size() == 3 and bar.selected == "slow" and not bar.text().contains("["), bar.text())


func _test_bar_press() -> void:
	var bar := _bar()
	bar.set_choices("Speed", OPTIONS)
	bar.select("slow")
	var heard := []
	bar.chosen.connect(func(id: String) -> void: heard.append(id))
	await process_frame
	await process_frame
	bar.click(bar.buttons.fast)
	check("pressing a choice says which", heard == ["fast"], heard)
	check("the bar waits to be told before it marks it", bar.selected == "slow")


func _bad(control) -> PackedStringArray:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/lessons.json"))
	data.lessons[0]["controls"] = control
	var catalog = LessonCatalog.new()
	catalog.read(data)
	return catalog.errors


func _has(lines: PackedStringArray, part: String) -> bool:
	for line in lines:
		if line.contains(part):
			return true
	return false


func _test_bad_controls_reported() -> void:
	var good := {"id": "speed", "title": "Speed", "node": "Bar", "target": "Dial", "options": OPTIONS}
	check("a well formed control loads", _bad([good]).is_empty(), _bad([good]))
	check("a lesson with no controls loads", _bad([]).is_empty())
	check("controls must be a list", _has(_bad({}), "shapes.sorting.controls: must be a list"))
	var no_target := good.duplicate(true)
	no_target.erase("target")
	check("a control needs a target", _has(_bad([no_target]), "controls[0].target: must be text"), _bad([no_target]))
	var one := good.duplicate(true)
	one.options = [OPTIONS[0]]
	check("one choice isn't a choice", _has(_bad([one]), "controls[0].options: must be a list of two or more"), _bad([one]))
	var wordy := good.duplicate(true)
	wordy.options = [{"id": "slow", "label": "Slow", "value": "thirty"}, {"id": "slow", "label": "Fast", "value": 90, "say": 5}]
	var errors := _bad([wordy])
	check("a choice's value must be a number", _has(errors, "options[0].value: must be a number"), errors)
	check("what the tutor says must be text", _has(errors, "options[1].say: must be text"), errors)
	check("two choices can't share an id", _has(errors, "options[1].id: there are two choices called slow"), errors)
	check("two controls can't share an id", _has(_bad([good, good]), "there are two controls called speed"))


func _heart() -> Node3D:
	var tutor := service("TutorService", TutorServiceScript)
	tutor.use_catalog(LessonCatalog.load_from())
	tutor.use_provider("local")
	var scene: Node3D = load(HEART).instantiate()
	scene.catalog = LessonCatalog.load_from()
	scene.menu_scene = ""
	scene.finish_delay = 0.0
	_add(scene)
	return scene


func _test_heart_opens_at_rest() -> void:
	var scene := _heart()
	await process_frame
	await process_frame
	var bar := scene.get_node_or_null("PaceBar")
	check("the heart lesson has a heart rate panel", bar is ChoiceBar)
	if bar == null:
		return
	check("it opens at rest", bar.text() == "Heart rate (72 beats a minute): [Resting] Exercising", bar.text())
	check("at rest the heart beats as it was built", scene.get_node("Heart/Cycle").rate == 1.0 and scene.get_node("Heart/BeatVentricles").rate == 1.0 and scene.get_node("Heart/BeatAtria").rate == 1.0)
	check("opening at rest isn't something the tutor talks over the intro for", scene.last_message.begins_with("This is a human heart"), scene.last_message)
	check("the panel is beside the heart, in reach, and clear of the name slots",
		bar.global_position.distance_to(scene.get_node("Heart").global_position) < 1.5 and bar.global_position.x < -0.95 and bar.global_position.y > 1.0 and bar.global_position.y < 1.9, bar.global_position)


func _test_heart_exercise() -> void:
	var scene := _heart()
	await process_frame
	await process_frame
	var bar: Node3D = scene.get_node("PaceBar")
	var tempo: Node = scene.get_node("Heart/Tempo")
	var sounds: Node = scene.get_node("Sounds")
	tempo.ease_time = 0.0
	bar.click(bar.buttons.exercise)
	check("pressing Exercising picks it", bar.text() == "Heart rate (130 beats a minute): Resting [Exercising]", bar.text())
	var atria: Node = scene.get_node("Heart/BeatAtria")
	var ventricles: Node = scene.get_node("Heart/BeatVentricles")
	var leak: Node = scene.get_node("Heart/Leak/Beat")
	var cycle: Node = scene.get_node("Heart/Cycle")
	check("the whole heart speeds up together", is_equal_approx(cycle.rate, 130.0 / 72.0) and atria.rate == cycle.rate and atria.rate == ventricles.rate and leak.rate == atria.rate, [cycle.rate, atria.rate, ventricles.rate, leak.rate])
	check("the tutor says why", scene.last_message.contains("muscles use oxygen faster"), scene.last_message)
	check("the press is heard", sounds.played[-1] == "tap", sounds.played)
	# The heartbeat sound keeps time with the heart's cycle.
	cycle.set_process(false)
	sounds.played.clear()
	for i in 180:
		cycle._process(1.0 / 60.0)
	var heard := Array(sounds.played).count("beat")
	check("in three seconds the heartbeat is heard six or seven times, not three", heard == 6 or heard == 7, heard)
	check("lub and dub still fit inside one fast beat", sounds.length_of("beat") < cycle.period / cycle.rate, sounds.length_of("beat"))


func _test_heart_back_to_rest() -> void:
	var scene := _heart()
	scene.get_node("Heart/Tempo").ease_time = 0.0
	scene.choose("pace", "exercise")
	scene.choose("pace", "rest")
	check("back at rest the heart is as it was built", scene.get_node("Heart/Cycle").rate == 1.0 and scene.get_node("Heart/BeatVentricles").rate == 1.0)
	check("the tutor says what a resting rate is", scene.last_message.contains("60 to 100 times a minute"), scene.last_message)
	check("a choice that doesn't exist changes nothing", not scene.choose("pace", "sprint") and not scene.choose("volume", "rest") and scene.controls.pace.chosen == "rest")
	scene.get_node("Heart/Tempo").ease_time = 1.5
	scene.choose("pace", "exercise")
	check("in the lesson the change eases in, as a real heart does", scene.get_node("Heart/BeatVentricles").rate == 1.0 and scene.get_node("Heart/Tempo").is_processing())


func _test_pace_is_not_scored() -> void:
	var scene := _heart()
	scene.choose("pace", "exercise")
	scene.choose("pace", "rest")
	var result: Dictionary = scene.runner.result()
	check("changing the pace is no mistake and no hint", result.mistakes == 0 and result.hints == 0, result)
	check("and it doesn't start the lesson's clock", scene.runner.state == scene.runner.State.READY, scene.runner.state)


func _test_scene_without_its_panel_is_reported() -> void:
	var catalog = LessonCatalog.load_from()
	catalog.lessons[0].controls[0].node = "NoSuchBar"
	var checker := LessonCheck.new()
	checker.check(catalog, root)
	check("the lesson checker catches a control with no panel", _has(checker.errors, "control \"pace\" needs a choice bar at \"NoSuchBar\""), checker.errors)
	var other = LessonCatalog.load_from()
	other.lessons[0].controls[0].target = "Heart/Model"
	checker = LessonCheck.new()
	checker.check(other, root)
	check("...and one with nothing to set", _has(checker.errors, "control \"pace\" has nothing to set"), checker.errors)
