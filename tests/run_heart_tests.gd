extends "res://tests/suite.gd"
## The heart lesson, played in its real scene from the first label to the
## fixed valve, the way a student would.
##
##   godot --headless --script res://tests/run_heart_tests.gd

const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")
const LessonRunner := preload("res://scripts/core/lesson_runner.gd")
const SnapZone := preload("res://scripts/core/snap_zone.gd")
const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")
const SaveServiceScript := preload("res://scripts/save/save_service.gd")
const TutorServiceScript := preload("res://scripts/tutor/tutor_service.gd")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")

const LESSON := "biology.heart"
const SCENE := "res://lessons/biology/heart/heart.tscn"
const TEST_SAVE := "user://test_heart_save.json"
const LABELS := ["RightAtrium", "RightVentricle", "LeftAtrium", "LeftVentricle", "Tricuspid", "Mitral"]
const FLOW := ["VenaCava", "RightAtrium", "RightVentricle", "Lungs", "LeftAtrium", "LeftVentricle", "Aorta"]

var saves: Node
var tutor: Node
var scene: Node3D


func tests() -> Array:
	return [_test_scene_matches_data, _test_layout, _test_opening, _test_labels, _test_wrong_label,
		_test_flow_in_order, _test_blood_turns_red, _test_leak_and_fix, _test_whole_lesson_clean,
		_test_played_with_the_mouse, _test_heart_beats_without_moving_zones, _test_menu_opens_it]


func before_each() -> void:
	if saves == null:
		saves = service("SaveService", SaveServiceScript)
		tutor = service("TutorService", TutorServiceScript)
	_clear_save()
	saves.use_sync(null)
	saves.use_backend(LocalSaveBackend.new(TEST_SAVE))
	tutor.use_catalog(LessonCatalog.load_from())
	tutor.use_provider("local")
	if scene:
		scene.free()
	scene = load(SCENE).instantiate()
	scene.catalog = LessonCatalog.load_from()
	scene.menu_scene = ""
	scene.finish_delay = 0.0
	root.add_child(scene)


func after_all() -> void:
	if scene:
		scene.free()
	_clear_save()


func _clear_save() -> void:
	for suffix in ["", ".tmp", ".bak", ".bad"]:
		if FileAccess.file_exists(TEST_SAVE + suffix):
			DirAccess.remove_absolute(TEST_SAVE + suffix)


func _settle() -> void:
	for i in 3:
		await physics_frame
	await process_frame


## Picks an object up and lets it go on a zone, as a grabber would.
func _put(object: GrabbableObject, zone: SnapZone) -> void:
	object.grab()
	object.global_position = zone.snap_transform().origin
	object.drop(zone)


func _label(node_name: String) -> GrabbableObject:
	return scene.get_node("Labels/" + node_name)


func _tag(node_name: String) -> SnapZone:
	return scene.get_node("Heart/Tags/" + node_name)


func _flow(node_name: String) -> SnapZone:
	return scene.get_node("Heart/Flow/" + node_name)


func _seat(node_name: String) -> SnapZone:
	return scene.get_node("Heart/Seats/" + node_name)


func _place_all_labels() -> void:
	for node_name in LABELS:
		_put(_label(node_name), _tag(node_name))


func _run_blood_through() -> void:
	for node_name in FLOW:
		_put(scene.get_node("BloodDrop"), _flow(node_name))


func _test_scene_matches_data() -> void:
	await _settle()
	check("the heart scene and its data agree, with nothing missing or extra", scene.problems.is_empty(), scene.problems)
	check("it runs the heart lesson", scene.runner != null and scene.runner.lesson_id() == LESSON and scene.runner.total() == 14)
	check("every object the data names is in the scene", scene.objects.size() == 8, scene.objects.size())
	check("every step has its place, and the valve step its three decoys", scene.zones.size() == 14 and scene.decoys.size() == 3)
	var lesson: Dictionary = scene.lesson
	for step in lesson.steps:
		for effect in step.effects:
			check("%s: its effect's node is in the scene" % step.id, scene.get_node_or_null(effect.node) != null, effect.node)
	check("the lesson's scene path is this scene", lesson.scene == SCENE)
	check("the lesson's cover picture exists", ResourceLoader.exists(lesson.image), lesson.image)


func _test_layout() -> void:
	await _settle()
	var heart: Node3D = scene.get_node("Heart")
	check("the heart is at chest height, within a step of the player", heart.global_position.y > 1.0 and heart.global_position.y < 1.6
		and absf(heart.global_position.z) <= 1.5)
	var lowest := 9.0
	var highest := 0.0
	var spots := []
	for zone in scene.zones.values() + scene.decoys.keys():
		lowest = minf(lowest, zone.global_position.y)
		highest = maxf(highest, zone.global_position.y)
		spots.append(zone.global_position)
	for object in scene.objects:
		lowest = minf(lowest, object.global_position.y)
		highest = maxf(highest, object.global_position.y)
	check("everything to grab or fill is between table height and a raised hand", lowest >= 0.7 and highest <= 1.9, [lowest, highest])
	var crowded := []
	var tags: Array = scene.get_node("Heart/Tags").find_children("*", "Area3D", false, false)
	for a in tags:
		for b in tags:
			if a != b and a.global_position.distance_to(b.global_position) < 0.2:
				crowded.append("%s/%s" % [a.name, b.name])
	check("the label slots are well apart", crowded.is_empty(), crowded)
	for node_name in LABELS:
		var words: String = _label(node_name).get_node("Name").text
		check("the %s label reads as its part" % node_name, words.to_lower().replace(" valve", "").replace(" ", "") == node_name.to_lower()
			and words[0] == words[0].to_upper(), words)
	check("the slots are on the side of the heart they name: its right is the viewer's left",
		_tag("RightAtrium").global_position.x < 0.0 and _tag("RightVentricle").global_position.x < 0.0 and _tag("Tricuspid").global_position.x < 0.0
		and _tag("LeftAtrium").global_position.x > 0.0 and _tag("LeftVentricle").global_position.x > 0.0 and _tag("Mitral").global_position.x > 0.0)
	check("atria are above ventricles", _flow("RightAtrium").global_position.y > _flow("RightVentricle").global_position.y
		and _flow("LeftAtrium").global_position.y > _flow("LeftVentricle").global_position.y)
	check("the leak sits at the mitral valve, between the left chambers",
		scene.get_node("Heart/Leak").global_position.distance_to(_seat("Mitral").global_position) < 0.1)
	check("the tutor panel and the success screen are 3D panels in the room", scene.tutor_panel is Node3D and scene.success_screen is Node3D)


func _test_opening() -> void:
	await _settle()
	check("the tutor opens with the lesson's intro", scene.last_message.begins_with("This is a human heart") and scene.last_message.contains("grab a label"), scene.last_message)
	check("the first step is the right atrium label", scene.runner.current_step_id() == "biology.heart.label_right_atrium")
	var lit := []
	for zone in scene.zones.values() + scene.decoys.keys():
		if zone.is_highlighted():
			lit.append(zone.name)
	check("no slot glows: finding the part is the task", lit.is_empty(), lit)
	check("the leak is hidden until the lesson gets to it", not scene.get_node("Heart/Leak").visible)
	check("the blood drop can't be used before the labels are done", scene.runner.judge("biology.heart.flow_from_body",
		scene.get_node("BloodDrop").spec).outcome == "too_early")


func _test_labels() -> void:
	await _settle()
	_put(_label("LeftVentricle"), _tag("LeftVentricle"))
	await _settle()
	check("labels can go on in any order", scene.runner.is_done("biology.heart.label_left_ventricle") and _label("LeftVentricle").is_installed)
	check("the label sits on its slot", _label("LeftVentricle").global_position.is_equal_approx(_tag("LeftVentricle").global_position))
	check("the tutor says what that part does, then what is next",
		scene.last_message.begins_with("Yes! The left ventricle pumps blood to the whole body") and scene.last_message.contains("Next: Label the right atrium"), scene.last_message)
	_place_all_labels()
	await _settle()
	check("all six labels placed", scene.runner.done_count() == 6 and scene.runner.mistakes() == 0)
	check("then the lesson moves on to the blood drop", scene.runner.current_step_id() == "biology.heart.flow_from_body" and _flow("VenaCava").is_highlighted())


func _test_wrong_label() -> void:
	await _settle()
	_put(_label("RightVentricle"), _tag("RightAtrium"))
	await _settle()
	check("a label on the wrong part is a mistake and goes back", scene.runner.mistakes() == 1 and not _label("RightVentricle").is_installed)
	check("the tutor says what that spot is, without giving the answer away",
		scene.last_message == "That spot is the right atrium, so the right ventricle label doesn't go there. Look for the part it names.", scene.last_message)
	check("the mistake is kept for a teacher: which step, what kind, what happened",
		scene.runner.result().step_results[0].mistakes == [{"kind": "wrong_object", "detail": "right ventricle label on right atrium", "at_s": 0}],
		scene.runner.result().step_results[0].mistakes)
	_put(scene.get_node("BloodDrop"), _flow("VenaCava"))
	await _settle()
	check("the blood drop too early is a mistake, and the tutor says to finish the labels",
		scene.runner.mistakes() == 2 and scene.last_message.begins_with("Not yet. Finish the labels first: Label the right atrium"), scene.last_message)


func _test_flow_in_order() -> void:
	await _settle()
	_place_all_labels()
	var drop: GrabbableObject = scene.get_node("BloodDrop")
	_put(drop, _flow("RightVentricle"))
	await _settle()
	check("skipping a chamber is a mistake, and the tutor says what comes first",
		scene.runner.mistakes() == 1 and scene.last_message == "Not yet. First: Move it into the right atrium.", scene.last_message)
	_put(drop, _flow("VenaCava"))
	_put(drop, _flow("RightAtrium"))
	await _settle()
	check("the drop passes through each space and stays free to move on", scene.runner.done_count() == 8 and drop.can_grab() and not drop.is_installed)
	check("it waits where it was last put", drop.global_position.is_equal_approx(_flow("RightAtrium").global_position))
	_put(drop, _flow("VenaCava"))
	await _settle()
	check("going back to a space already passed is not a mistake", scene.runner.mistakes() == 1 and scene.runner.done_count() == 8)
	_put(drop, _flow("LeftAtrium"))
	await _settle()
	check("jumping from the right side to the left, past the lungs, is a mistake",
		scene.runner.mistakes() == 2 and scene.last_message == "Not yet. First: Send it to the lungs.", scene.last_message)
	var order := []
	for step_id in scene.runner.step_ids():
		if step_id.contains(".flow_"):
			order.append(scene.runner.step(step_id).zone.get_file())
	check("the order taught is body, right atrium, right ventricle, lungs, left atrium, left ventricle, body", order == FLOW, order)


func _test_blood_turns_red() -> void:
	await _settle()
	_place_all_labels()
	var drop: GrabbableObject = scene.get_node("BloodDrop")
	var mesh: MeshInstance3D = drop.get_node("Mesh")
	var blue: Color = mesh.material_override.albedo_color
	for node_name in ["VenaCava", "RightAtrium", "RightVentricle"]:
		_put(drop, _flow(node_name))
	check("on the way to the lungs the blood is drawn blue", blue.b > blue.r and mesh.material_override.albedo_color == blue)
	_put(drop, _flow("Lungs"))
	await _settle()
	var red: Color = mesh.material_override.albedo_color
	check("at the lungs it picks up oxygen and turns red", red.r > 0.8 and red.r > red.b * 2.0, red)
	check("the tutor says why", scene.last_message.contains("picks up oxygen"), scene.last_message)


func _test_leak_and_fix() -> void:
	await _settle()
	_place_all_labels()
	_run_blood_through()
	await _settle()
	var leak: Node3D = scene.get_node("Heart/Leak")
	var valve: GrabbableObject = scene.get_node("NewValve")
	check("after one full trip, the leak shows", leak.visible and scene.runner.current_step_id() == "biology.heart.fix_valve")
	check("the tutor points it out", scene.last_message.contains("slipping backward"), scene.last_message)
	check("all four valves glow alike, so the glow doesn't give the answer away",
		_seat("Mitral").is_highlighted() and _seat("Tricuspid").is_highlighted() and _seat("Aortic").is_highlighted() and _seat("Pulmonary").is_highlighted())
	_put(valve, _seat("Tricuspid"))
	await _settle()
	check("the wrong valve is a mistake, and the tutor reasons toward the right one",
		scene.runner.mistakes() == 1 and scene.last_message == "Not the tricuspid valve. The leak goes from the left ventricle back into the left atrium. Which valve sits between those two?", scene.last_message)
	check("the valve is still in hand's reach and the leak still shows", not valve.is_installed and leak.visible)
	_put(valve, _seat("Aortic"))
	await _settle()
	check("another wrong valve is another mistake of the kind wrong_place",
		scene.runner.result().step_results[13].mistakes.size() == 2 and scene.runner.result().step_results[13].mistakes[1].kind == "wrong_place")
	_put(valve, _seat("Mitral"))
	await _settle()
	check("the right valve stops the leak and ends the lesson", valve.is_installed and not leak.visible and scene.runner.state == LessonRunner.State.DONE)
	var run: Dictionary = saves.results(LESSON)[0]
	check("the result is saved: completed, 14 steps, two mistakes, score 90", run.completed and run.step_results.size() == 14 and run.mistakes == 2 and run.score == 90, run.score)
	check("the success screen shows it with what the lesson taught",
		scene.success_screen.visible and scene.success_screen.text().contains("Score: 90 (out of 100)") and scene.success_screen.text().contains("Valves are one-way doors"),
		scene.success_screen.text())
	check("the tutor's last words carry the score", scene.last_message.contains("Score 90") and not scene.last_message.contains("{"), scene.last_message)


func _test_whole_lesson_clean() -> void:
	await _settle()
	_place_all_labels()
	_run_blood_through()
	_put(scene.get_node("NewValve"), _seat("Mitral"))
	await _settle()
	check("played right, the lesson ends with full marks", scene.runner.state == LessonRunner.State.DONE and scene.runner.score() == 100 and scene.runner.mistakes() == 0)
	check("the lesson counts as done for this learner", saves.is_lesson_done(LESSON) and saves.progress(LESSON).best_score == 100)
	var texts := []
	for step_id in scene.runner.step_ids():
		for event in ["next", "ask", "step_done", "wrong_object", "wrong_place", "too_early"]:
			var words: String = await tutor.get_hint(LESSON, step_id, {"event": event, "object": "label", "zone": "spot", "missing": ["a step"]})
			if words == "" or words.contains("{") or words.contains("  "):
				texts.append("%s %s: %s" % [step_id, event, words])
	check("the tutor has finished words for every step and every kind of moment", texts.is_empty(), texts)


## The laptop: every step done by pressing, dragging and releasing the mouse.
func _test_played_with_the_mouse() -> void:
	await _settle()
	var room: Node = scene.get_node("Room")
	var grabber: Node = room.mouse_grabber
	var camera: Camera3D = room.camera
	var drag := func(object: GrabbableObject, zone: SnapZone) -> void:
		grabber.try_grab_at(camera.unproject_position(object.global_position))
		grabber.carry_to(camera.unproject_position(zone.snap_transform().origin))
		grabber.release()
	for node_name in LABELS:
		drag.call(_label(node_name), _tag(node_name))
		await _settle()
	check("the six labels can be placed with the mouse", scene.runner.done_count() == 6 and scene.runner.mistakes() == 0, [scene.runner.done_count(), scene.runner.mistakes()])
	for node_name in FLOW:
		drag.call(scene.get_node("BloodDrop"), _flow(node_name))
		await _settle()
	check("the blood drop can be carried through with the mouse", scene.runner.done_count() == 13 and scene.runner.mistakes() == 0, [scene.runner.done_count(), scene.runner.mistakes()])
	drag.call(scene.get_node("NewValve"), _seat("Mitral"))
	await _settle()
	check("the valve can be fixed with the mouse", scene.runner.state == LessonRunner.State.DONE and scene.runner.score() == 100, scene.runner.current_step_id())


func _test_heart_beats_without_moving_zones() -> void:
	await _settle()
	var chamber: Node3D = scene.get_node("Heart/Model/LeftVentricle")
	var zone := _flow("LeftVentricle")
	var zone_at := zone.global_position
	var rest := chamber.scale
	var smallest := rest.x
	for i in 40:
		await process_frame
		smallest = minf(smallest, chamber.scale.x)
	var beat: Node = scene.get_node("Heart/BeatVentricles")
	check("the ventricles squeeze", beat.beat_strength(beat.beat_time / 2.0) > 0.99 and beat.amount < 1.0)
	check("a beat is over before the next one starts", is_zero_approx(beat.beat_strength(beat.period - 0.01)))
	check("the atria squeeze first, then the ventricles", scene.get_node("Heart/BeatAtria").delay < beat.delay)
	check("the places to put things don't move with the beat", zone.global_position == zone_at and zone.scale == Vector3.ONE)
	check("nothing the player fills is under a part that beats", not chamber.is_ancestor_of(zone) and chamber.get_child_count() == 0)


func _test_menu_opens_it() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _settle()
	check("the menu's first lesson is the heart", main.menu.selected_id == LESSON and main.menu._hero_title.text == "Inside the heart")
	check("its card shows the cover picture", main.menu._hero_picture.texture.resource_path == scene.lesson.image, main.menu._hero_picture.texture.resource_path)
	main.menu.click(main.menu.start_button)
	check("Start opens the heart scene", main.opened == SCENE, main.opened)
	main.free()
