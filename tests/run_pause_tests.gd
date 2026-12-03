extends "res://tests/suite.gd"
## The pause panel (scripts/ui/pause_panel.gd): what it shows, how it opens and
## closes, the four buttons, and the two press guard on "Restart lesson".
##
##   godot --headless --script res://tests/run_pause_tests.gd

const PausePanel := preload("res://scripts/ui/pause_panel.gd")

var made: Array[Node] = []


func tests() -> Array:
	return [_test_starts_hidden, _test_open_and_close, _test_title_and_progress,
		_test_set_before_in_tree, _test_buttons_emit, _test_restart_needs_two_presses,
		_test_restart_resets, _test_buttons_fit, _test_text,
		_test_room_menu_button, _test_heart_pauses, _test_pause_buttons_in_the_lesson, _test_pause_after_the_end]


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


## A panel in the tree, opened and drawn once.
func _panel(opened := true) -> Node3D:
	var panel := PausePanel.new()
	_add(panel)
	await process_frame
	await process_frame
	if opened:
		panel.open()
		await process_frame
	return panel


## Counts how many times each signal fires, by name.
func _listen(panel: Node3D) -> Dictionary:
	var counts := {"resume": 0, "repeat": 0, "restart": 0, "menu": 0}
	panel.resume_pressed.connect(func() -> void: counts.resume += 1)
	panel.repeat_pressed.connect(func() -> void: counts.repeat += 1)
	panel.restart_pressed.connect(func() -> void: counts.restart += 1)
	panel.menu_pressed.connect(func() -> void: counts.menu += 1)
	return counts


func _test_starts_hidden() -> void:
	var panel := await _panel(false)
	check("it starts hidden", not panel.visible and not panel.is_open())
	check("it is made for 0.8 m at 1000 pixels per meter", panel.size == Vector2(0.8, 0.8) and panel.pixels_per_meter == 1000.0)
	check("its drawing area is 800 by 800", panel.viewport.size == Vector2i(800, 800), panel.viewport.size)


func _test_open_and_close() -> void:
	var panel := await _panel(false)
	panel.open()
	check("open shows it", panel.visible and panel.is_open())
	panel.close()
	check("close hides it", not panel.visible and not panel.is_open())
	panel.open()
	panel.open()
	check("opening twice leaves it open", panel.is_open())
	panel.close()
	panel.close()
	check("closing twice leaves it closed", not panel.is_open())


func _test_title_and_progress() -> void:
	var panel := await _panel()
	panel.set_lesson("The human heart")
	panel.set_progress("5 of 14 steps done")
	check("the title shows", panel.text().contains("The human heart"), panel.text())
	check("the progress shows", panel.text().contains("5 of 14 steps done"), panel.text())
	panel.set_progress("6 of 14 steps done")
	check("the progress can change", panel.text().contains("6 of 14 steps done") and not panel.text().contains("5 of 14"), panel.text())
	panel.set_lesson("Sorting shapes")
	check("the title can change", panel.text().contains("Sorting shapes") and not panel.text().contains("heart"), panel.text())


func _test_set_before_in_tree() -> void:
	var panel := PausePanel.new()
	panel.set_lesson("Early title")
	panel.set_progress("1 of 3 steps done")
	_add(panel)
	await process_frame
	await process_frame
	check("a title set before the panel is in the tree still shows", panel.text().contains("Early title"), panel.text())
	check("so does progress set before it", panel.text().contains("1 of 3 steps done"), panel.text())
	check("and it is still hidden", not panel.is_open())


func _test_buttons_emit() -> void:
	var panel := await _panel()
	var counts := _listen(panel)
	panel.click(panel.resume_button)
	check("Resume says so, once", counts == {"resume": 1, "repeat": 0, "restart": 0, "menu": 0}, counts)
	panel.click(panel.repeat_button)
	check("What do I do next? says so, once", counts == {"resume": 1, "repeat": 1, "restart": 0, "menu": 0}, counts)
	panel.click(panel.menu_button)
	check("All lessons says so, once", counts == {"resume": 1, "repeat": 1, "restart": 0, "menu": 1}, counts)
	check("the panel doesn't close itself, the lesson decides", panel.is_open())


func _test_restart_needs_two_presses() -> void:
	var panel := await _panel()
	var counts := _listen(panel)
	check("restart starts out as Restart lesson", panel.restart_button.text == "Restart lesson", panel.restart_button.text)
	panel.click(panel.restart_button)
	check("the first press only asks to be sure", panel.restart_button.text == "Press again to restart" and counts.restart == 0, [panel.restart_button.text, counts])
	panel.click(panel.restart_button)
	check("the second press restarts, once", counts.restart == 1, counts)
	check("and the button is back to normal", panel.restart_button.text == "Restart lesson", panel.restart_button.text)
	panel.click(panel.restart_button)
	check("the next press asks again", counts.restart == 1 and panel.restart_button.text == "Press again to restart", counts)


func _test_restart_resets() -> void:
	var panel := await _panel()
	var counts := _listen(panel)
	panel.click(panel.restart_button)
	panel.close()
	panel.open()
	await process_frame
	check("closing and opening puts the button back", panel.restart_button.text == "Restart lesson", panel.restart_button.text)
	panel.click(panel.restart_button)
	check("so the next press is a first press again", counts.restart == 0 and panel.restart_button.text == "Press again to restart", counts)
	panel.close()
	check("closing resets it too", panel.restart_button.text == "Restart lesson", panel.restart_button.text)
	panel.open()
	await process_frame
	for other in ["resume_button", "repeat_button", "menu_button"]:
		panel.click(panel.restart_button)
		panel.click(panel.get(other))
		check("pressing %s puts the button back" % other, panel.restart_button.text == "Restart lesson", panel.restart_button.text)
	panel.click(panel.restart_button)
	panel.click(panel.resume_button)
	panel.click(panel.restart_button)
	check("a press after another button is a first press, so nothing restarts", counts.restart == 0, counts)


func _test_buttons_fit() -> void:
	var panel := await _panel()
	var inside := Rect2(Vector2.ZERO, Vector2(panel.viewport.size))
	for button in [panel.resume_button, panel.repeat_button, panel.restart_button, panel.menu_button]:
		var rect: Rect2 = button.get_global_rect()
		check("the %s button fits on the panel" % button.name, inside.encloses(rect), rect)
		check("the %s button is tall and wide enough to point at" % button.name, rect.size.y >= 70 and rect.size.x > 300, rect.size)
	panel.click(panel.restart_button)
	await process_frame
	var rect: Rect2 = panel.restart_button.get_global_rect()
	check("the button still fits when it asks to be sure", inside.encloses(rect) and rect.size.y >= 70, rect)
	var below: bool = panel.menu_button.get_global_rect().position.y >= panel.restart_button.get_global_rect().end.y
	check("the buttons are in a column, in order", panel.resume_button.get_global_rect().end.y <= panel.repeat_button.get_global_rect().position.y and below)
	check("Resume is the main button", panel.resume_button.get_theme_stylebox("normal") != panel.repeat_button.get_theme_stylebox("normal"))


func _test_text() -> void:
	var panel := await _panel()
	panel.set_lesson("The human heart")
	panel.set_progress("5 of 14 steps done")
	var expected := "Paused\nThe human heart\n5 of 14 steps done\nResume\nWhat do I do next?\nRestart lesson\nAll lessons"
	check("text lists the chip, title, progress and each button", panel.text() == expected, panel.text())
	panel.click(panel.restart_button)
	check("text shows the sure question on the restart button", panel.text().ends_with("Press again to restart\nAll lessons"), panel.text())


func _heart() -> Node3D:
	var scene: Node3D = load("res://lessons/biology/heart/heart.tscn").instantiate()
	scene.menu_scene = ""
	scene.finish_delay = 0.0
	scene.question_delay = 0.0
	root.add_child(scene)
	made.append(scene)
	return scene


func _put(scene: Node3D, object_path: String, zone_path: String) -> void:
	var object: Node = scene.get_node(object_path)
	var zone: Node = scene.get_node(zone_path)
	object.grab()
	object.global_position = zone.snap_transform().origin
	object.drop(zone)


func _test_room_menu_button() -> void:
	var room: Node3D = load("res://scenes/room.tscn").instantiate()
	root.add_child(room)
	made.append(room)
	var count := [0]
	room.menu_pressed.connect(func() -> void: count[0] += 1)
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	room._unhandled_input(esc)
	check("on a laptop, Esc is the menu button", count[0] == 1, count[0])
	esc.pressed = false
	room._unhandled_input(esc)
	check("letting go of it isn't a second press", count[0] == 1, count[0])
	room._on_hand_button("menu_button")
	room._on_hand_button("by_button")
	check("on the controllers, the menu button and B or Y are", count[0] == 3, count[0])
	room._on_hand_button("trigger_click")
	room._on_hand_button("grip_click")
	check("the buttons that grab and point are not", count[0] == 3, count[0])


func _test_heart_pauses() -> void:
	var scene := _heart()
	var panel: Node3D = scene.get_node_or_null("PausePanel")
	check("the heart lesson has a pause panel, hidden", panel != null and not panel.is_open())
	if panel == null:
		return
	_put(scene, "Labels/RightAtrium", "Heart/Tags/RightAtrium")
	check("playing, the clock runs", scene.runner.state == scene.runner.State.RUNNING and not scene.runner.is_paused())
	scene.get_node("Room").menu_pressed.emit()
	check("the menu button opens the pause panel", panel.is_open() and scene.is_paused())
	check("it names the lesson and how far along the player is", panel.text().begins_with("Paused\nInside the heart\n1 of 17 steps done"), panel.text())
	check("the clock stops while it is open", scene.runner.is_paused())
	scene.get_node("Room").menu_pressed.emit()
	check("the menu button again closes it and the clock runs on", not panel.is_open() and not scene.runner.is_paused() and not scene.is_paused())


func _test_pause_buttons_in_the_lesson() -> void:
	var scene := _heart()
	var panel: Node3D = scene.get_node("PausePanel")
	await process_frame
	await process_frame
	_put(scene, "Labels/RightAtrium", "Heart/Tags/RightAtrium")
	scene.toggle_pause()
	await process_frame
	await process_frame
	panel.click(panel.resume_button)
	check("Resume closes the panel", not panel.is_open() and not scene.runner.is_paused())
	scene.toggle_pause()
	await process_frame
	panel.click(panel.repeat_button)
	for i in 3:
		await process_frame
	check("What do I do next closes it and the tutor says the step to do", not panel.is_open() and scene.last_message.begins_with("Next: Label the right ventricle"), scene.last_message)
	check("asking that way is free: no hint is counted", scene.runner.hints() == 0, scene.runner.hints())
	scene.toggle_pause()
	await process_frame
	scene.menu_scene = ""
	panel.click(panel.menu_button)
	check("All lessons leaves the lesson", scene._left)


func _test_pause_after_the_end() -> void:
	var scene := _heart()
	var panel: Node3D = scene.get_node("PausePanel")
	scene.runner.state = scene.runner.State.DONE
	scene.toggle_pause()
	check("once the lesson is over there is nothing to pause", not panel.is_open())
