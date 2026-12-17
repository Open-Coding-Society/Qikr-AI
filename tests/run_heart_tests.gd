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
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const NameTag := preload("res://scripts/ui/name_tag.gd")
const TagSlot := preload("res://scripts/ui/tag_slot.gd")

const LESSON := "biology.heart"
const SCENE := "res://lessons/biology/heart/heart.tscn"
const TEST_SAVE := "user://test_heart_save.json"
const LABELS := ["RightAtrium", "RightVentricle", "LeftAtrium", "LeftVentricle", "Tricuspid", "Mitral"]
const FLOW := ["VenaCava", "RightAtrium", "RightVentricle", "Lungs", "LeftAtrium", "LeftVentricle", "Aorta"]

var saves: Node
var tutor: Node
var scene: Node3D


func tests() -> Array:
	return [_test_scene_matches_data, _test_layout, _test_zones_dont_overlap, _test_opening, _test_labels, _test_wrong_label,
		_test_headset_drops_forgive_near_misses, _test_valve_too_early, _test_text_fits,
		_test_flow_in_order, _test_blood_turns_red, _test_leak_and_fix, _test_whole_lesson_clean,
		_test_played_with_the_mouse, _test_played_with_clicks, _test_played_by_pointing, _test_heart_beats_without_moving_zones, _test_menu_opens_it,
		_test_tag_look, _test_tag_feedback, _test_slot_lights_for_a_near_card, _test_every_tag_has_its_fact,
		_test_card_words_never_hide_behind_the_card, _test_no_name_is_written_over_another]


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
	scene.question_delay = 0.0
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


## The headset way: carry the object to a point and let go. What it lands
## in is whatever it overlaps there; nothing says which zone was meant.
func _carry(object: GrabbableObject, point: Vector3) -> void:
	object.grab()
	object.global_position = point
	await _settle()
	object.drop()
	await _settle()


## Picks an object up and lets it go on a zone, as a grabber would.
func _put(object: GrabbableObject, zone: SnapZone) -> void:
	object.grab()
	object.global_position = zone.snap_transform().origin
	object.drop(zone)


## Settles, then lets the looks update once more: a zone learns that an
## object left it one physics step late, and the looks read that next frame.
func _settle_looks() -> void:
	await _settle()
	await process_frame
	await process_frame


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


## Answers every question of the quick check right, by pressing the right
## button on the quiz panel and then Next.
func _answer_quiz() -> void:
	var guard := 0
	while scene.asking != "" and guard < 10:
		guard += 1
		var step: Dictionary = scene.runner.step(scene.asking)
		scene.quiz_panel.click(scene.quiz_panel.buttons[int(step.answer)])
		await _settle()
		if scene.quiz_panel.next_button.visible:
			scene.quiz_panel.click(scene.quiz_panel.next_button)
			await _settle()


func _test_scene_matches_data() -> void:
	await _settle()
	check("the heart scene and its data agree, with nothing missing or extra", scene.problems.is_empty(), scene.problems)
	check("it runs the heart lesson", scene.runner != null and scene.runner.lesson_id() == LESSON and scene.runner.total() == 17, scene.runner.total())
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
	check("everything to grab or fill is between table height and a raised hand", lowest >= 0.65 and highest <= 1.85, [lowest, highest])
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


## Zones that are a choice between each other must not overlap, or a drop
## near one lands in its neighbor.
func _test_zones_dont_overlap() -> void:
	await _settle()
	var clashes := []
	for group in ["Heart/Tags", "Heart/Flow", "Heart/Seats"]:
		var zones: Array = scene.get_node(group).find_children("*", "Area3D", false, false)
		for i in zones.size():
			for j in range(i + 1, zones.size()):
				if _box_of(zones[i]).intersects(_box_of(zones[j])):
					clashes.append("%s/%s and %s" % [group, zones[i].name, zones[j].name])
	check("no two places of the same kind overlap", clashes.is_empty(), clashes)
	var valve_box: Vector3 = scene.get_node("NewValve/CollisionShape3D").shape.size
	var near := []
	var seats: Array = scene.get_node("Heart/Seats").find_children("*", "Area3D", false, false)
	for a in seats:
		for b in seats:
			if a != b and a.global_position.distance_to(b.global_position) < valve_box.x + 0.06:
				near.append("%s/%s" % [a.name, b.name])
	check("the valve seats are far enough apart for the valve to touch only one", near.is_empty(), near)
	var caption: Label3D = scene.get_node("Caption")
	check("the tutor's caption is over the heart, above everything that is grabbed", caption.global_position.y > 1.85 and absf(caption.global_position.x) < 0.2)


func _box_of(zone: Area3D) -> AABB:
	var size: Vector3 = zone.get_node("CollisionShape3D").shape.size
	return AABB(zone.global_position - size / 2.0, size)


## In the headset a drop is judged by what the object touches. Letting go on
## the part itself, or a little off target, must not cost points.
func _test_headset_drops_forgive_near_misses() -> void:
	await _settle()
	await _carry(_label("RightAtrium"), _flow("RightAtrium").global_position)
	check("a label let go on the chamber itself, not its slot, is not a mistake",
		scene.runner.mistakes() == 0 and not _label("RightAtrium").is_installed, [scene.runner.mistakes(), scene.last_message])
	await _carry(_label("Mitral"), _seat("Mitral").global_position)
	check("a label let go on a valve is not a mistake either", scene.runner.mistakes() == 0, scene.last_message)
	await _carry(_label("RightAtrium"), _tag("RightAtrium").global_position + Vector3(0.05, 0.02, 0.03))
	check("a label let go a little off its slot still goes in", _label("RightAtrium").is_installed and scene.runner.mistakes() == 0)
	_place_all_labels()
	var drop: GrabbableObject = scene.get_node("BloodDrop")
	for node_name in ["VenaCava", "RightAtrium", "RightVentricle"]:
		_put(drop, _flow(node_name))
	await _carry(drop, _seat("Tricuspid").global_position)
	check("the blood drop let go on a valve is not a mistake", scene.runner.mistakes() == 0, scene.last_message)
	var toward_aorta := (_flow("Aorta").global_position - _flow("Lungs").global_position).normalized()
	await _carry(drop, _flow("Lungs").global_position + toward_aorta * 0.07)
	check("a drop let go a little off the lungs still counts as the lungs",
		scene.runner.is_done("biology.heart.flow_lungs") and scene.runner.mistakes() == 0, [scene.runner.mistakes(), scene.last_message])
	check("the lungs are away from the heart, where the pulmonary artery leads",
		_flow("Lungs").global_position.distance_to(_flow("Aorta").global_position) > 0.35
		and _flow("Lungs").global_position.distance_to(scene.get_node("Heart/Model/Lung").global_position) < 0.2)
	_put(drop, _flow("LeftAtrium"))
	await _carry(drop, _seat("Mitral").global_position)
	check("taking the drop 'down through the mitral valve' and letting go there is not a mistake", scene.runner.mistakes() == 0, scene.last_message)


func _test_valve_too_early() -> void:
	await _settle()
	var valve: GrabbableObject = scene.get_node("NewValve")
	_put(valve, _seat("Mitral"))
	_put(valve, _seat("Tricuspid"))
	await _settle()
	var kinds := []
	for mistake in scene.runner.result().step_results[13].mistakes:
		kinds.append(mistake.kind)
	check("the valve used too early gets the same answer on every seat, so none gives itself away", kinds == ["too_early", "too_early"], kinds)
	var flow_markers := scene.get_node("Heart/Flow").find_children("Marker", "MeshInstance3D", true, false)
	check("the blood drop's rings are hidden while the labels are being placed",
		flow_markers.size() == 7 and flow_markers.all(func(marker) -> bool: return not marker.visible))
	_place_all_labels()
	await _settle()
	check("they appear when the blood drop's turn comes", flow_markers.all(func(marker) -> bool: return marker.visible))
	_put(scene.get_node("BloodDrop"), _flow("VenaCava"))
	await _settle()
	check("...and each goes once the drop has been there", not _flow("VenaCava").get_node("Marker").visible and _flow("Lungs").get_node("Marker").visible)


## What the tutor says must fit its panel, and a label's words its plate.
func _test_text_fits() -> void:
	await _settle()
	var steps: Array = scene.lesson.steps
	var long := []
	for i in steps.size():
		var said: String = await tutor.get_hint(LESSON, steps[i].id, {"event": "step_done"})
		if i + 1 < steps.size():
			said += "\n\n" + await tutor.get_hint(LESSON, steps[i + 1].id, {"event": "next"})
		if said.length() > 400:
			long.append("%s: %d" % [steps[i].id, said.length()])
	check("praise plus the next step's hint is never too long for the tutor's bubble", long.is_empty(), long)
	var panel: Node3D = scene.tutor_panel
	var longest := ""
	for step in steps:
		var said: String = "Yes! %s\n\nNext: %s. %s" % [step.why, step.title, step.hint]
		if said.length() > longest.length():
			longest = said
	panel.show_message(longest, "good")
	await _settle()
	var viewport_height: float = panel.viewport.size.y
	check("with the longest message up, the Hint and Leave buttons are still on the panel",
		panel.hint_button.get_global_rect().end.y <= viewport_height and panel.exit_button.get_global_rect().end.y <= viewport_height,
		[panel.hint_button.get_global_rect().end.y, viewport_height])
	var wide := []
	for node_name in LABELS:
		var tag: Label3D = _label(node_name).get_node("Name")
		var width := tag.font.get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag.font_size).x * tag.pixel_size if tag.font else \
			ThemeDB.fallback_font.get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag.font_size).x * tag.pixel_size
		if width > 0.28:
			wide.append("%s: %.3f m" % [tag.text, width])
	check("each label's words fit on its plate with room to spare", wide.is_empty(), wide)
	var caption: Label3D = scene.get_node("Caption")
	check("the caption shows what the tutor is saying, cut to one sentence", caption.text != "" and scene.last_message.begins_with(caption.text.trim_suffix(".")), caption.text)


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
	check("the tutor says what that spot is",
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
	check("the valve went back to where it waits, and the leak still shows", not valve.is_installed and leak.visible
		and valve.global_position.is_equal_approx(valve.home_transform.origin))
	_put(valve, _seat("Aortic"))
	await _settle()
	check("another wrong valve is another mistake of the kind wrong_place",
		scene.runner.result().step_results[13].mistakes.size() == 2 and scene.runner.result().step_results[13].mistakes[1].kind == "wrong_place")
	_put(valve, _seat("Mitral"))
	await _settle()
	check("the right valve stops the leak", valve.is_installed and not leak.visible)
	check("then the quick check comes up, and the lesson waits for it", scene.asking == "biology.heart.quiz_lungs" and scene.quiz_panel.visible
		and scene.runner.state == LessonRunner.State.RUNNING and not scene.success_screen.visible, scene.asking)
	await _answer_quiz()
	check("answering it ends the lesson", scene.runner.state == LessonRunner.State.DONE and not scene.quiz_panel.visible)
	check("the new valve sits on the mitral valve itself, with its name tag gone",
		valve.global_position.is_equal_approx(_seat("Mitral").snap_transform().origin)
		and valve.global_position.distance_to(_seat("Mitral").global_position) > 0.05 and not valve.get_node("Name").visible,
		valve.global_position.distance_to(_seat("Mitral").global_position))
	var run: Dictionary = saves.results(LESSON)[0]
	check("the result is saved: completed, 17 steps, two mistakes, score 90", run.completed and run.step_results.size() == 17 and run.mistakes == 2 and run.score == 90, run.score)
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
	await _answer_quiz()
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
	check("the valve can be fixed with the mouse", scene.runner.done_count() == 14 and scene.runner.mistakes() == 0, scene.runner.current_step_id())
	await _answer_quiz()
	check("and the quick check answered, for full marks", scene.runner.state == LessonRunner.State.DONE and scene.runner.score() == 100, scene.runner.current_step_id())


func _test_played_with_clicks() -> void:
	await _settle()
	var room: Node = scene.get_node("Room")
	var grabber: Node = room.mouse_grabber
	var camera: Camera3D = room.camera
	var stuck := []
	var click := func(object: GrabbableObject, zone: SnapZone) -> void:
		var on_object := camera.unproject_position(object.global_position)
		grabber.press_at(on_object)
		grabber.let_go_at(on_object)
		if not grabber.picked:
			stuck.append(String(object.name))
		var on_zone := camera.unproject_position(zone.snap_transform().origin)
		grabber.carry_to(on_zone)
		grabber.press_at(on_zone)
		grabber.let_go_at(on_zone)
	for node_name in LABELS:
		click.call(_label(node_name), _tag(node_name))
		await _settle()
	for node_name in FLOW:
		click.call(scene.get_node("BloodDrop"), _flow(node_name))
		await _settle()
	click.call(scene.get_node("NewValve"), _seat("Mitral"))
	await _settle()
	check("every piece stays picked up after one click", stuck.is_empty(), stuck)
	check("the whole lesson can be done by clicking a piece and then its place", scene.runner.done_count() == 14 and scene.runner.mistakes() == 0,
		[scene.runner.done_count(), scene.runner.mistakes(), scene.runner.current_step_id()])


## The headset's way from afar, from where the player stands at the start:
## one controller points at each piece, holds, swings to its place and lets go.
func _test_played_by_pointing() -> void:
	await _settle()
	var room: Node = scene.get_node("Room")
	var grabber: Node = room.vr_grabber
	var hand: XRController3D = room.get_node("XROrigin3D/RightHand")
	var aim: XRController3D = room.get_node("XROrigin3D/RightAim")
	hand.position = Vector3(0.25, 1.2, -0.1)
	aim.position = hand.position
	var missed := []
	var point := func(object: GrabbableObject, zone: SnapZone) -> void:
		aim.look_at(object.global_position)
		if grabber.object_pointed_at(hand) != object:
			missed.append(String(object.name))
		grabber._on_pressed("trigger_click", hand)
		aim.look_at(zone.snap_transform().origin)
		grabber._process(0.016)
		grabber._on_released("trigger_click", hand)
	for node_name in LABELS:
		point.call(_label(node_name), _tag(node_name))
		await _settle()
	check("the six labels can be placed by pointing from where the player stands", scene.runner.done_count() == 6 and scene.runner.mistakes() == 0,
		[scene.runner.done_count(), scene.runner.mistakes(), missed])
	for node_name in FLOW:
		point.call(scene.get_node("BloodDrop"), _flow(node_name))
		await _settle()
	point.call(scene.get_node("NewValve"), _seat("Mitral"))
	await _settle()
	check("a ray from the hand reaches every piece", missed.is_empty(), missed)
	check("and the blood drop and the valve too, with no mistakes", scene.runner.done_count() == 14 and scene.runner.mistakes() == 0,
		[scene.runner.done_count(), scene.runner.mistakes(), scene.runner.current_step_id()])


func _test_heart_beats_without_moving_zones() -> void:
	await _settle()
	var beat_node: Node = scene.get_node("Heart/BeatVentricles")
	var chamber: Node3D = beat_node.get_node(beat_node.targets[1])
	for path in beat_node.targets:
		var named := String(beat_node.get_node(path).name).to_snake_case()
		if named == "left_ventricle":
			chamber = beat_node.get_node(path)
	var zone := _flow("LeftVentricle")
	var zone_at := zone.global_position
	var beat: Node = scene.get_node("Heart/BeatVentricles")
	var cycle: Node = scene.get_node("Heart/Cycle")
	cycle.set_process(false)
	# A modeled chamber with a "contract" shape key is morphed; otherwise it
	# is scaled. Either way it must really squeeze.
	var key := -1
	if chamber is MeshInstance3D and beat.shape_key != "":
		key = (chamber as MeshInstance3D).find_blend_shape_by_name(beat.shape_key)
	var squeeze := func() -> float:
		return (chamber as MeshInstance3D).get_blend_shape_value(key) if key >= 0 else chamber.scale.x
	# The ventricles are at their fullest, and so their own size, at 0.14.
	cycle.phase = 0.14
	beat._process(0.0)
	var rest: float = squeeze.call()
	var rest_scale := chamber.scale
	var most := rest
	for i in 90:
		cycle.advance(1.0 / 60.0)
		beat._process(1.0 / 60.0)
		most = maxf(most, squeeze.call()) if key >= 0 else minf(most, squeeze.call())
	if key >= 0:
		check("the ventricles really get smaller on each beat (their shape key)", rest < 0.05 and most > 0.9 and chamber.scale.is_equal_approx(rest_scale), [rest, most, chamber.scale])
	else:
		check("the ventricles really get smaller on each beat", most < rest * 0.93 and most > rest * 0.85, [most, rest])
	var leak_beat: Node = scene.get_node("Heart/Leak/Beat")
	var leaking_when := []
	for i in 100:
		var at := i / 100.0
		if cycle.value(leak_beat.track, at) > 0.05 and (at < 0.14 or at > 0.56):
			leaking_when.append(at)
	check("the leak pulses while the ventricles squeeze, not after", leak_beat.get_node_or_null(leak_beat.follow) == cycle and leaking_when.is_empty(), leaking_when)
	var jumps := []
	for track in cycle.tracks:
		if absf(cycle.value(track, 0.0) - cycle.value(track, 0.9999)) > 0.01:
			jumps.append(track)
	check("a beat is over before the next one starts", jumps.is_empty(), jumps)
	var atria: Node = scene.get_node("Heart/BeatAtria")
	var atria_top := 0.0
	var ventricles_start := 0.0
	var lowest := INF
	var highest := -INF
	for i in 100:
		var at := i / 100.0
		if cycle.value(atria.track, at) > highest:
			highest = cycle.value(atria.track, at)
			atria_top = at
		if cycle.value(beat.track, at) < lowest:
			lowest = cycle.value(beat.track, at)
			ventricles_start = at
	check("the atria squeeze first, then the ventricles", atria.get_node_or_null(atria.follow) == cycle and beat.get_node_or_null(beat.follow) == cycle and atria_top < ventricles_start, [atria_top, ventricles_start])
	check("the places to put things don't move with the beat", zone.global_position == zone_at and zone.scale == Vector3.ONE)
	var under := []
	for pulse in [scene.get_node("Heart/BeatAtria"), scene.get_node("Heart/BeatVentricles")]:
		check("%s has parts of the heart to move" % pulse.name, pulse.targets.size() >= 2 and pulse.targets.all(func(path) -> bool: return pulse.get_node_or_null(path) is Node3D), pulse.targets)
		for path in pulse.targets:
			under.append_array(pulse.get_node(path).find_children("*", "Area3D", true, false))
	check("nothing the player fills is under a part that beats", under.is_empty(), under)
	var model_meshes := scene.get_node("Heart/Model").find_children("*", "MeshInstance3D", true, false)
	var triangles := 0
	for mesh in model_meshes:
		if mesh.mesh:
			triangles += mesh.mesh.get_faces().size() / 3
	check("the heart is within the headset's budget (under 100,000 triangles)", triangles > 500 and triangles < 100000, triangles)
	var front := scene.get_node("Heart/Model").find_child("heart_shell_front", true, false) as Node3D
	check("the heart is open at the front, so the chambers show", front == null or not front.visible)


func _test_menu_opens_it() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _settle()
	check("the menu's first lesson is the heart", main.menu.selected_id == LESSON and main.menu._hero_title.text == "Inside the heart")
	check("its card shows the cover picture", main.menu._hero_picture.texture.resource_path == scene.lesson.image, main.menu._hero_picture.texture.resource_path)
	main.menu.click(main.menu.start_button)
	check("Start opens the heart scene", main.opened == SCENE, main.opened)
	main.free()


## The name cards and their slots look finished, and take their colors from
## ui_theme.gd.
func _test_tag_look() -> void:
	await _settle()
	var sides := {}
	for node_name in LABELS:
		var looks := _label(node_name).get_node_or_null("Mesh")
		check("the %s card has the name tag look" % node_name, looks is NameTag and looks.get_node_or_null("Edge") != null
			and looks.get_node_or_null("Card") != null)
		if looks is NameTag:
			sides[node_name] = looks.side
			check("the %s card's edge is its side's color" % node_name, looks.edge_color() == UiTheme.tag_edge(looks.side), looks.edge_color())
		var words: Label3D = _label(node_name).get_node("Name")
		check("the %s card's words lie on the card, which does the turning" % node_name, words.billboard == BaseMaterial3D.BILLBOARD_DISABLED
			and words.outline_size == UiTheme.TAG_OUTLINE and looks.face_player)
		var look := _tag(node_name).get_node_or_null("Look")
		check("the %s slot has a frame, a plate, a line and a dot" % node_name, look is TagSlot and look.has_node("Frame")
			and look.has_node("Slot") and look.has_node("Line") and look.has_node("Dot"))
	check("the edge says the side: right side blue, left side red, valves grey",
		sides.get("RightAtrium") == "right" and sides.get("RightVentricle") == "right" and sides.get("LeftAtrium") == "left"
		and sides.get("LeftVentricle") == "left" and sides.get("Tricuspid") == "valve" and sides.get("Mitral") == "valve", sides)
	check("the three edge colors are different", UiTheme.TAG_EDGE_RIGHT != UiTheme.TAG_EDGE_LEFT
		and UiTheme.TAG_EDGE_LEFT != UiTheme.TAG_EDGE_VALVE and UiTheme.TAG_EDGE_RIGHT != UiTheme.TAG_EDGE_VALVE)
	var slot: TagSlot = _tag("Mitral").get_node("Look")
	check("an empty slot's line is faint", slot.line_color() == UiTheme.TAG_LINE and slot.line_color().a < 1.0)


## Right: the card turns green and its line goes solid. Wrong: the card
## shakes and goes back.
func _test_tag_feedback() -> void:
	await _settle()
	_put(_label("Mitral"), _tag("Mitral"))
	await _settle()
	var looks: NameTag = _label("Mitral").get_node("Mesh")
	var slot: TagSlot = _tag("Mitral").get_node("Look")
	check("a card on the right spot turns green", looks.edge_color() == UiTheme.TAG_EDGE_GOOD, looks.edge_color())
	check("and its line goes solid green", slot.is_placed() and slot.line_color() == UiTheme.TAG_EDGE_GOOD and slot.line_color().a == 1.0, slot.line_color())
	var wrong := _label("LeftAtrium")
	var home := wrong.global_position
	_put(wrong, _tag("RightVentricle"))
	await process_frame
	await process_frame
	var wrong_looks: NameTag = wrong.get_node("Mesh")
	check("a card on a wrong spot is back home at once, for the lesson", not wrong.is_installed and wrong.global_position.is_equal_approx(home))
	check("but its looks shake where it was let go, then slide back", wrong_looks.is_moving() and not wrong_looks.position.is_zero_approx())
	check("its edge stays its side's color", wrong_looks.edge_color() == UiTheme.TAG_EDGE_LEFT)
	check("the wrong slot doesn't turn green", not _tag("RightVentricle").get_node("Look").is_placed())
	var wait := wrong_looks.shake_time + wrong_looks.return_time + 0.2
	await create_timer(wait).timeout
	check("after the shake the card's looks are back on the card", not wrong_looks.is_moving() and wrong_looks.position.is_zero_approx()
		and wrong_looks.to_local(wrong.get_node("Name").global_position).is_equal_approx(Vector3(0, 0, UiTheme.TAG_SIZE.z / 2.0 + 0.004)))
	wrong.grab()
	check("a card taken up again is whole in the hand", wrong_looks.position.is_zero_approx())
	wrong.cancel_grab()


## A slot's dot lights while a card is held near it, for any card, so the
## light never gives the answer away.
func _test_slot_lights_for_a_near_card() -> void:
	await _settle_looks()
	var slot: TagSlot = _tag("Tricuspid").get_node("Look")
	check("no dot is lit when nothing is held", not slot.is_lit())
	var card := _label("LeftVentricle")
	card.grab()
	card.global_position = _tag("Tricuspid").global_position + Vector3(0.1, 0.05, 0.05)
	await _settle_looks()
	check("holding a card near a slot lights its dot, even the wrong card", slot.is_lit())
	card.global_position = _tag("Tricuspid").global_position
	await _settle_looks()
	check("only the slot the card would drop into lights, not its neighbors",
		slot.is_lit() and not _tag("RightAtrium").get_node("Look").is_lit() and not _tag("RightVentricle").get_node("Look").is_lit())
	check("a slot far away stays dark", not _tag("LeftAtrium").get_node("Look").is_lit())
	card.global_position = _tag("Tricuspid").global_position + Vector3(0, 0, UiTheme.TAG_NEAR + 0.2)
	await _settle_looks()
	check("moving away puts it out", not slot.is_lit())
	card.cancel_grab()
	var drop: GrabbableObject = scene.get_node("BloodDrop")
	drop.grab()
	drop.global_position = _tag("Tricuspid").global_position
	await _settle_looks()
	check("the blood drop is not a card: no slot lights for it", not slot.is_lit())
	drop.cancel_grab()
	_put(_label("Tricuspid"), _tag("Tricuspid"))
	await _settle_looks()
	card.grab()
	card.global_position = _tag("Tricuspid").global_position
	await _settle_looks()
	check("a filled slot doesn't light", not slot.is_lit())
	check("a filled slot's empty-slot frame hides behind its card", not slot.get_node("Frame").visible and not slot.get_node("Slot").visible)
	card.cancel_grab()


## One short line per part, from the lesson's data, shown under the card
## once it is on the right spot.
func _test_every_tag_has_its_fact() -> void:
	await _settle()
	var objects: Dictionary = scene.lesson.objects
	for node_name in LABELS:
		var data: Dictionary = objects.get("Labels/" + node_name, {})
		var fact := str(data.get("fact", ""))
		check("the %s tag has its fact in the lesson's data" % node_name, fact != "", data)
		check("the %s fact starts with the part's name and stays short" % node_name,
			fact.begins_with(str(data.get("label", "")) + ": ") and fact.length() <= 64, fact)
		var line: Label3D = _label(node_name).get_node_or_null("Fact")
		check("the %s card has a line for its fact, hidden until it is placed" % node_name,
			line != null and line.text == fact and not line.visible)
		if line:
			var lines := ceili(ThemeDB.fallback_font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.font_size).x / line.width)
			check("the %s fact fits in two lines under its card" % node_name, lines <= 2, lines)
	_put(_label("RightAtrium"), _tag("RightAtrium"))
	await _settle()
	var shown: Label3D = _label("RightAtrium").get_node("Fact")
	check("a card on the right spot shows its fact", shown.visible and shown.text == objects["Labels/RightAtrium"].fact)
	_put(_label("RightVentricle"), _tag("LeftVentricle"))
	await _settle()
	check("a card on a wrong spot shows no fact", not _label("RightVentricle").get_node("Fact").visible)
	check("the blood drop has no fact", scene.get_node("BloodDrop").get_node_or_null("Fact") == null
		and not scene.get_node("BloodDrop").spec.has("fact"))


## Seen from any side, a card faces the viewer and its words are in front of
## it: the bug was words that faced the viewer alone and slid half behind
## their own card.
func _test_card_words_never_hide_behind_the_card() -> void:
	await _settle()
	_place_all_labels()
	await _settle()
	var heart: Vector3 = scene.get_node("Heart").global_position
	var problems := []
	for degrees in [0, 35, 70, -35, -70, 110, 180]:
		var eye := heart + Vector3(sin(deg_to_rad(degrees)), 0.2, cos(deg_to_rad(degrees))) * 2.2
		for node_name in LABELS:
			var card: NameTag = _label(node_name).get_node("Mesh")
			card.face(eye)
			var to_eye := eye - card.global_position
			to_eye.y = 0.0
			if card.front().angle_to(to_eye.normalized()) > deg_to_rad(2.0):
				problems.append("%s at %d: the card doesn't face the viewer" % [node_name, degrees])
			if absf(card.global_transform.basis.y.normalized().dot(Vector3.UP) - 1.0) > 0.001:
				problems.append("%s at %d: the card isn't upright" % [node_name, degrees])
			for part in ["Name", "Fact"]:
				var words: Label3D = _label(node_name).get_node(part)
				if words.global_transform.basis.z.normalized().angle_to(card.front()) > deg_to_rad(1.0):
					problems.append("%s %s at %d: the words aren't flat on the card" % [node_name, part, degrees])
				# Every corner of the words must be in front of the card's face.
				var half := 0.16 if part == "Name" else 0.2
				for side in [-1.0, 1.0]:
					var corner: Vector3 = words.global_transform * Vector3(side * half, 0, 0)
					var ahead: float = (corner - card.global_position).dot(card.front())
					if ahead < UiTheme.TAG_SIZE.z / 2.0:
						problems.append("%s %s at %d: the words dip behind the card (%.3f)" % [node_name, part, degrees, ahead])
	check("from seven sides, every card faces the viewer with its words in front of it", problems.is_empty(), problems)
	var looks: NameTag = _label("Mitral").get_node("Mesh")
	var before := looks.front()
	looks.face(_label("Mitral").global_position + Vector3(0, 3, 0))
	check("a viewer straight above doesn't spin the card", looks.front().is_equal_approx(before))
	_label("LeftAtrium").get_node("Mesh").face(heart + Vector3(2, 0, 0))
	var wrong: GrabbableObject = _label("LeftAtrium")
	check("a card that has turned is still in its slot, so only its looks turned", wrong.is_installed
		and wrong.global_position.is_equal_approx(_tag("LeftAtrium").snap_transform().origin))


## From where the player starts, no floating name sits on top of another
## piece of text.
func _test_no_name_is_written_over_another() -> void:
	await _settle()
	_place_all_labels()
	await _settle()
	var camera: Camera3D = scene.get_node("Room").camera
	var boxes := {}
	for node_name in LABELS:
		var fact: Label3D = _label(node_name).get_node("Fact")
		var at := camera.unproject_position(fact.global_position)
		var scale := camera.unproject_position(fact.global_position + camera.global_transform.basis.x * 0.1).distance_to(at) / 0.1
		boxes["%s fact" % node_name] = Rect2(at - Vector2(UiTheme.TAG_FACT_WIDTH / 2.0, 0) * scale, Vector2(UiTheme.TAG_FACT_WIDTH, 0.07) * scale)
	for node_name in ["BloodDrop", "NewValve"]:
		var words: Label3D = scene.get_node(node_name + "/Name")
		var at := camera.unproject_position(words.global_position)
		var scale := camera.unproject_position(words.global_position + camera.global_transform.basis.x * 0.1).distance_to(at) / 0.1
		var width: float = words.text.length() * 0.017
		boxes["%s name" % node_name] = Rect2(at - Vector2(width / 2.0, 0.02) * scale, Vector2(width, 0.04) * scale)
	var clashes := []
	var keys := boxes.keys()
	for i in keys.size():
		for n in range(i + 1, keys.size()):
			if boxes[keys[i]].intersects(boxes[keys[n]]):
				clashes.append("%s over %s" % [keys[i], keys[n]])
	check("the loose objects' names are clear of the cards' facts", clashes.is_empty(), clashes)
