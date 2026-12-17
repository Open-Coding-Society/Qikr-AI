extends "res://tests/suite.gd"
## The settings panel (scripts/ui/settings_panel.gd): what it shows, what a
## press saves, and that it all fits on the panel.
##
##   godot --headless --script res://tests/run_settings_tests.gd

const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
const SaveServiceScript := preload("res://scripts/save/save_service.gd")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")

const TEST_SAVE := "user://test_settings_save.json"
const KEYS := ["comfort", "room", "height", "reach", "pointer_hand", "far_grab", "snap_turn", "motion", "volume"]

var saves: Node
var made: Array[Node] = []


func tests() -> Array:
	return [_test_starts_hidden, _test_open_shows_defaults, _test_open_shows_saved, _test_press_saves,
		_test_second_panel_sees_it, _test_choose_rejects, _test_done_closes, _test_everything_fits,
		_test_text, _test_without_saves,
		_test_new_settings_have_defaults, _test_room_follows_snap_turn, _test_sounds_follow_volume, _test_menu_opens_settings,
		_test_lesson_height, _test_lesson_size, _test_height_and_size_reach_the_heart,
		_test_black_room, _test_black_room_in_the_headset, _test_black_room_from_the_panel, _test_grab_from_afar, _test_gentle_motion]


func before_each() -> void:
	for node in made:
		if is_instance_valid(node):
			node.free()
	made.clear()
	if saves == null:
		saves = service("SaveService", SaveServiceScript)
	_clear_save()
	saves.use_sync(null)
	saves.use_backend(LocalSaveBackend.new(TEST_SAVE))


func after_all() -> void:
	for node in made:
		if is_instance_valid(node):
			node.free()
	made.clear()
	_clear_save()


func _clear_save() -> void:
	for suffix in ["", ".tmp", ".bak", ".bad"]:
		if FileAccess.file_exists(TEST_SAVE + suffix):
			DirAccess.remove_absolute(TEST_SAVE + suffix)


## A panel at the size it is used at. `how` is "given" (the test's save
## service is handed in), "auto" (it finds the autoload itself) or "none"
## (there is no save service in the tree at all).
func _panel(how := "given") -> Node:
	var panel := SettingsPanel.new()
	panel.size = Vector2(1.1, 1.21)
	panel.pixels_per_meter = 1000.0
	if how == "given":
		panel.saves = saves
	if how == "none":
		root.remove_child(saves)
	root.add_child(panel)
	made.append(panel)
	if how == "none":
		root.add_child(saves)
	return panel


## Opens a panel and waits for its layout.
func _opened(how := "given") -> Node:
	var panel := _panel(how)
	panel.open()
	await process_frame
	await process_frame
	return panel


func _picked(button: Button) -> bool:
	return button.get_meta("picked", false)


func _test_starts_hidden() -> void:
	var panel := _panel()
	check("the panel starts hidden", not panel.visible)
	check("it finds the SaveService autoload by itself", _panel("auto").saves == saves)
	check("it has a row of buttons for every setting", panel.buttons.keys() == KEYS, panel.buttons.keys())
	check("each row has a button per option", panel.buttons.comfort.size() == 2 and panel.buttons.volume.size() == 3)
	panel.open()
	check("open() shows it", panel.visible)
	panel.close()
	check("close() hides it", not panel.visible)


func _test_open_shows_defaults() -> void:
	var panel: Node = await _opened()
	check("a fresh save plays standing", panel.value_of("comfort") == "standing", panel.value_of("comfort"))
	check("a fresh save points with the right hand", panel.value_of("pointer_hand") == "right")
	check("snap turn is on by default", panel.value_of("snap_turn") == true)
	check("sound is full by default", panel.value_of("volume") == 1.0)
	check("the default buttons show picked", _picked(panel.buttons.comfort[0]) and not _picked(panel.buttons.comfort[1])
		and _picked(panel.buttons.volume[2]) and not _picked(panel.buttons.volume[0]))
	check("an unknown key has no value", panel.value_of("colour") == null)


func _test_open_shows_saved() -> void:
	var panel := _panel()
	saves.set_setting("comfort", "seated")
	saves.set_setting("volume", 0.5)
	saves.set_setting("snap_turn", false)
	panel.open()
	check("open() reads the saved values", panel.value_of("comfort") == "seated" and panel.value_of("volume") == 0.5
		and panel.value_of("snap_turn") == false, [panel.value_of("comfort"), panel.value_of("volume")])
	check("and marks them", _picked(panel.buttons.comfort[1]) and _picked(panel.buttons.volume[1]) and _picked(panel.buttons.snap_turn[1]))
	saves.set_setting("volume", 7)
	panel.open()
	check("a saved value that isn't an option shows the default", panel.value_of("volume") == 1.0, panel.value_of("volume"))
	saves.set_setting("volume", 0)
	panel.open()
	check("a whole number matches its option", panel.value_of("volume") == 0.0 and _picked(panel.buttons.volume[0]))


func _test_press_saves() -> void:
	var panel: Node = await _opened()
	var heard := []
	panel.setting_changed.connect(func(key: String, value) -> void: heard.append([key, value]))
	panel.click(panel.buttons.comfort[1])
	check("pressing Seated saves it", saves.setting("comfort") == "seated", saves.setting("comfort"))
	check("and marks it picked", _picked(panel.buttons.comfort[1]) and not _picked(panel.buttons.comfort[0]))
	check("and says so", heard == [["comfort", "seated"]], heard)
	panel.click(panel.buttons.volume[1])
	check("pressing Quiet saves half volume", saves.setting("volume") == 0.5 and panel.value_of("volume") == 0.5)
	panel.click(panel.buttons.snap_turn[1])
	check("pressing Off turns snap turn off", saves.setting("snap_turn") == false)
	check("each press is heard once", heard.size() == 3, heard)


func _test_second_panel_sees_it() -> void:
	var panel: Node = await _opened()
	panel.choose("pointer_hand", "left")
	panel.choose("volume", 0.0)
	saves.use_backend(LocalSaveBackend.new(TEST_SAVE))
	check("the choices are in the save file", saves.setting("pointer_hand") == "left" and saves.setting("volume") == 0.0)
	var second: Node = await _opened()
	check("a second panel shows them", second.value_of("pointer_hand") == "left" and second.value_of("volume") == 0.0)
	check("picked on the second panel too", _picked(second.buttons.pointer_hand[0]) and _picked(second.buttons.volume[0]))


func _test_choose_rejects() -> void:
	var panel: Node = await _opened()
	var heard := []
	panel.setting_changed.connect(func(key: String, value) -> void: heard.append(key))
	check("choose() takes a real value", panel.choose("comfort", "seated"))
	check("choose() turns down an unknown key", not panel.choose("colour", "red"))
	check("choose() turns down an unknown value", not panel.choose("comfort", "lying"))
	check("a word is not a number", not panel.choose("volume", "1.0"))
	check("a number is not true or false", not panel.choose("snap_turn", 1))
	check("a turned down value changes nothing", panel.value_of("comfort") == "seated" and saves.setting("comfort") == "seated")
	check("only the real choice was heard", heard == ["comfort"], heard)


func _test_done_closes() -> void:
	var panel: Node = await _opened()
	var closed := [0]
	panel.closed.connect(func() -> void: closed[0] += 1)
	check("Done is a button", panel.done_button is Button and panel.done_button.text == "Done")
	panel.click(panel.done_button)
	check("Done says closed", closed[0] == 1, closed[0])
	check("Done hides the panel", not panel.visible)


func _test_everything_fits() -> void:
	var panel: Node = await _opened()
	var area := Rect2(Vector2.ZERO, Vector2(panel.viewport.size))
	check("the panel is 1100 by 1210 pixels", panel.viewport.size == Vector2i(1100, 1210), panel.viewport.size)
	var all: Array = [panel.done_button]
	for key in panel.buttons:
		all.append_array(panel.buttons[key])
	var outside := []
	var small := []
	for button: Button in all:
		var rect := button.get_global_rect()
		if not area.encloses(rect):
			outside.append("%s %s" % [button.text, rect])
		if rect.size.y < 60 or rect.size.x < 120:
			small.append("%s %s" % [button.text, rect.size])
	check("every button is on the panel", outside.is_empty(), outside)
	check("every button is big enough to hit", small.is_empty(), small)
	var wide := []
	for button: Button in all:
		if button.get_minimum_size().x > button.size.x + 0.5:
			wide.append(button.text)
	check("every button's words fit inside it", wide.is_empty(), wide)


func _test_text() -> void:
	var panel: Node = await _opened()
	var lines: PackedStringArray = panel.text().split("\n")
	check("text() starts with the heading", lines[0] == "Settings", lines)
	check("text() shows the picked choice in brackets", lines[1] == "Play: [Standing] Seated", lines[1])
	check("text() has every row", lines[2] == "Room: [Real room] Black room" and lines[3] == "Lesson height: Lower [Usual] Higher"
		and lines[4] == "Lesson size: Smaller [Full size]" and lines[5] == "Pointer hand: Left [Right]"
		and lines[6] == "Snap from afar: [On] Off"
		and lines[7] == "Turning: [Snap turn] Off" and lines[8] == "Motion: [Full] Gentle"
		and lines[9] == "Sound: Off Quiet [Full]", lines)
	check("text() ends with Done", lines[-1] == "Done" and lines.size() == 11, lines)
	panel.choose("volume", 0.5)
	check("text() follows a change", panel.text().contains("Sound: Off [Quiet] Full"))


func _test_without_saves() -> void:
	saves.set_setting("comfort", "seated")
	var panel: Node = await _opened("none")
	check("with no save service it shows the defaults", panel.saves == null and panel.value_of("comfort") == "standing")
	var heard := []
	panel.setting_changed.connect(func(key: String, value) -> void: heard.append(value))
	panel.click(panel.buttons.pointer_hand[0])
	check("a press still works", panel.value_of("pointer_hand") == "left" and heard == ["left"], heard)
	check("and the save service is left alone", saves.setting("pointer_hand") == "right")
	panel.close()
	panel.open()
	check("it keeps the value in memory", panel.value_of("pointer_hand") == "left" and _picked(panel.buttons.pointer_hand[0]))


func _test_new_settings_have_defaults() -> void:
	check("a new learner has snap turning on and full sound", saves.setting("snap_turn") == true and saves.setting("volume") == 1.0, [saves.setting("snap_turn"), saves.setting("volume")])
	saves.set_setting("volume", 0.5)
	saves.set_learner("ana", "Ana")
	check("each learner has their own settings", saves.setting("volume") == 1.0, saves.setting("volume"))


func _test_room_follows_snap_turn() -> void:
	var room: Node3D = load("res://scenes/room.tscn").instantiate()
	root.add_child(room)
	made.append(room)
	check("the room starts with snap turning on", room.snap_turn)
	saves.set_setting("snap_turn", false)
	check("turning it off in the settings reaches the room at once", not room.snap_turn)
	var before: Transform3D = room.xr_origin.global_transform
	room._turn_ready = true
	room._read_snap_turn()
	check("with it off, the room never turns the player", room.xr_origin.global_transform == before)
	saves.set_setting("comfort", "seated")
	check("seated still lowers the view", room.xr_origin.position.y != 0.0, room.xr_origin.position.y)
	saves.set_setting("snap_turn", true)
	check("and it can be turned back on", room.snap_turn)


func _test_sounds_follow_volume() -> void:
	saves.set_setting("volume", 0.5)
	var sounds: Node3D = load("res://scripts/core/sounds.gd").new()
	root.add_child(sounds)
	made.append(sounds)
	check("sounds start at the saved volume", is_equal_approx(sounds.volume, 0.5), sounds.volume)
	saves.set_setting("volume", 0.0)
	check("turning the sound off silences them at once", sounds.volume == 0.0 and not sounds.play("right"))
	saves.set_setting("volume", 1.0)
	check("and back on", sounds.volume == 1.0 and sounds.play("right"))


func _test_menu_opens_settings() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	made.append(main)
	await process_frame
	await process_frame
	var menu: Node3D = main.get_node("LessonMenu")
	var panel: Node3D = main.get_node_or_null("SettingsPanel")
	check("the first scene has a settings panel, hidden", panel != null and not panel.visible and menu.visible)
	if panel == null:
		return
	var button: Button = menu.settings_button
	var rect := button.get_global_rect()
	check("the menu has a Settings button that fits beside Start", button.text == "Settings" and Rect2(Vector2.ZERO, Vector2(menu.viewport.size)).encloses(rect)
		and not rect.intersects(menu.start_button.get_global_rect()), rect)
	menu.click(button)
	await process_frame
	check("pressing it swaps the menu for the settings", panel.visible and not menu.visible)
	check("they are in the same place, so the player doesn't have to look for it", panel.global_position.distance_to(menu.global_position) < 0.05)
	await process_frame
	panel.click(panel.buttons["volume"][1])
	check("a press there is saved", is_equal_approx(float(saves.setting("volume")), 0.5), saves.setting("volume"))
	panel.click(panel.done_button)
	await process_frame
	check("Done brings the menu back", menu.visible and not panel.visible)


func _room() -> Node3D:
	var room: Node3D = load("res://scenes/room.tscn").instantiate()
	root.add_child(room)
	made.append(room)
	return room


## Where a point of the lesson is for the player: in their own real meters,
## from the spot on the floor they stand on. (The headset's tracked places
## are multiplied by the origin's world_scale, so the way back divides.)
func _seen_from(room: Node3D, point: Vector3) -> Vector3:
	return (room.xr_origin.global_transform.affine_inverse() * point) / room.xr_origin.world_scale


func _test_lesson_height() -> void:
	var room := _room()
	var top := Vector3(0, 1.8, -1.0)
	var usual := _seen_from(room, top)
	check("as built, a point 1.8 m up is 1.8 m up", is_equal_approx(usual.y, 1.8), usual)
	saves.set_setting("height", "low")
	check("Lower brings the lesson down 20 cm at once", is_equal_approx(_seen_from(room, top).y, 1.6), _seen_from(room, top))
	check("...without moving it sideways or nearer", is_equal_approx(_seen_from(room, top).x, usual.x) and is_equal_approx(_seen_from(room, top).z, usual.z))
	saves.set_setting("height", "high")
	check("Higher lifts it 15 cm", is_equal_approx(_seen_from(room, top).y, 1.95), _seen_from(room, top))
	saves.set_setting("height", "low")
	saves.set_setting("comfort", "seated")
	check("seated and Lower add up", is_equal_approx(_seen_from(room, top).y, 1.8 - 0.35 - 0.2), _seen_from(room, top))
	saves.set_setting("height", "sideways")
	check("a height that isn't a choice is the usual one", is_equal_approx(_seen_from(room, top).y, 1.8 - 0.35), _seen_from(room, top))


func _test_lesson_size() -> void:
	var room := _room()
	var far := Vector3(0.6, 1.8, -1.0)
	saves.set_setting("reach", "small")
	var seen := _seen_from(room, far)
	check("Smaller makes the lesson four fifths the size", is_equal_approx(room.lesson_look, 0.8) and seen.is_equal_approx(far * 0.8), seen)
	check("so its top is lower and its far side nearer", seen.y < 1.5 and absf(seen.z) < 0.85)
	saves.set_setting("height", "low")
	check("Lower still means 20 cm for the player when it is smaller", is_equal_approx(_seen_from(room, far).y, 1.8 * 0.8 - 0.2), _seen_from(room, far))
	saves.set_setting("reach", "full")
	saves.set_setting("height", "usual")
	check("back to full size and the usual height, it is exactly as built", _seen_from(room, far).is_equal_approx(far) and room.xr_origin.world_scale == 1.0)
	room.place_lesson(0.0, 0.01)
	check("the size never goes silly", room.lesson_look == 0.5, room.lesson_look)


func _test_height_and_size_reach_the_heart() -> void:
	var scene: Node3D = load("res://lessons/biology/heart/heart.tscn").instantiate()
	scene.menu_scene = ""
	root.add_child(scene)
	made.append(scene)
	var room: Node3D = scene.get_node("Room")
	var highest := -INF
	var top: Node3D = null
	for zone in scene.zones.values():
		if zone.global_position.y > highest:
			highest = zone.global_position.y
			top = zone
	check("as built, the heart's highest place is above 1.7 m: a stretch for a short learner", highest > 1.7, highest)
	saves.set_setting("height", "low")
	saves.set_setting("reach", "small")
	var seen := _seen_from(room, top.global_position)
	check("lower and smaller, it is within reach of a 1.3 m learner", seen.y < 1.3, seen)
	check("the lesson itself hasn't moved, so its zones and labels still line up", is_equal_approx(top.global_position.y, highest))
	var problems: PackedStringArray = scene.problems
	check("and the heart scene is still sound", problems.is_empty(), problems)


func _background(room: Node3D) -> Color:
	var environment: Environment = room.get_node("WorldEnvironment").environment
	return environment.background_color if environment.background_mode == Environment.BG_COLOR else Color(-1, -1, -1, -1)


func _test_black_room() -> void:
	var room := _room()
	check("a new learner gets the real room", saves.setting("room") == "real")
	check("on a laptop that is the built room: a floor and a sky", room.room_mode == "built" and room.get_node("Floor").visible
		and room.get_node("WorldEnvironment").environment.background_mode == Environment.BG_SKY, room.room_mode)
	saves.set_setting("room", "black")
	check("Black room takes the floor and the stage away at once", room.room_mode == "black" and not room.get_node("Floor").visible and not room.get_node("Stage").visible)
	check("and makes everything behind the lesson solid black", _background(room) == Color(0, 0, 0, 1) and not room.get_viewport().transparent_bg, _background(room))
	check("the lesson is still lit", room.get_node("KeyLight").visible and room.get_node("WorldEnvironment").environment.ambient_light_energy > 0.0
		and room.get_node("WorldEnvironment").environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR)
	check("it is not the real room", not room.seeing_real_room)
	saves.set_setting("room", "real")
	check("Real room brings the built room back on a laptop", room.room_mode == "built" and room.get_node("Floor").visible and room.get_node("Stage").visible
		and room.get_node("WorldEnvironment").environment.background_mode == Environment.BG_SKY)
	saves.set_setting("room", "purple")
	check("a room that isn't a choice is the real one", room.room_mode == "built")
	saves.set_setting("room", "black")
	var other: Node3D = _room()
	check("the next scene opens in the black room too", other.room_mode == "black" and _background(other) == Color(0, 0, 0, 1))


## What the headset does can't run here, so this walks the same code with a
## stand-in for the headset: the real room is see-through, the black room is
## not, and the headset is told which.
func _test_black_room_in_the_headset() -> void:
	var room := _room()
	var headset := FakeHeadset.new()
	room._xr = headset
	room.show_room("real")
	check("in the headset the real room is see-through, with no floor", room.room_mode == "real" and room.seeing_real_room
		and _background(room).a == 0.0 and room.get_viewport().transparent_bg and not room.get_node("Floor").visible, room.room_mode)
	check("and the headset is asked to blend the real room in", headset.environment_blend_mode == XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND)
	saves.set_setting("room", "black")
	check("Black room shuts the real room out", room.room_mode == "black" and not room.seeing_real_room
		and _background(room) == Color(0, 0, 0, 1) and not room.get_viewport().transparent_bg)
	check("and tells the headset to stop showing it", headset.environment_blend_mode == XRInterface.XR_ENV_BLEND_MODE_OPAQUE)
	saves.set_setting("room", "real")
	check("Real room brings the real room back", room.room_mode == "real" and room.seeing_real_room and room.get_viewport().transparent_bg
		and headset.environment_blend_mode == XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND)
	headset.can_blend = false
	room.show_built_room()
	room.show_room("real")
	check("a headset that can't show the real room keeps the built one", room.room_mode == "built" and room.get_node("Floor").visible)
	room.get_viewport().transparent_bg = false
	room._xr = null


func _test_black_room_from_the_panel() -> void:
	var room := _room()
	var panel: Node = await _opened()
	var row: Array = panel.buttons["room"]
	check("the settings have a Room row: Real room or Black room", row.size() == 2 and row[0].text == "Real room" and row[1].text == "Black room")
	panel.click(row[1])
	check("pressing Black room saves it and the room goes black at once", saves.setting("room") == "black" and room.room_mode == "black")
	panel.click(row[0])
	check("pressing Real room brings the room back", saves.setting("room") == "real" and room.room_mode == "built")


func _test_grab_from_afar() -> void:
	var room := _room()
	var panel: Node = await _opened()
	var row: Array = panel.buttons["far_grab"]
	check("the settings have a Snap from afar row: On or Off", row.size() == 2 and row[0].text == "On" and row[1].text == "Off"
		and panel.text().contains("Snap from afar: [On] Off"), panel.text())
	check("grabbing from afar is on for a new learner", saves.setting("far_grab") == true and room.far_grab
		and room.vr_grabber.far_grab and room.mouse_grabber.click_to_place and room.pointer.snap_to_buttons)
	check("the controller grabber points with the aim poses", room.vr_grabber.left_aim == room.get_node("XROrigin3D/LeftAim")
		and room.vr_grabber.right_aim == room.get_node("XROrigin3D/RightAim"))
	panel.click(row[1])
	check("pressing Off saves it and turns it off at once, for the controllers and the mouse", saves.setting("far_grab") == false
		and not room.far_grab and not room.vr_grabber.far_grab and not room.mouse_grabber.click_to_place and not room.pointer.snap_to_buttons)
	panel.click(row[0])
	check("pressing On brings it back", saves.setting("far_grab") == true and room.vr_grabber.far_grab and room.mouse_grabber.click_to_place and room.pointer.snap_to_buttons)
	var cube := RigidBody3D.new()
	cube.set_script(load("res://scripts/core/grabbable_object.gd"))
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	cube.add_child(shape)
	cube.position = Vector3(0, 1.3, -1.2)
	room.add_child(cube)
	for i in 3:
		await physics_frame
	var at: Vector2 = room.camera.unproject_position(cube.global_position)
	room.mouse_grabber.press_at(at)
	room.mouse_grabber.let_go_at(at)
	check("a click picks the object up", room.mouse_grabber.picked and cube.is_held)
	saves.set_setting("far_grab", false)
	check("turning it off while something is picked up sends that home", room.mouse_grabber.held == null and not cube.is_held
		and cube.global_position.is_equal_approx(Vector3(0, 1.3, -1.2)))


## Stands in for the OpenXR interface in the headset test: the two things
## the room uses, the blend modes it can do and the one it is in.
class FakeHeadset extends RefCounted:
	var can_blend := true
	var environment_blend_mode := XRInterface.XR_ENV_BLEND_MODE_OPAQUE

	func get_supported_environment_blend_modes() -> Array:
		return [XRInterface.XR_ENV_BLEND_MODE_OPAQUE, XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND] if can_blend else [XRInterface.XR_ENV_BLEND_MODE_OPAQUE]


## The Motion setting reaches everything that moves a lot: a cycle (and what
## follows it) and an exploded view.
func _test_gentle_motion() -> void:
	var room := _room()
	var cycle: Node = load("res://scripts/core/cycle.gd").new()
	room.add_child(cycle)
	var view: Node3D = load("res://scripts/core/exploded_view.gd").new()
	room.add_child(view)
	var panel: Node = await _opened()
	var row: Array = panel.buttons["motion"]
	check("the settings have a Motion row: Full or Gentle", row.size() == 2 and row[0].text == "Full" and row[1].text == "Gentle"
		and panel.text().contains("Motion: [Full] Gentle"), panel.text())
	check("motion is full for a new learner", saves.setting("motion") == "full" and not cycle.gentle and not view.gentle)
	panel.click(row[1])
	check("pressing Gentle saves it and calms what moves at once", saves.setting("motion") == "gentle" and cycle.gentle and view.gentle)
	var late: Node = load("res://scripts/core/cycle.gd").new()
	room.add_child(late)
	check("something that joins later starts gentle too", late.gentle)
	panel.click(row[0])
	check("pressing Full brings the full show back", saves.setting("motion") == "full" and not cycle.gentle and not view.gentle)
