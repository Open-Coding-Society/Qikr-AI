extends Node3D
## The script on the root of every lesson scene. The scene says *where*
## things are; data/lessons.json says *what* they are, what the student reads
## and how the lesson is scored. So a new lesson is a new scene plus a data
## entry, with no new code.
##
## What the scene needs:
##   Room            an instance of scenes/room.tscn (camera, hands, pointer)
##   TutorPanel      scripts/ui/tutor_panel.gd (optional)
##   SuccessScreen   scripts/ui/success_screen.gd (optional)
##   Caption         a Label3D near the action (optional): it shows the first
##                   sentence of what the tutor says, where the player is
##                   already looking
##   QuizPanel       scripts/ui/quiz_panel.gd, when the lesson has "answer"
##                   steps: their questions come up on it
##   PausePanel      scripts/ui/pause_panel.gd (optional): the room's menu
##                   button opens it
##   Sounds          scripts/core/sounds.gd (optional): it is played "grab",
##                   "right", "wrong" and "done" as those things happen
##   and, when the lesson has an "explore" entry, a
##   scripts/core/exploded_view.gd at its `node` path
##   and, for each of the lesson's "controls", a scripts/ui/choice_bar.gd at
##   its `node` path and something with set_value() at its `target` path
##   and a GrabbableObject or SnapZone at every node path the lesson's data
##   names (its objects, each step's zone and decoys).
##
## On load it gives each object and zone its data, then turns grabs, drops
## and button presses into lesson runner calls, tutor hints and panel
## updates. When the runner finishes it saves the result and shows the
## success screen.

const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")
const LessonRunner := preload("res://scripts/core/lesson_runner.gd")
const StepChecker := preload("res://scripts/core/step_checker.gd")
const SnapZone := preload("res://scripts/core/snap_zone.gd")
const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")

## The lesson's id in data/lessons.json.
@export var lesson_id: String = ""
## Where "Leave lesson" and "All lessons" go.
@export_file("*.tscn") var menu_scene := "res://scenes/main.tscn"

## Seconds between the last step and the success screen, so the player sees
## what their last move did before a panel comes up in front of it.
@export var finish_delay := 3.0
## In the headset the success screen comes up this far in front of the
## player (meters), wherever they are standing.
@export var success_distance := 1.4
## Seconds before a question comes up after the move that led to it, for
## the same reason as `finish_delay`.
@export var question_delay := 2.0

## Emitted when the lesson is over and its result is saved.
signal lesson_finished(result: Dictionary)

var lesson: Dictionary = {}
var runner: LessonRunner
var objects: Array[GrabbableObject] = []
## Every zone the lesson uses, by node path, and the step each one is for.
var zones: Dictionary = {}
var zone_steps: Dictionary = {}
## Decoy zones: node path -> {step_id, name}.
var decoys: Dictionary = {}
## The answers picked so far: step id -> the right choice's place.
var answers: Dictionary = {}
## The step whose question is on the quiz panel now ("" for none).
var asking := ""
## The lesson's controls by id: {bar, target, data, chosen}.
var controls: Dictionary = {}
## The lesson's exploded view (scripts/core/exploded_view.gd), when its
## data has an "explore" entry.
var explore: Node = null
## What is wrong with the scene or the data (also printed as errors).
var problems: PackedStringArray = []
## Where lessons come from; tests set it before the scene enters the tree.
var catalog = null
## The last thing the tutor said, and how it was framed.
var last_message := ""

var _said := 0
var _left := false
var _saved_on_leaving := false
var _question_coming := false

@onready var room: Node = get_node_or_null("Room")
@onready var tutor_panel: Node = get_node_or_null("TutorPanel")
@onready var success_screen: Node = get_node_or_null("SuccessScreen")
@onready var caption: Label3D = get_node_or_null("Caption") as Label3D
@onready var sounds: Node = get_node_or_null("Sounds")
@onready var quiz_panel: Node = get_node_or_null("QuizPanel")
@onready var pause_panel: Node = get_node_or_null("PausePanel")


func _ready() -> void:
	if catalog == null:
		catalog = LessonCatalog.shared()
	lesson = catalog.lesson(lesson_id)
	if lesson.is_empty():
		_problem('there is no lesson "%s" in data/lessons.json' % lesson_id)
		if tutor_panel:
			tutor_panel.show_message("This lesson couldn't be loaded: %s" % lesson_id, "warn")
			tutor_panel.exit_pressed.connect(leave)
		return
	runner = LessonRunner.new(lesson)
	_apply_data()
	runner.finished.connect(_on_finished)
	if room and room.get("grabber"):
		room.grabber.object_grabbed.connect(_on_grabbed)
	if room and room.has_signal("player_away"):
		room.player_away.connect(func(away: bool) -> void: runner.pause() if away else runner.resume())
	if tutor_panel:
		tutor_panel.set_lesson(lesson.title)
		tutor_panel.hint_pressed.connect(give_hint)
		tutor_panel.exit_pressed.connect(leave)
	if success_screen:
		success_screen.replay_pressed.connect(replay)
		success_screen.menu_pressed.connect(leave)
	if pause_panel:
		if room and room.has_signal("menu_pressed"):
			room.menu_pressed.connect(toggle_pause)
		pause_panel.set_lesson(lesson.title)
		pause_panel.resume_pressed.connect(toggle_pause)
		pause_panel.repeat_pressed.connect(_on_pause_repeat)
		pause_panel.restart_pressed.connect(replay)
		pause_panel.menu_pressed.connect(leave)
	if quiz_panel:
		quiz_panel.answered.connect(answer)
		quiz_panel.next_pressed.connect(next_question)
	_setup_explore()
	_setup_controls()
	_update_guides()
	say("", {"event": "intro"})


## Away from the lesson (the headset came off, the window lost focus): the
## clock stops, so the time on the result is time spent learning.
func _notification(what: int) -> void:
	if runner == null:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		runner.pause()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		runner.resume()


## Gives the scene's objects and zones their data. The data is the one place
## types, names and hints live; the scene only places the nodes.
func _apply_data() -> void:
	for path in lesson.objects:
		var object := get_node_or_null(path) as GrabbableObject
		if object == null:
			_problem('object "%s" isn\'t a GrabbableObject in %s' % [path, scene_file_path])
			continue
		object.describe(LessonCatalog.object_spec(lesson, path))
		objects.append(object)
	for step in lesson.steps:
		if not step.has("zone"):
			continue
		var zone := _zone_at(step.zone)
		if zone == null:
			continue
		zone.accepts = StringName(str(step.get("accepts", "")))
		zone.display_name = str(step.get("zone_name", ""))
		zone.pass_through = step.get("pass_through", false)
		zone.judge_with = _judge_drop.bind(step.id)
		zones[step.zone] = zone
		zone_steps[zone] = step.id
		zone.snapped.connect(_on_snapped)
		zone.rejected.connect(_on_rejected)
		zone.removed.connect(_on_removed)
		var step_decoys: Dictionary = step.get("decoys", {})
		for path in step_decoys:
			var decoy := _zone_at(path)
			if decoy == null:
				continue
			decoy.accepts = zone.accepts
			decoy.display_name = str(step_decoys[path])
			decoy.judge_with = _judge_decoy.bind(step.id)
			decoy.rejected.connect(_on_rejected)
			decoys[decoy] = {"step_id": step.id, "name": decoy.display_name}
	if quiz_panel == null:
		for step in lesson.steps:
			if step.type == "answer":
				_problem('step "%s" asks a question, so %s needs a QuizPanel' % [step.id, scene_file_path])
				break
	# Anything grabbable or droppable the data doesn't list would never count.
	for node in find_children("*", "Node3D", true, false):
		if node is GrabbableObject and not objects.has(node):
			_problem('"%s" is in the scene but not in the lesson\'s objects' % get_path_to(node))
		elif node is SnapZone and not zone_steps.has(node) and not decoys.has(node):
			_problem('"%s" is in the scene but no step uses it' % get_path_to(node))


func _zone_at(path: String) -> SnapZone:
	var zone := get_node_or_null(path) as SnapZone
	if zone == null:
		_problem('zone "%s" isn\'t a SnapZone in %s' % [path, scene_file_path])
	return zone


## Fills each control's panel with its choices and puts the first one in use.
func _setup_controls() -> void:
	for control in lesson.get("controls", []):
		var bar := get_node_or_null(str(control.node))
		var target := get_node_or_null(str(control.target))
		if bar == null or not bar.has_method("set_choices"):
			_problem('control "%s" needs a choice bar at "%s" in %s' % [control.id, control.node, scene_file_path])
			continue
		if target == null or not target.has_method("set_value"):
			_problem('control "%s" has nothing to set at "%s" in %s' % [control.id, control.target, scene_file_path])
			continue
		bar.set_choices(control.title, control.options)
		bar.chosen.connect(func(option_id: String) -> void: choose(control.id, option_id))
		controls[control.id] = {"bar": bar, "target": target, "data": control, "chosen": ""}
		choose(control.id, control.options[0].id, true)


## Gives the lesson's exploded view the words for each part.
func _setup_explore() -> void:
	var data: Dictionary = lesson.get("explore", {})
	if data.is_empty():
		return
	var view := get_node_or_null(str(data.get("node", "")))
	if view == null or not view.has_method("describe"):
		_problem('"explore" needs an exploded view at "%s" in %s' % [data.get("node", ""), scene_file_path])
		return
	explore = view
	if explore.has_signal("changed"):
		explore.changed.connect(func(open: bool) -> void: _play("apart" if open else "together"))
	explore.describe(data.get("parts", {}), str(data.get("locked", "")))


## Puts the model back together when a panel is about to come up where its
## parts are spread out: a question, the pause panel, the success screen.
func _close_explore() -> void:
	if explore == null or not explore.get("is_open"):
		return
	for id in controls:
		var control: Dictionary = controls[id]
		if control.target != explore:
			continue
		var whole: Dictionary = control.data.options[0]
		control.target.set_value(float(whole.value))
		control.chosen = str(whole.id)
		control.bar.select(control.chosen)
		control.bar.set_note(str(whole.get("note", "")))


## A part with an "after" step keeps its name to itself until that step is
## done, so the exploded view never gives a label's answer away.
func _update_explore() -> void:
	if explore == null:
		return
	var known := {}
	var parts: Dictionary = lesson.explore.get("parts", {})
	for part in parts:
		var after := str(parts[part].get("after", ""))
		known[part] = after == "" or runner.is_done(after)
	explore.set_known(known)


## Picks one of a control's choices: sets its number in the scene, marks it
## on the panel, and has the tutor say what it means. `quiet` skips the
## words and the easing (the choice a lesson opens with). Not scored.
func choose(control_id: String, option_id: String, quiet := false) -> bool:
	var control: Dictionary = controls.get(control_id, {})
	for option in control.get("data", {}).get("options", []):
		if option.id != option_id:
			continue
		if quiet:
			control.target.set_value(float(option.value), true)
		else:
			control.target.set_value(float(option.value))
		control.chosen = option_id
		control.bar.select(option_id)
		var unit := str(control.data.get("unit", ""))
		control.bar.set_note(str(option.get("note", ("%d %s" % [int(option.value), unit]).strip_edges())))
		if not quiet:
			_play("tap")
			if str(option.get("say", "")) != "":
				_said += 1
				_show(option.say, "info")
		return true
	return false


## Asks the tutor about a moment and shows the answer on the panel. An
## answer that arrives after a newer question was asked is dropped.
func say(step_id: String, context: Dictionary, kind := "info") -> void:
	_said += 1
	var mine := _said
	var text: String = await _ask(step_id, context)
	if mine == _said:
		_show(text, kind)


## The Hint button: counts a hint and asks the tutor about the current step.
func give_hint() -> void:
	if runner == null or runner.state == LessonRunner.State.DONE:
		return
	var step_id := runner.current_step_id()
	runner.record_hint(step_id)
	say(step_id, {"event": "ask"})


## True while the pause panel is open.
func is_paused() -> bool:
	return pause_panel != null and pause_panel.is_open()


## Opens the pause panel in front of the player and stops the clock, or
## closes it and lets the clock run on. Nothing to pause once the lesson is
## over: the success screen has the same choices.
func toggle_pause() -> void:
	if pause_panel == null or runner == null:
		return
	if pause_panel.is_open():
		pause_panel.close()
		runner.resume()
		return
	if runner.state == LessonRunner.State.DONE or _left:
		return
	runner.pause()
	_close_explore()
	pause_panel.set_progress("%d of %d steps done" % [runner.done_count(), runner.total()])
	_bring_to_player(pause_panel)
	pause_panel.open()
	_play("tap")


## The pause panel's "What do I do next?": back to the lesson, with the
## tutor saying the step to do. It is a reminder, not a hint, so it is free.
func _on_pause_repeat() -> void:
	toggle_pause()
	say(runner.current_step_id(), {"event": "next"})


## Leaves for the lesson picker. A lesson left part way is still saved, as a
## run that wasn't completed, so a teacher can see where a student stopped.
func leave() -> void:
	if runner and runner.state == LessonRunner.State.RUNNING and not _saved_on_leaving:
		_save(runner.result())
		_saved_on_leaving = true
	_left = true
	_said += 1
	if is_inside_tree() and menu_scene != "" and ResourceLoader.exists(menu_scene):
		get_tree().change_scene_to_file(menu_scene)


func replay() -> void:
	_said += 1
	if is_inside_tree() and get_tree().current_scene == self:
		get_tree().reload_current_scene()


## The world as plain data, for the step checker.
func world() -> Dictionary:
	var zone_states := {}
	for path in zones:
		var zone: SnapZone = zones[path]
		var types := []
		for object in zone.installed_objects:
			types.append(String(object.object_type))
		zone_states[path] = {"filled": zone.is_filled(), "objects": types}
	return {"zones": zone_states, "answers": answers}


## The steps as the tutor panel shows them.
func step_states() -> Array:
	var current := runner.current_step_id()
	var states := []
	for step_id in runner.step_ids():
		var state := "locked"
		if runner.is_done(step_id):
			state = "done"
		elif step_id == current:
			state = "current"
		elif runner.is_available(step_id):
			state = "open"
		states.append({"id": step_id, "title": runner.step(step_id).get("title", ""), "state": state})
	return states


## The specs of every object that is in place, for the fit rules.
func _placed() -> Array:
	var specs := []
	for object in objects:
		if object.is_installed:
			specs.append(object.spec)
	return specs


## A drop on a step's zone. A wrong kind of object is a mistake only among
## zones that are a choice for it: a label on the wrong label slot counts,
## but a label let go over a place meant for something else entirely does
## not; it just goes home.
func _judge_drop(zone: SnapZone, object: GrabbableObject, step_id: String) -> Dictionary:
	var verdict := runner.judge(step_id, object.spec, _placed())
	if verdict.get("outcome") == "wrong_object" and not _is_choice_for(zone, object):
		return {"outcome": "ignored"}
	return verdict


## A drop on a decoy: the wrong place when its step is the thing to do now
## and the object is the one that step takes. Too early is said here just as
## it is on the right place, so a decoy never gives itself away by staying
## quiet. Anything else is nothing.
func _judge_decoy(_zone: SnapZone, object: GrabbableObject, step_id: String) -> Dictionary:
	var verdict := runner.judge(step_id, object.spec, _placed())
	match verdict.get("outcome"):
		"ok":
			return {"outcome": "wrong_place"}
		"too_early":
			return verdict
	return {"outcome": "ignored"}


## True when the zone belongs to a group of zones (it and its siblings) that
## this kind of object can go in.
func _is_choice_for(zone: SnapZone, object: GrabbableObject) -> bool:
	for sibling in zone.get_parent().get_children():
		if sibling is SnapZone and sibling.accepts == object.object_type:
			return true
	return false


func _on_grabbed(_object: GrabbableObject) -> void:
	runner.start()
	_play("grab")


func _on_snapped(zone: SnapZone, _object: GrabbableObject) -> void:
	var step_id: String = zone_steps[zone]
	var step := runner.step(step_id)
	if not StepChecker.is_done(step, world()) or not runner.complete_step(step_id):
		return
	_apply_effects(step.get("effects", []))
	_update_guides()
	if runner.state == LessonRunner.State.DONE:
		return
	_play("right")
	_said += 1
	var mine := _said
	var praise: String = await _ask(step_id, {"event": "step_done"})
	var next_id := runner.current_step_id()
	var next: String = await _ask(next_id, {"event": "next"}) if next_id != "" else ""
	if mine == _said:
		_show("%s\n\n%s" % [praise, next] if next != "" else praise, "good")


func _on_rejected(zone: SnapZone, object: GrabbableObject, verdict: Dictionary) -> void:
	var step_id: String = zone_steps.get(zone, decoys.get(zone, {}).get("step_id", ""))
	var outcome := str(verdict.get("outcome", "wrong_object"))
	runner.record_mistake(step_id, outcome, "%s on %s" % [object.display_name, zone.display_name])
	_play("wrong")
	var context := {
		"event": outcome,
		"object": object.display_name,
		"zone": zone.display_name,
		"problem": verdict.get("problem", ""),
		"missing": verdict.get("missing", []),
	}
	say(step_id, context, "warn")


func _on_removed(zone: SnapZone, _object: GrabbableObject) -> void:
	if runner.reopen_step(zone_steps[zone]):
		_update_guides()


func _on_finished(result: Dictionary) -> void:
	for zone in zone_steps:
		zone.locked = true
	for zone in decoys:
		zone.locked = true
	var saves := get_node_or_null("/root/SaveService")
	_save(result)
	var progress: Dictionary = saves.progress(lesson_id) if saves else {}
	if tutor_panel:
		tutor_panel.set_buttons_enabled(false)
	lesson_finished.emit(result)
	_play("done")
	_said += 1
	var mine := _said
	_show_success_later(result, progress)
	var words: String = await _ask("", {
		"event": "lesson_done",
		"score": result.score,
		"time": "%d:%02d" % [result.duration_s / 60, result.duration_s % 60],
		"mistakes": result.mistakes,
	})
	if mine != _said or not is_inside_tree():
		return
	_show(words, "good")
	if success_screen and success_screen.visible:
		success_screen.set_tutor_text(words)


## Brings the success screen up after `finish_delay`.
func _show_success_later(result: Dictionary, progress: Dictionary) -> void:
	if success_screen == null:
		return
	if finish_delay > 0.0 and is_inside_tree():
		await get_tree().create_timer(finish_delay).timeout
	if not is_instance_valid(self) or not is_inside_tree() or _left:
		return
	if quiz_panel:
		quiz_panel.visible = false
	_close_explore()
	_bring_to_player(success_screen)
	success_screen.show_result(lesson, result, progress, last_message if runner.state == LessonRunner.State.DONE else "")


## In the headset, puts a panel in front of the player, facing them, where
## they are standing now. On a laptop it stays where the scene put it.
func _bring_to_player(panel: Node3D) -> void:
	if room == null or not room.get("in_vr"):
		return
	var view := get_viewport().get_camera_3d()
	if view == null:
		return
	var ahead := -view.global_transform.basis.z
	ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD
	panel.global_position = view.global_position + ahead * success_distance + Vector3(0, -0.12, 0)
	panel.look_at(panel.global_position + ahead, Vector3.UP)


func _save(result: Dictionary) -> void:
	var saves := get_node_or_null("/root/SaveService")
	if saves:
		saves.record_result(lesson_id, result.step_results, result.score, result.duration_s,
			{"completed": result.completed, "hints": result.hints, "started_at": result.started_at})


## Carries out a step's effects: tint a node, or show or hide one.
func _apply_effects(effects: Array) -> void:
	for effect in effects:
		var node := get_node_or_null(str(effect.get("node", ""))) as Node3D
		if node == null:
			_problem('effect node "%s" isn\'t in %s' % [effect.get("node", ""), scene_file_path])
			continue
		if effect.has("show"):
			node.visible = effect.show
			# A view that shows or hides this node itself needs to know.
			if is_inside_tree():
				get_tree().call_group(&"views", "note_shown", node, effect.show)
		if effect.has("tint"):
			tint(node, Color.html(effect.tint))


## Colors every mesh under a node.
static func tint(node: Node3D, color: Color) -> void:
	var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for mesh in meshes:
		var material := StandardMaterial3D.new()
		var old = mesh.material_override if mesh.material_override else (mesh.mesh.surface_get_material(0) if mesh.mesh and mesh.mesh.get_surface_count() > 0 else null)
		if old is StandardMaterial3D:
			material = old.duplicate()
		material.albedo_color = color
		mesh.material_override = material


## Refreshes the panel's steps and lights up where the next step happens.
## A step with decoys lights them too, so the glow never gives the answer
## away, and a step with "guide": false lights nothing: finding the place is
## the task.
func _update_guides() -> void:
	var current := runner.current_step_id()
	var guided: bool = runner.step(current).get("guide", true) and runner.state != LessonRunner.State.DONE
	for zone in zone_steps:
		zone.set_highlight(guided and zone_steps[zone] == current and not zone.is_filled())
	for zone in decoys:
		zone.set_highlight(guided and decoys[zone].step_id == current)
	# A zone's marker shows there is a place there. It appears once the
	# lesson has reached that group of zones, and goes when the zone is done.
	var reached := {}
	for zone in zone_steps:
		if runner.is_done(zone_steps[zone]) or runner.is_available(zone_steps[zone]):
			reached[zone.get_parent()] = true
	for zone in zone_steps:
		zone.set_marker(reached.has(zone.get_parent()) and not zone.is_filled() and runner.state != LessonRunner.State.DONE)
	if tutor_panel:
		tutor_panel.set_steps(step_states())
	_update_explore()
	_bring_question()


## When the step to do now is a question and nothing is on the quiz panel,
## brings the question up after `question_delay`.
func _bring_question() -> void:
	if quiz_panel == null or asking != "" or _question_coming or runner.state == LessonRunner.State.DONE:
		return
	if runner.step(runner.current_step_id()).get("type") != "answer":
		return
	_question_coming = true
	if question_delay > 0.0 and is_inside_tree():
		await get_tree().create_timer(question_delay).timeout
	_question_coming = false
	if not is_instance_valid(self) or not is_inside_tree() or _left or runner.state == LessonRunner.State.DONE:
		return
	var step_id := runner.current_step_id()
	var step := runner.step(step_id)
	if step.get("type") != "answer":
		return
	asking = step_id
	_close_explore()
	_bring_to_player(quiz_panel)
	quiz_panel.ask(step.question, step.choices, "Question %d of %d" % [_question_number(step_id), _question_count()])


func _question_count() -> int:
	var count := 0
	for step_id in runner.step_ids():
		if runner.step(step_id).get("type") == "answer":
			count += 1
	return count


func _question_number(step_id: String) -> int:
	var number := 0
	for other in runner.step_ids():
		if runner.step(other).get("type") == "answer":
			number += 1
		if other == step_id:
			break
	return number


## The player picked an answer to the question on the quiz panel. The right
## one finishes the step; a wrong one is a mistake, and the tutor nudges.
func answer(index: int) -> void:
	var step_id := asking
	if step_id == "" or runner.is_done(step_id) or runner.state == LessonRunner.State.DONE:
		return
	var step := runner.step(step_id)
	if index < 0 or index >= step.choices.size():
		return
	runner.start()
	_said += 1
	var mine := _said
	if index != int(step.answer):
		runner.record_mistake(step_id, "wrong_answer", str(step.choices[index]))
		_play("wrong")
		var nudge: String = await _ask(step_id, {"event": "wrong_answer", "object": str(step.choices[index])})
		if asking == step_id and is_inside_tree():
			quiz_panel.mark_wrong(index, nudge)
		if mine == _said:
			_show(nudge, "warn")
		return
	answers[step_id] = index
	if not StepChecker.is_done(step, world()) or not runner.complete_step(step_id):
		return
	_apply_effects(step.get("effects", []))
	_update_guides()
	if runner.state != LessonRunner.State.DONE:
		_play("right")
	var praise: String = await _ask(step_id, {"event": "step_done"})
	if asking != step_id or not is_inside_tree():
		return
	var more: bool = runner.step(runner.current_step_id()).get("type") == "answer" and runner.state != LessonRunner.State.DONE
	quiz_panel.mark_right(index, praise, "Next question" if more else "")
	if mine == _said:
		_show(praise, "good")


## The quiz panel's Next button: on to the next question, if there is one.
func next_question() -> void:
	if asking == "" or not runner.is_done(asking):
		return
	asking = ""
	if runner.step(runner.current_step_id()).get("type") == "answer":
		var wait := question_delay
		question_delay = 0.0
		_bring_question()
		question_delay = wait
	elif quiz_panel:
		quiz_panel.visible = false


## Asks the tutor and returns the words, without showing them. The tutor
## may take a while; if this scene is gone by then, nothing happens.
func _ask(step_id: String, context: Dictionary) -> String:
	var tutor := get_node_or_null("/root/TutorService") if is_inside_tree() else null
	if tutor == null:
		return ""
	var answer := {"text": ""}
	var waiting := func() -> void: answer.text = await tutor.get_hint(lesson_id, step_id, context)
	await waiting.call()
	return answer.text


func _show(text: String, kind: String) -> void:
	if text == "" or not is_inside_tree():
		return
	last_message = text
	if tutor_panel:
		tutor_panel.show_message(text, kind)
	if caption:
		caption.text = first_sentence(text)


## The first sentence of a message, for the caption.
static func first_sentence(text: String) -> String:
	var line := text.get_slice("\n", 0).strip_edges()
	for mark in [". ", "! ", "? "]:
		var at := line.find(mark)
		if at >= 0:
			line = line.left(at + 1)
	return line


func _play(sound: String) -> void:
	if sounds and sounds.has_method("play"):
		sounds.play(sound)


func _problem(message: String) -> void:
	problems.append(message)
	push_error("Lesson %s: %s" % [lesson_id, message])
