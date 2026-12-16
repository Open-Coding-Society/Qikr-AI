extends "res://tests/suite.gd"
## Grabbing, snapping, the pointer, the panels and the lesson scene script,
## on made-up lessons built in code (tests/fixtures/lessons.json).
##
##   godot --headless --script res://tests/run_interaction_tests.gd

const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")
const LessonRunner := preload("res://scripts/core/lesson_runner.gd")
const LessonScene := preload("res://scripts/core/lesson_scene.gd")
const SnapZone := preload("res://scripts/core/snap_zone.gd")
const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")
const MouseGrabber := preload("res://scripts/input/mouse_grabber.gd")
const VRGrabber := preload("res://scripts/input/vr_grabber.gd")
const Pointer := preload("res://scripts/input/pointer.gd")
const Aim := preload("res://scripts/input/aim.gd")
const Screen3D := preload("res://scripts/ui/screen_3d.gd")
const LessonMenu := preload("res://scripts/ui/lesson_menu.gd")
const TutorPanel := preload("res://scripts/ui/tutor_panel.gd")
const SuccessScreen := preload("res://scripts/ui/success_screen.gd")
const UITheme := preload("res://scripts/ui/ui_theme.gd")
const SaveServiceScript := preload("res://scripts/save/save_service.gd")
const TutorServiceScript := preload("res://scripts/tutor/tutor_service.gd")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")

const FIXTURE := "res://tests/fixtures/lessons.json"
const TEST_SAVE := "user://test_interaction_save.json"
const SORTING := "shapes.sorting"
const PATH := "shapes.path"

var catalog
var saves: Node
var tutor: Node
var stage: Node3D


func tests() -> Array:
	return [_test_snap_and_reject, _test_zone_choice, _test_pass_through, _test_removable, _test_install_keeps_size, _test_highlight,
		_test_overlap_drop, _test_mouse_grabber, _test_mouse_click_to_place, _test_vr_grabber, _test_vr_grab_from_afar, _test_vr_click_to_place, _test_aim_picks_the_place_pointed_at,
		_test_screen_maths, _test_screen_redraw, _test_pointer_clicks, _test_pointer_snaps_to_buttons, _test_pointer_leaves_grabs_alone,
		_test_menu_from_data, _test_menu_progress, _test_tutor_panel, _test_success_screen,
		_test_room, _test_main_scene,
		_test_lesson_wires_data, _test_lesson_mistakes, _test_lesson_to_the_end, _test_lesson_hint_and_leave,
		_test_caption_and_markers, _test_lesson_path_effects_and_decoys, _test_lesson_reports_scene_problems,
		_test_no_screen_ui, _test_theme_owns_the_colors]


func before_each() -> void:
	if catalog == null:
		catalog = LessonCatalog.load_from(FIXTURE)
		saves = service("SaveService", SaveServiceScript)
		tutor = service("TutorService", TutorServiceScript)
	_clear_save()
	saves.use_sync(null)
	saves.use_backend(LocalSaveBackend.new(TEST_SAVE))
	tutor.use_catalog(catalog)
	tutor.use_provider("local")
	if stage:
		stage.free()
	stage = Node3D.new()
	stage.name = "Stage"
	root.add_child(stage)


func after_all() -> void:
	if stage:
		stage.free()
	_clear_save()


func _clear_save() -> void:
	for suffix in ["", ".tmp", ".bak", ".bad"]:
		if FileAccess.file_exists(TEST_SAVE + suffix):
			DirAccess.remove_absolute(TEST_SAVE + suffix)


# ---------------------------------------------------------------- builders

func _box(size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	return shape


func _object(parent: Node, node_name: String, at: Vector3, type := "") -> GrabbableObject:
	var object := GrabbableObject.new()
	object.name = node_name
	object.position = at
	object.object_type = StringName(type)
	object.display_name = node_name.to_lower()
	object.add_child(_box(Vector3(0.05, 0.05, 0.05)))
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = BoxMesh.new()
	object.add_child(mesh)
	var tag := Label3D.new()
	tag.name = "Name"
	object.add_child(tag)
	parent.add_child(object)
	return object


func _zone(parent: Node, node_name: String, at: Vector3, accepts := "") -> SnapZone:
	var zone := SnapZone.new()
	zone.name = node_name
	zone.position = at
	zone.accepts = StringName(accepts)
	zone.display_name = node_name.to_lower()
	zone.add_child(_box(Vector3(0.1, 0.1, 0.1)))
	parent.add_child(zone)
	return zone


func _group(parent: Node, node_name: String) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	parent.add_child(node)
	return node


## Picks an object up and lets it go on a zone, as a grabber would.
func _put(object: GrabbableObject, zone: SnapZone) -> void:
	object.grab()
	object.global_position = zone.snap_transform().origin
	object.drop(zone)


func _panel(script: Script, node_name: String, parent: Node) -> Node3D:
	var panel: Node3D = script.new()
	panel.name = node_name
	parent.add_child(panel)
	return panel


## The sorting lesson's scene, as a lesson scene would be laid out.
func _sorting_scene(with_panels := true) -> Node3D:
	var scene: Node3D = LessonScene.new()
	scene.name = "Sorting"
	scene.lesson_id = SORTING
	scene.catalog = catalog
	scene.menu_scene = ""
	scene.finish_delay = 0.0
	var table := _group(scene, "Table")
	_zone(table, "TraySpot", Vector3(0, 1, 0))
	_zone(table, "Spare", Vector3(0.6, 1, 0))
	var tray := _object(scene, "Tray", Vector3(-1, 1, 0))
	_zone(tray, "CubeHole", Vector3(-0.2, 0.1, 0))
	_zone(tray, "BallHole", Vector3(0.2, 0.1, 0))
	_object(scene, "Cube", Vector3(-1, 1, 0.5))
	_object(scene, "BigCube", Vector3(-1, 1, 0.8))
	_object(scene, "Ball", Vector3(-1, 1, 1.1))
	if with_panels:
		_panel(TutorPanel, "TutorPanel", scene).position = Vector3(0, 2, -1)
		_panel(SuccessScreen, "SuccessScreen", scene).position = Vector3(0, 2, -2)
	stage.add_child(scene)
	return scene


func _path_scene() -> Node3D:
	var scene: Node3D = LessonScene.new()
	scene.name = "Path"
	scene.lesson_id = PATH
	scene.catalog = catalog
	scene.menu_scene = ""
	scene.finish_delay = 0.0
	var track := _group(scene, "Track")
	_zone(track, "A", Vector3(0, 1, 0))
	_zone(track, "B", Vector3(0.5, 1, 0))
	var dock := _group(scene, "Dock")
	_zone(dock, "Right", Vector3(1, 1, 0))
	_zone(dock, "Left", Vector3(1, 1, 0.5))
	_object(scene, "Marble", Vector3(-1, 1, 0))
	var flag := MeshInstance3D.new()
	flag.name = "Flag"
	flag.visible = false
	scene.add_child(flag)
	_panel(TutorPanel, "TutorPanel", scene)
	_panel(SuccessScreen, "SuccessScreen", scene)
	stage.add_child(scene)
	return scene


func _settle() -> void:
	for i in 3:
		await physics_frame
	await process_frame


# ------------------------------------------------------- objects and zones

func _test_snap_and_reject() -> void:
	var zone := _zone(stage, "Slot", Vector3(0, 1, 0), "cube")
	var marker := Marker3D.new()
	marker.name = "SnapPoint"
	marker.position = Vector3(0, 0.02, 0)
	zone.add_child(marker)
	var cube := _object(stage, "Cube", Vector3(1, 1, 0), "cube")
	var ball := _object(stage, "Ball", Vector3(2, 1, 0), "ball")
	var events := []
	zone.snapped.connect(func(_z, object) -> void: events.append("snapped " + object.name))
	zone.rejected.connect(func(_z, object, verdict) -> void: events.append("rejected %s %s" % [object.name, verdict.outcome]))
	check("a free object can be grabbed", cube.can_grab() and cube.grab() and cube.is_held)
	check("a held object can't be grabbed again", not cube.grab())
	cube.drop()
	check("dropped over nothing, it goes home", cube.global_position.is_equal_approx(Vector3(1, 1, 0)) and not cube.is_installed)
	_put(ball, zone)
	check("the wrong kind of object is turned away and goes home",
		events == ["rejected Ball wrong_object"] and ball.global_position.is_equal_approx(Vector3(2, 1, 0)), events)
	_put(cube, zone)
	check("the right kind is installed at the zone's SnapPoint",
		cube.is_installed and cube.installed_zone == zone and cube.global_position.is_equal_approx(Vector3(0, 1.02, 0)), cube.global_position)
	check("the zone says so and is full", events.back() == "snapped Cube" and zone.is_filled())
	check("an installed object stays put", not cube.can_grab())
	var second := _object(stage, "Cube2", Vector3(3, 1, 0), "cube")
	_put(second, zone)
	check("a full zone takes nothing more, and that is not a mistake", not second.is_installed and events.size() == 2, events)
	zone.judge_with = func(_z, _o) -> Dictionary: return {"outcome": "wrong_fit", "problem": "too big"}
	var third_zone := _zone(stage, "Slot2", Vector3(0, 2, 0), "cube")
	third_zone.judge_with = zone.judge_with
	var seen := []
	third_zone.rejected.connect(func(_z, _o, verdict) -> void: seen.append(verdict))
	_put(second, third_zone)
	check("the lesson's verdict decides, and is passed on", seen == [{"outcome": "wrong_fit", "problem": "too big"}] and not second.is_installed, seen)
	third_zone.locked = true
	third_zone.judge_with = Callable()
	_put(second, third_zone)
	check("a locked zone takes nothing", not second.is_installed)


func _test_zone_choice() -> void:
	var near_wrong := _zone(stage, "NearWrong", Vector3(0, 1, 0), "ball")
	var far_right := _zone(stage, "FarRight", Vector3(0.3, 1, 0), "cube")
	var cube := _object(stage, "Cube", Vector3(1, 1, 0), "cube")
	cube.zones_under = [near_wrong, far_right]
	cube.global_position = Vector3(0.05, 1, 0)
	check("over two zones, the one for this kind of object answers", cube.zone_for_drop() == far_right)
	cube.zones_under = [near_wrong]
	check("over only a wrong zone, that one answers", cube.zone_for_drop() == near_wrong)
	cube.zones_under = []
	check("over nothing, no zone answers", cube.zone_for_drop() == null)


func _test_pass_through() -> void:
	var zone := _zone(stage, "Gate", Vector3(0, 1, 0), "marble")
	zone.pass_through = true
	var marble := _object(stage, "Marble", Vector3(1, 1, 0), "marble")
	var snaps := [0]
	zone.snapped.connect(func(_z, _o) -> void: snaps[0] += 1)
	_put(marble, zone)
	check("a pass-through zone counts as done", zone.is_filled() and zone.visited and snaps[0] == 1)
	check("...but the object stays free, at its new home", not marble.is_installed and marble.can_grab()
		and marble.home_transform.origin.is_equal_approx(Vector3(0, 1, 0)))
	marble.grab()
	marble.global_position = Vector3(5, 5, 5)
	marble.drop()
	check("dropped elsewhere it goes back to the last zone it passed", marble.global_position.is_equal_approx(Vector3(0, 1, 0)))
	_put(marble, zone)
	check("passing through again is not counted twice", snaps[0] == 1)


func _test_removable() -> void:
	var zone := _zone(stage, "Port", Vector3(0, 1, 0), "plug")
	zone.removable = true
	var plug := _object(stage, "Plug", Vector3(1, 1, 0), "plug")
	var removed := []
	zone.removed.connect(func(_z, object) -> void: removed.append(String(object.name)))
	_put(plug, zone)
	check("an object in a removable zone can be grabbed", plug.is_installed and plug.can_grab())
	plug.grab()
	check("pulling it out empties the zone", not zone.is_filled() and not plug.is_installed and plug.is_held and removed == ["Plug"],
		[zone.is_filled(), plug.is_installed, plug.is_held, removed])
	plug.drop()
	check("let go, it goes home", plug.global_position.is_equal_approx(Vector3(1, 1, 0)))


## Zones under something scaled or turned still place objects at their own size.
func _test_install_keeps_size() -> void:
	var big := _group(stage, "Big")
	big.scale = Vector3.ONE * 4.0
	big.rotation.y = 0.5
	var zone := _zone(big, "Slot", Vector3(0.1, 0, 0), "cube")
	var cube := _object(stage, "Cube", Vector3(2, 1, 0), "cube")
	_put(cube, zone)
	check("an object placed in a zone under a scaled parent keeps its own size", cube.is_installed and cube.global_transform.basis.get_scale().is_equal_approx(Vector3.ONE),
		cube.global_transform.basis.get_scale())
	check("...and takes the zone's place and facing", cube.global_position.is_equal_approx(zone.global_position) and absf(cube.global_rotation.y - 0.5) < 0.01)
	var gate := _zone(big, "Gate", Vector3(0.3, 0, 0), "cube")
	gate.pass_through = true
	var marble := _object(stage, "Marble", Vector3(3, 1, 0), "cube")
	_put(marble, gate)
	check("the same goes for an object passing through", marble.global_transform.basis.get_scale().is_equal_approx(Vector3.ONE))


func _test_highlight() -> void:
	var zone := _zone(stage, "Slot", Vector3(0, 1, 0), "cube")
	check("a zone makes its own highlight, hidden at first", zone.has_node("Highlight") and not zone.is_highlighted())
	zone.set_highlight(true)
	check("the highlight can be shown", zone.is_highlighted())
	zone.set_highlight(false)
	check("...and hidden", not zone.is_highlighted())
	var own := SnapZone.new()
	var custom := MeshInstance3D.new()
	custom.name = "Highlight"
	own.add_child(custom)
	stage.add_child(own)
	check("a scene's own Highlight node is used instead", own.get_node("Highlight") == custom and not custom.visible)


## The headset has no "aimed zone": a drop is judged by what the object overlaps.
func _test_overlap_drop() -> void:
	var zone := _zone(stage, "Slot", Vector3(0, 1, 0), "cube")
	var cube := _object(stage, "Cube", Vector3(2, 1, 0), "cube")
	await _settle()
	check("far from the zone, the object is over nothing", cube.zones_under.is_empty())
	cube.grab()
	cube.global_position = Vector3(0.02, 1, 0)
	await _settle()
	check("moved into the zone, it knows it is over it", cube.zones_under == [zone], cube.zones_under)
	cube.drop()
	check("dropped there, it is installed", cube.is_installed and cube.installed_zone == zone)


func _test_mouse_grabber() -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1, 3)
	stage.add_child(camera)
	camera.make_current()
	var grabber := MouseGrabber.new()
	grabber.camera = camera
	stage.add_child(grabber)
	var cube := _object(stage, "Cube", Vector3(-0.5, 1, 0), "cube")
	var zone := _zone(stage, "Slot", Vector3(0.5, 1.2, -1), "cube")
	var grabbed := []
	grabber.object_grabbed.connect(func(object) -> void: grabbed.append(String(object.name)))
	await _settle()
	check("clicking empty space grabs nothing", grabber.try_grab_at(Vector2(5, 5)) == null and grabber.held == null)
	var picked = grabber.try_grab_at(camera.unproject_position(cube.global_position))
	check("clicking an object picks it up", picked == cube and cube.is_held and grabbed == ["Cube"],
		[picked, camera.unproject_position(cube.global_position), root.size, camera.current])
	grabber.carry_to(camera.unproject_position(Vector3(0, 1.5, 0)))
	check("it follows the mouse at the distance it was picked up", cube.global_position.distance_to(Vector3(0, 1.5, 0)) < 0.02, cube.global_position)
	grabber.carry_to(camera.unproject_position(zone.global_position))
	check("pointing at a zone, at any depth, puts it there", grabber.aimed_zone == zone and cube.global_position.is_equal_approx(zone.global_position))
	grabber.release()
	check("releasing over the zone installs it", cube.is_installed and grabber.held == null and grabber.aimed_zone == null)
	var ball := _object(stage, "Ball", Vector3(-0.5, 0.5, 0), "ball")
	await _settle()
	grabber.try_grab_at(camera.unproject_position(ball.global_position))
	grabber.carry_to(camera.unproject_position(Vector3(0, 0.2, 0)))
	grabber.cancel()
	check("a cancelled grab sends it home", not ball.is_held and ball.global_position.is_equal_approx(Vector3(-0.5, 0.5, 0)))


func _test_vr_grabber() -> void:
	var left := XRController3D.new()
	var right := XRController3D.new()
	left.tracker = &"left_hand"
	right.tracker = &"right_hand"
	stage.add_child(left)
	stage.add_child(right)
	var grabber := VRGrabber.new()
	grabber.left_hand = left
	grabber.right_hand = right
	stage.add_child(grabber)
	var cube := _object(stage, "Cube", Vector3(0, 1, 0), "cube")
	var far := _object(stage, "Far", Vector3(0.1, 1, 0), "cube")
	var zone := _zone(stage, "Slot", Vector3(1, 1, 0), "cube")
	right.global_position = Vector3(0.5, 1, 0)
	check("a hand far from everything grabs nothing", grabber.try_grab_with(right) == null)
	right.global_position = Vector3(0.03, 1, 0)
	check("a hand grabs the nearest object in reach", grabber.try_grab_with(right) == cube and grabber.holding_hand == right)
	right.rotation.y = PI / 2.0
	grabber._process(0.016)
	check("the object comes to the hand and turns with the wrist", absf(cube.global_rotation.y - PI / 2.0) < 0.01
		and cube.global_position.is_equal_approx(right.global_position), cube.global_position)
	right.rotation.y = 0.0
	grabber._process(0.016)
	check("one object at a time", grabber.try_grab_with(left) == null and not far.is_held)
	right.global_position = Vector3(1.0, 1, 0)
	grabber._process(0.016)
	check("the object follows the hand", cube.global_position.is_equal_approx(Vector3(1, 1, 0)), cube.global_position)
	await _settle()
	grabber._on_released("trigger_click", left)
	check("the other hand letting go changes nothing", grabber.held == cube)
	grabber._on_pressed("grip_click", right)
	grabber._on_pressed("trigger_click", right)
	grabber._on_released("trigger_click", right)
	check("squeezing both buttons and relaxing one finger doesn't drop it", grabber.held == cube)
	grabber._on_released("grip_click", right)
	check("letting go of the last button over a zone installs it", cube.is_installed and cube.installed_zone == zone and grabber.held == null)
	left.global_position = far.global_position
	grabber._on_pressed("by_button", left)
	check("a button that isn't a grab button does nothing", grabber.held == null)
	grabber._on_pressed("grip_click", left)
	check("the grip grabs", grabber.held == far)
	grabber.cancel()
	check("cancel sends it home", not far.is_held and far.global_position.is_equal_approx(Vector3(0.1, 1, 0)))


func _test_mouse_click_to_place() -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1, 3)
	stage.add_child(camera)
	camera.make_current()
	var grabber := MouseGrabber.new()
	grabber.camera = camera
	stage.add_child(grabber)
	var cube := _object(stage, "Cube", Vector3(-0.5, 1, 0), "cube")
	var ball := _object(stage, "Ball", Vector3(-0.5, 0.5, 0), "ball")
	var zone := _zone(stage, "Slot", Vector3(0.5, 1.2, -1), "cube")
	var dropped := []
	grabber.object_dropped.connect(func(object) -> void: dropped.append(String(object.name)))
	await _settle()
	var on_cube := camera.unproject_position(cube.global_position)
	var on_zone := camera.unproject_position(zone.global_position)
	var on_nothing := camera.unproject_position(Vector3(0, 1.6, 0))
	grabber.press_at(on_cube)
	grabber.let_go_at(on_cube + Vector2(2, 1))
	check("a click on an object keeps it picked up with no button held", grabber.held == cube and grabber.picked and cube.is_held and dropped.is_empty())
	grabber.carry_to(on_nothing)
	check("it follows the mouse", cube.global_position.distance_to(Vector3(0, 1.6, 0)) < 0.02, cube.global_position)
	grabber.carry_to(on_zone)
	check("over a place it jumps in, to show where it will land", grabber.aimed_zone == zone and cube.global_position.is_equal_approx(zone.global_position))
	grabber.press_at(on_zone)
	check("the next click, on the place, snaps it in", cube.is_installed and cube.installed_zone == zone and grabber.held == null and not grabber.picked, dropped)
	grabber.let_go_at(on_zone)
	check("letting go of that click does nothing more", cube.is_installed and dropped == ["Cube"], dropped)
	var on_ball := camera.unproject_position(ball.global_position)
	grabber.press_at(on_ball)
	grabber.let_go_at(on_ball)
	grabber.press_at(on_nothing)
	check("a second click on empty space sends it home", grabber.held == null and not ball.is_held and ball.global_position.is_equal_approx(Vector3(-0.5, 0.5, 0)), ball.global_position)
	grabber.let_go_at(on_nothing)
	grabber.press_at(on_ball)
	grabber.carry_to(on_nothing)
	grabber.let_go_at(on_nothing)
	check("a press that was dragged is still a drag: letting go drops it", grabber.held == null and not grabber.picked and not ball.is_held)
	grabber.click_time = 0.0
	grabber.press_at(on_ball)
	grabber.let_go_at(on_ball)
	check("a slow press is a hold, not a click", grabber.held == null and not ball.is_held)
	grabber.click_time = 0.3
	grabber.click_to_place = false
	grabber.press_at(on_ball)
	grabber.let_go_at(on_ball)
	check("with click to place off, a click picks nothing up for keeps", grabber.held == null and not grabber.picked and not ball.is_held)
	grabber.click_to_place = true
	grabber.press_at(on_ball)
	grabber.let_go_at(on_ball)
	grabber.cancel()
	check("cancel sends a clicked object home too", grabber.held == null and not grabber.picked and ball.global_position.is_equal_approx(Vector3(-0.5, 0.5, 0)))


## Two controllers and a grabber on the stage: [grabber, left, right].
func _hands() -> Array:
	var left := XRController3D.new()
	var right := XRController3D.new()
	left.tracker = &"left_hand"
	right.tracker = &"right_hand"
	stage.add_child(left)
	stage.add_child(right)
	var grabber := VRGrabber.new()
	grabber.left_hand = left
	grabber.right_hand = right
	stage.add_child(grabber)
	left.global_position = Vector3(-0.3, 1, 2)
	right.global_position = Vector3(0.3, 1, 2)
	return [grabber, left, right]


func _test_vr_grab_from_afar() -> void:
	var made := _hands()
	var grabber: VRGrabber = made[0]
	var left: XRController3D = made[1]
	var right: XRController3D = made[2]
	var cube := _object(stage, "Cube", Vector3(0, 1, 0), "cube")
	var zone := _zone(stage, "Slot", Vector3(1, 1.2, -1), "cube")
	var wrong := _zone(stage, "Other", Vector3(-1, 1.2, -1), "ball")
	var grabbed := []
	var dropped := []
	grabber.object_grabbed.connect(func(object) -> void: grabbed.append(String(object.name)))
	grabber.object_dropped.connect(func(object) -> void: dropped.append(String(object.name)))
	await _settle()
	check("a hand pointing at nothing has no ray", grabber.object_pointed_at(right) == null and not grabber.is_pointing(right))
	right.look_at(cube.global_position)
	check("a hand pointing at an object two meters off finds it", grabber.object_pointed_at(right) == cube and grabber.is_pointing(right))
	grabber.far_grab = false
	grabber._on_pressed("trigger_click", right)
	check("with grab from afar off, pointing grabs nothing", grabber.held == null and not grabber.is_pointing(right))
	grabber._on_released("trigger_click", right)
	grabber.far_grab = true
	grabber._on_pressed("trigger_click", right)
	check("pointing and pressing picks it up from afar", grabber.held == cube and grabber.held_from_afar and cube.is_held
		and grabber.holding_hand == right and grabbed == ["Cube"], grabbed)
	check("only the hand that holds it shows a ray", grabber.is_pointing(right) and not grabber.is_pointing(left))
	left.look_at(cube.global_position)
	grabber._on_pressed("grip_click", left)
	grabber._on_released("grip_click", left)
	check("the other hand can't take it", grabber.held == cube and grabber.holding_hand == right)
	var toward := Vector3(0.6, 1.7, 0)
	right.look_at(toward)
	grabber._process(0.016)
	var along := right.global_position + (toward - right.global_position).normalized() * right.global_position.distance_to(Vector3(0, 1, 0))
	check("it rides along the ray at the distance it was picked up at", cube.global_position.distance_to(along) < 0.01, [cube.global_position, along])
	right.look_at(wrong.global_position)
	grabber._process(0.016)
	check("pointing at a place for something else still shows it there", grabber.aimed_zone == wrong and cube.global_position.is_equal_approx(wrong.global_position))
	right.look_at(zone.global_position)
	grabber._process(0.016)
	check("pointing at its place, at any depth, jumps it in", grabber.aimed_zone == zone and cube.global_position.is_equal_approx(zone.global_position), cube.global_position)
	grabber._on_released("trigger_click", right)
	check("letting go while pointing at the place snaps it in", cube.is_installed and cube.installed_zone == zone and grabber.held == null
		and grabber.aimed_zone == null and dropped == ["Cube"], dropped)
	var ball := _object(stage, "Ball", Vector3(0, 0.6, 0), "ball")
	await _settle()
	right.look_at(ball.global_position)
	grabber._on_pressed("grip_click", right)
	right.look_at(Vector3(0, 2, 0))
	grabber._process(0.016)
	grabber._on_released("grip_click", right)
	check("letting go away from every place sends it home", not ball.is_held and not ball.is_installed and ball.global_position.is_equal_approx(Vector3(0, 0.6, 0)), ball.global_position)
	right.look_at(ball.global_position)
	grabber._on_pressed("grip_click", right)
	right.look_at(zone.global_position)
	grabber._process(0.016)
	check("a full place is passed over", grabber.aimed_zone == null)
	grabber.cancel()
	check("cancel sends it home", grabber.held == null and not grabber.held_from_afar and ball.global_position.is_equal_approx(Vector3(0, 0.6, 0)))
	grabber._on_released("grip_click", right)
	var near := _object(stage, "Near", Vector3(0.3, 1, 1.95), "ball")
	await _settle()
	right.rotation = Vector3.ZERO
	right.look_at(ball.global_position)
	grabber._on_pressed("grip_click", right)
	check("an object in the hand's reach wins over the one it points at", grabber.held == near and not grabber.held_from_afar)
	grabber._on_released("grip_click", right)
	var wall := StaticBody3D.new()
	wall.add_child(_box(Vector3(2, 2, 0.02)))
	wall.position = Vector3(0, 1, 1)
	stage.add_child(wall)
	await _settle()
	left.look_at(ball.global_position)
	check("something solid in the way blocks the ray", grabber.object_pointed_at(left) == null)


func _test_vr_click_to_place() -> void:
	var made := _hands()
	var grabber: VRGrabber = made[0]
	var left: XRController3D = made[1]
	var right: XRController3D = made[2]
	var cube := _object(stage, "Cube", Vector3(0, 1, 0), "cube")
	var ball := _object(stage, "Ball", Vector3(0, 0.6, 0), "ball")
	var zone := _zone(stage, "Slot", Vector3(1, 1.2, -1), "cube")
	var dropped := []
	grabber.object_dropped.connect(func(object) -> void: dropped.append(String(object.name)))
	await _settle()
	right.look_at(cube.global_position)
	grabber._on_pressed("trigger_click", right)
	grabber._on_released("trigger_click", right)
	check("a click on an object from afar keeps it picked up", grabber.held == cube and grabber.picked and cube.is_held and dropped.is_empty())
	right.look_at(Vector3(0.5, 1.5, 0))
	grabber._process(0.016)
	check("it follows the ray with no button held", cube.global_position.distance_to(Vector3(0, 1, 0)) > 0.3 and cube.is_held, cube.global_position)
	right.look_at(zone.global_position)
	grabber._process(0.016)
	check("over its place it jumps in, to show where it will land", grabber.aimed_zone == zone and cube.global_position.is_equal_approx(zone.global_position))
	grabber._on_pressed("trigger_click", right)
	check("the next click snaps it in", cube.is_installed and cube.installed_zone == zone and grabber.held == null and not grabber.picked and dropped == ["Cube"], dropped)
	grabber._on_released("trigger_click", right)
	check("letting go of that click does nothing more", cube.is_installed and grabber.held == null and dropped == ["Cube"])
	right.look_at(ball.global_position)
	grabber._on_pressed("grip_click", right)
	grabber._on_released("grip_click", right)
	left.look_at(Vector3(0, 2.2, 0))
	grabber._on_pressed("trigger_click", left)
	check("the other hand can place it: clicking at nothing sends it home", grabber.held == null and not ball.is_held
		and ball.global_position.is_equal_approx(Vector3(0, 0.6, 0)), ball.global_position)
	grabber._on_released("trigger_click", left)
	right.look_at(ball.global_position)
	grabber._on_pressed("grip_click", right)
	right.look_at(Vector3(0.4, 0.8, 0))
	grabber._on_released("grip_click", right)
	check("a press that swung the ray is a drag: letting go drops it", grabber.held == null and not grabber.picked and not ball.is_held)
	grabber.click_time = 0.0
	right.look_at(ball.global_position)
	grabber._on_pressed("grip_click", right)
	grabber._on_released("grip_click", right)
	check("a slow press is a hold, not a click", grabber.held == null and not ball.is_held)
	grabber.click_time = 0.3
	right.global_position = ball.global_position
	grabber._on_pressed("grip_click", right)
	grabber._on_released("grip_click", right)
	check("a quick squeeze by hand is never a click: it drops", grabber.held == null and not grabber.picked)


func _test_aim_picks_the_place_pointed_at() -> void:
	var front := _zone(stage, "Front", Vector3(0, 1, 0), "cube")
	var back := _zone(stage, "Back", Vector3(0, 1, -0.5), "cube")
	for zone in [front, back]:
		(zone.get_child(0).shape as BoxShape3D).size = Vector3(0.4, 0.4, 0.4)
	var cube := _object(stage, "Cube", Vector3(2, 1, 0), "cube")
	var ball := _object(stage, "Ball", Vector3(2, 0.5, 0), "ball")
	await _settle()
	var space := stage.get_world_3d().direct_space_state
	var from := Vector3(0.5, 1, 1.5)
	check("a ray at nothing points at no place", Aim.zone_on_ray(space, from, Vector3.UP, 6.0, cube) == null)
	check("a ray that clips a nearer place on its way points at the one it is aimed at",
		Aim.zone_on_ray(space, from, back.global_position - from, 6.0, cube) == back)
	check("aimed at the nearer one, it points at that", Aim.zone_on_ray(space, from, front.global_position - from, 6.0, cube) == front)
	check("the same with nothing held", Aim.zone_on_ray(space, from, back.global_position - from, 6.0) == back)
	front.accepts = &"ball"
	check("a place for something else is still pointed at when the right one is far behind",
		Aim.zone_on_ray(space, Vector3(0, 1, 1.5), Vector3.FORWARD, 6.0, cube) == front)
	check("...but the right kind wins where the two share a spot", Aim.zone_on_ray(space, Vector3(0, 1, 1.5), Vector3.FORWARD, 6.0, cube, 0.6) == back)
	_put(ball, front)
	check("a full place is passed over", Aim.zone_on_ray(space, from, front.global_position - from, 6.0, cube) == back)


# ------------------------------------------------------------------ panels

func _test_screen_maths() -> void:
	var screen: Node3D = Screen3D.new()
	screen.size = Vector2(2, 1)
	screen.pixels_per_meter = 100.0
	screen.position = Vector3(0, 1, -2)
	stage.add_child(screen)
	check("the UI texture is the panel's size times its sharpness", screen.viewport.size == Vector2i(200, 100))
	check("the middle of the panel is the middle pixel", screen.world_to_pixel(Vector3(0, 1, -2)).is_equal_approx(Vector2(100, 50)))
	check("the top left corner is pixel 0, 0", screen.world_to_pixel(Vector3(-1, 1.5, -2)).is_equal_approx(Vector2.ZERO))
	check("a point off the panel is no pixel", screen.world_to_pixel(Vector3(3, 1, -2)) == Vector2(-1, -1))
	check("pixel to world undoes world to pixel", screen.pixel_to_world(Vector2(150, 25)).is_equal_approx(Vector3(0.5, 1.25, -2)))
	check("the panel can be pointed at", screen.body.get_meta("screen") == screen)


func _test_screen_redraw() -> void:
	var screen: Node3D = Screen3D.new()
	screen.live_time = 0.05
	stage.add_child(screen)
	check("a new panel draws", screen.is_live())
	await create_timer(0.3).timeout
	check("left alone, it stops redrawing (it costs nothing per frame)", not screen.is_live())
	screen.refresh()
	check("refresh() draws it again", screen.is_live())
	await create_timer(0.3).timeout
	screen.pointer_move(Vector2(10, 10))
	check("pointing at it draws it again, so hovers show", screen.is_live())
	await create_timer(0.3).timeout
	for i in 5:
		screen.pointer_move(Vector2(10.2, 10.1))
	check("a pointer resting on one spot doesn't keep it redrawing", not screen.is_live())
	screen.pointer_move(Vector2(40, 10))
	screen.visible = false
	await _settle()
	check("a hidden panel isn't drawn and can't be pointed at", not screen.is_live() and screen.body.get_child(0).disabled)
	screen.visible = true
	check("shown again, it draws", screen.is_live())
	await _settle()
	check("...and can be pointed at", not screen.body.get_child(0).disabled)


func _test_pointer_clicks() -> void:
	var screen: Node3D = Screen3D.new()
	screen.size = Vector2(1, 1)
	screen.pixels_per_meter = 400.0
	screen.position = Vector3(0, 1, -1)
	stage.add_child(screen)
	var button := Button.new()
	button.position = Vector2(100, 150)
	button.size = Vector2(200, 100)
	screen.ui_root.add_child(button)
	var presses := [0]
	button.pressed.connect(func() -> void: presses[0] += 1)
	var pointer: Node3D = Pointer.new()
	stage.add_child(pointer)
	await _settle()
	var target: Vector3 = screen.control_to_world(button)
	check("a control's place in the room is found", target.is_equal_approx(Vector3(0, 1, -1)), target)
	check("pointing and clicking presses a button on a panel", pointer.click_at(target, Vector3(0.3, 1.2, 1)) and presses[0] == 1, presses)
	check("the pointer knows what it is on", pointer.screen_under() == screen)
	check("clicking beside the button presses nothing", pointer.click_at(screen.pixel_to_world(Vector2(380, 380)), Vector3(0, 1, 1)) and presses[0] == 1)
	check("clicking past the panel hits nothing", not pointer.click_at(Vector3(3, 1, -1), Vector3(3, 1, 1)) and pointer.screen_under() == null)
	check("a panel can't be pressed from behind, where it doesn't show", not pointer.click_at(target, Vector3(0, 1, -3)) and presses[0] == 1, presses)
	screen.click(button)
	check("a panel can click its own control (for tests and demos)", presses[0] == 2)
	check("the ray is stretched from the hand to what it hits",
		Pointer.ray_transform(Vector3.ZERO, Vector3(0, 0, -1), 2.0).origin.is_equal_approx(Vector3(0, 0, -1)))


func _test_pointer_snaps_to_buttons() -> void:
	var screen: Node3D = Screen3D.new()
	screen.size = Vector2(1, 1)
	screen.pixels_per_meter = 400.0
	screen.position = Vector3(0, 1, -1)
	stage.add_child(screen)
	var presses := {"left": 0, "right": 0, "hidden": 0, "off": 0}
	var make := func(key: String, at: Vector2) -> Button:
		var button := Button.new()
		button.position = at
		button.size = Vector2(100, 60)
		button.pressed.connect(func() -> void: presses[key] += 1)
		screen.ui_root.add_child(button)
		return button
	var left: Button = make.call("left", Vector2(50, 100))
	make.call("right", Vector2(170, 100))
	var hidden: Button = make.call("hidden", Vector2(50, 300))
	hidden.visible = false
	var off: Button = make.call("off", Vector2(250, 300))
	off.disabled = true
	var pointer: Node3D = Pointer.new()
	stage.add_child(pointer)
	await _settle()
	var from := Vector3(0.2, 1.3, 2)
	check("a pixel on a button stays where it is", screen.snap_pixel(Vector2(60, 110), 16.0) == Vector2(60, 110))
	check("a pixel just beside a button moves just inside it", screen.snap_pixel(Vector2(40, 130), 16.0) == Vector2(54, 130), screen.snap_pixel(Vector2(40, 130), 16.0))
	check("a pixel far from every button stays where it is", screen.snap_pixel(Vector2(300, 30), 16.0) == Vector2(300, 30))
	check("between two buttons it goes to the nearer one", screen.snap_pixel(Vector2(158, 130), 16.0).x < 150 and screen.snap_pixel(Vector2(163, 130), 16.0).x > 170)
	check("a hidden button and a disabled one pull nothing", screen.snap_pixel(Vector2(45, 320), 16.0) == Vector2(45, 320)
		and screen.snap_pixel(Vector2(245, 320), 16.0) == Vector2(245, 320))
	check("the pointer snaps 4 cm on the panel by default", pointer.snap_to_buttons and is_equal_approx(pointer.snap_distance, 0.04))
	check("clicking just above a button from across the room presses it", pointer.click_at(screen.pixel_to_world(Vector2(100, 90)), from)
		and presses.left == 1 and presses.right == 0, presses)
	check("clicking 5 cm off presses nothing", pointer.click_at(screen.pixel_to_world(Vector2(100, 78)), from) and presses.left == 1, presses)
	pointer.snap_to_buttons = false
	check("with snapping off, a near miss is a miss", pointer.click_at(screen.pixel_to_world(Vector2(100, 90)), from) and presses.left == 1, presses)
	check("...and a hit is still a hit", pointer.click_at(screen.control_to_world(left), from) and presses.left == 2, presses)


func _test_pointer_leaves_grabs_alone() -> void:
	var hand := XRController3D.new()
	hand.tracker = &"right_hand"
	var aim := XRController3D.new()
	aim.tracker = &"right_hand"
	var other := XRController3D.new()
	other.tracker = &"left_hand"
	for node in [hand, aim, other]:
		stage.add_child(node)
	var grabber := VRGrabber.new()
	grabber.right_hand = hand
	grabber.left_hand = other
	stage.add_child(grabber)
	var pointer: Node3D = Pointer.new()
	pointer.hand = aim
	pointer.grabber = grabber
	stage.add_child(pointer)
	check("a free hand may click", not pointer._busy_grabbing())
	var cube := _object(stage, "Cube", Vector3.ZERO, "cube")
	grabber.try_grab_with(hand)
	check("the hand that is carrying something doesn't click", grabber.held == cube and pointer._busy_grabbing())
	grabber.release()
	other.global_position = cube.global_position
	grabber.try_grab_with(other)
	check("the other hand carrying something doesn't stop the pointing hand", grabber.held == cube and not pointer._busy_grabbing())


func _test_menu_from_data() -> void:
	var menu: Node3D = LessonMenu.new()
	menu.catalog = catalog
	stage.add_child(menu)
	check("the menu has a card for every lesson, and for the ones coming soon",
		menu.cards.keys() == [SORTING, PATH, "shapes.towers"], menu.cards.keys())
	check("the first lesson is selected", menu.selected_id == SORTING and menu.start_button.text == "Start lesson" and not menu.start_button.disabled)
	var chosen := []
	menu.lesson_chosen.connect(func(id) -> void: chosen.append(id))
	await _settle()
	menu.click(menu.cards[PATH])
	check("clicking a card selects that lesson", menu.selected_id == PATH)
	check("the hero shows its title, text and facts", menu._hero_title.text == "Roll the marble"
		and menu._hero_text.text == "Roll a marble along a track." and menu._hero_chips.get_child_count() == 3)
	check("a lesson with no picture file still gets one", menu._hero_picture.texture != null)
	menu.click(menu.start_button)
	check("Start opens the selected lesson", chosen == [PATH], chosen)
	menu.click(menu.cards["shapes.towers"])
	check("a lesson that is coming soon can be looked at", menu.selected_id == "shapes.towers" and menu._hero_title.text == "Build a tower")
	check("...but not started", menu.start_button.disabled and menu.start_button.text == "Coming soon")
	menu.click(menu.start_button)
	menu._on_start_pressed()
	check("pressing Start on it opens nothing", chosen == [PATH], chosen)
	menu.select("nope.nope")
	check("selecting an unknown lesson changes nothing", menu.selected_id == "shapes.towers")


func _test_menu_progress() -> void:
	var menu: Node3D = LessonMenu.new()
	menu.catalog = catalog
	stage.add_child(menu)
	check("with nothing played, the summary says so", menu._summary.text == "Guest   ·   0 of 2 done", menu._summary.text)
	saves.record_result(SORTING, [], 85, 75)
	check("a finished lesson shows its best score and time", menu._hero_note.text == "Best score 85   ·   Best time 1:15", menu._hero_note.text)
	check("...and offers to play again", menu.start_button.text == "Play again")
	check("the summary counts it", menu._summary.text == "Guest   ·   1 of 2 done", menu._summary.text)
	saves.set_learner("s1", "Sam")
	check("another learner sees their own progress", menu._summary.text == "Sam   ·   0 of 2 done" and menu.start_button.text == "Start lesson", menu._summary.text)


func _test_tutor_panel() -> void:
	var panel: Node3D = TutorPanel.new()
	stage.add_child(panel)
	panel.set_lesson("Sort the shapes")
	panel.show_message("Put the tray down.", "good")
	panel.set_steps([{"title": "One", "state": "done"}, {"title": "Two", "state": "current"}, {"title": "Three", "state": "locked"}])
	check("the panel shows the lesson, the tutor's words and the steps",
		panel.text() == "Sort the shapes\nPut the tray down.\n1 of 3 done\ndone One\ncurrent Two\nlocked Three", panel.text())
	check("the bar shows how far along the lesson is", absf(panel._bar.value - 1.0 / 3.0) < 0.01, panel._bar.value)
	check("a message's kind is kept", panel.message_kind == "good")
	panel.show_message("Hm.", "sparkly")
	check("an unknown kind is shown plainly", panel.message_kind == "info")
	var pressed := []
	panel.hint_pressed.connect(func() -> void: pressed.append("hint"))
	panel.exit_pressed.connect(func() -> void: pressed.append("exit"))
	await _settle()
	panel.click(panel.hint_button)
	panel.click(panel.exit_button)
	check("its buttons can be pressed with the pointer", pressed == ["hint", "exit"], pressed)
	panel.set_buttons_enabled(false)
	panel.click(panel.hint_button)
	check("with hints off, the hint button does nothing", pressed == ["hint", "exit"] and panel.hint_button.disabled)


func _test_success_screen() -> void:
	var screen: Node3D = SuccessScreen.new()
	stage.add_child(screen)
	check("the success screen starts hidden", not screen.visible)
	var lesson: Dictionary = catalog.lesson(SORTING)
	screen.show_result(lesson, {"score": 75, "duration_s": 95, "mistakes": 1}, {"best_time_s": 80}, "All sorted!")
	check("showing a result shows the screen", screen.visible)
	check("it has the score, time, mistakes, what was learned and the tutor's words",
		screen.text() == "Sort the shapes\nScore: 75 (out of 100)\nTime: 1:35 (best 1:20)\nMistakes: 1 (each one explained)\n- A shape only fits a hole of its size.\nAll sorted!\nSaved to your progress", screen.text())
	screen.show_result(lesson, {"score": 100, "duration_s": 30, "mistakes": 0})
	check("a clean, unsaved run reads right too", screen.text().contains("Mistakes: 0 (a clean run)") and not screen.text().contains("Saved"), screen.text())
	screen.set_tutor_text("Later words.")
	check("the tutor's words can arrive later", screen.text().contains("Later words."))
	var pressed := []
	screen.replay_pressed.connect(func() -> void: pressed.append("replay"))
	screen.menu_pressed.connect(func() -> void: pressed.append("menu"))
	await _settle()
	screen.click(screen.replay_button)
	screen.click(screen.menu_button)
	check("its buttons can be pressed", pressed == ["replay", "menu"], pressed)


func _test_room() -> void:
	var room: Node3D = load("res://scenes/room.tscn").instantiate()
	stage.add_child(room)
	check("with no headset, the room uses the laptop camera and the mouse", not room.in_vr and room.grabber == room.mouse_grabber and room.camera.current)
	check("the pointer and the grabber look through that camera", room.pointer.camera == room.camera and room.mouse_grabber.camera == room.camera)
	check("the pointer knows the grab layer", room.pointer.grabber == room.grabber)
	check("the camera starts in front of what it looks at", room.camera.global_position.distance_to(room.focus) > 0.5
		and room.camera.global_position.z > room.focus.z)
	var before: Vector3 = room.camera.global_position
	room.orbit(90.0, 0.0)
	check("the laptop camera can walk around the focus", room.camera.global_position.x > room.focus.x + 1.0
		and is_equal_approx(room.camera.global_position.distance_to(room.focus), before.distance_to(room.focus)))
	room.orbit(0.0, 500.0, -99.0)
	check("...within limits", room.pitch_degrees == 70.0 and room.distance == room.min_distance)
	check("the pointing hand follows the setting", room.pointer.hand == room.get_node("XROrigin3D/RightAim"))
	saves.set_setting("pointer_hand", "left")
	check("...and changes when the setting does", room.pointer.hand == room.get_node("XROrigin3D/LeftAim"))
	saves.set_setting("comfort", "seated")
	check("seated comfort lowers the room around the player", is_equal_approx(room.xr_origin.position.y, room.SEATED_LOWER))
	saves.set_setting("comfort", "standing")
	var away := []
	room.player_away.connect(func(gone) -> void: away.append(gone))
	room.clear_virtual_room()
	var environment: Environment = room.get_node("WorldEnvironment").environment
	check("for mixed reality the virtual floor and sky are taken away", not room.get_node("Floor").visible and not room.get_node("Stage").visible
		and environment.background_mode == Environment.BG_COLOR and environment.background_color.a == 0.0)
	check("...and the lights stay, so the lesson is still lit", room.get_node("KeyLight").visible and environment.ambient_light_energy > 0.0)
	check("the project asks the headset for passthrough", ProjectSettings.get_setting("xr/openxr/extensions/meta/passthrough", false) == true
		and str(ProjectSettings.get_setting("xr/openxr/environment_blend_mode", "0")) == "2" and room.passthrough)
	var start: Vector3 = room.xr_origin.global_position
	room.turn_player(90.0)
	var focus_flat := Vector3(room.focus.x, 0, room.focus.z)
	check("a snap turn swings the player around what they are looking at, at the same distance",
		is_equal_approx(room.xr_origin.global_position.distance_to(focus_flat), start.distance_to(focus_flat))
		and not room.xr_origin.global_position.is_equal_approx(start), room.xr_origin.global_position)
	room.turn_player(-90.0)
	check("...and back", room.xr_origin.global_position.is_equal_approx(start))
	check("the room knows where the eyes are", room.eye_position() == room.camera.global_position)


func _test_main_scene() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	stage.add_child(main)
	check("the first scene has the room and the lesson menu", main.has_node("Room") and main.menu.cards.size() >= 1)
	var real = LessonCatalog.load_from()
	check("the menu lists the app's real lessons", main.menu.cards.has(real.lessons[0].id), main.menu.cards.keys())
	check("the project starts in this scene", ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/main.tscn")


# ------------------------------------------------------------ lesson scene

func _test_lesson_wires_data() -> void:
	var scene := _sorting_scene()
	await _settle()
	check("a well-made scene has no problems", scene.problems.is_empty(), scene.problems)
	var cube: GrabbableObject = scene.get_node("Cube")
	check("objects get their type, name and spec from the data", cube.object_type == &"cube" and cube.display_name == "small cube" and cube.spec.size == "small")
	check("an object's name tag shows its name", cube.get_node("Name").text == "Small cube")
	var hole: SnapZone = scene.get_node("Tray/CubeHole")
	check("zones get what they take and their name from the data", hole.accepts == &"cube" and hole.display_name == "square hole")
	check("the tutor opens with the lesson's intro", scene.last_message == "Put each shape in its hole." and scene.tutor_panel.message == scene.last_message, scene.last_message)
	check("the panel lists the steps, the first one current", scene.tutor_panel.text().contains("current Set down the tray")
		and scene.tutor_panel.text().contains("locked Place the cube") and scene.tutor_panel.text().contains("0 of 4 done"), scene.tutor_panel.text())
	check("the place for the current step is lit, the others aren't",
		scene.get_node("Table/TraySpot").is_highlighted() and not hole.is_highlighted())
	scene.runner.lesson.steps[0]["guide"] = false
	scene._update_guides()
	check("a step marked as unguided lights nothing: finding the place is the task", not scene.get_node("Table/TraySpot").is_highlighted())
	check("the success screen waits, hidden", not scene.success_screen.visible)
	check("the world is plain data for the step checker", scene.world().zones["Tray/CubeHole"] == {"filled": false, "objects": []})


func _test_lesson_mistakes() -> void:
	var scene := _sorting_scene()
	await _settle()
	var tray: GrabbableObject = scene.get_node("Tray")
	var cube: GrabbableObject = scene.get_node("Cube")
	var big: GrabbableObject = scene.get_node("BigCube")
	var ball: GrabbableObject = scene.get_node("Ball")
	_put(ball, scene.get_node("Table/TraySpot"))
	await _settle()
	check("an object let go over a place meant for other things just goes home: not a mistake",
		scene.runner.mistakes() == 0 and not ball.is_installed and ball.global_position.is_equal_approx(ball.home_transform.origin))
	_put(ball, scene.get_node("Tray/CubeHole"))
	await _settle()
	check("the wrong one of its own choices is a mistake", scene.runner.mistakes() == 1 and not ball.is_installed)
	check("...and the tutor explains, as a correction",
		scene.last_message == "The ball doesn't go in the square hole. The cube goes in the square hole." and scene.tutor_panel.message_kind == "warn", scene.last_message)
	_put(cube, scene.get_node("Tray/CubeHole"))
	await _settle()
	check("too early is a mistake, and the tutor says what comes first",
		scene.runner.mistakes() == 2 and scene.last_message == "Not yet. First: Set down the tray. The cube goes in the square hole.", scene.last_message)
	_put(tray, scene.get_node("Table/TraySpot"))
	await _settle()
	check("the right object completes its step", scene.runner.is_done("shapes.sorting.place_tray") and tray.is_installed)
	check("the tutor praises, then names the next step",
		scene.last_message == "Yes! Everything sits on the tray.\n\nNext: Place the cube. The cube goes in the square hole." and scene.tutor_panel.message_kind == "good", scene.last_message)
	check("the highlight moves to the next step's place", scene.get_node("Tray/CubeHole").is_highlighted() and not scene.get_node("Table/TraySpot").is_highlighted())
	_put(big, scene.get_node("Tray/CubeHole"))
	await _settle()
	check("an object that breaks the lesson's rule is a mistake, and the tutor says why",
		scene.runner.mistakes() == 3 and scene.last_message == "The big cube is big; the blue tray is small. The cube goes in the square hole.", scene.last_message)
	var mistakes: Array = scene.runner.result().step_results[1].mistakes
	check("each mistake is kept with its kind and what happened",
		mistakes.size() == 3 and mistakes[0].kind == "wrong_object" and mistakes[1].kind == "too_early" and mistakes[2].kind == "wrong_fit"
		and mistakes[2].detail == "big cube on square hole", mistakes)


func _test_lesson_to_the_end() -> void:
	var scene := _sorting_scene()
	await _settle()
	var finished := []
	scene.lesson_finished.connect(func(result) -> void: finished.append(result))
	_put(scene.get_node("Ball"), scene.get_node("Tray/CubeHole"))
	_put(scene.get_node("Tray"), scene.get_node("Table/TraySpot"))
	_put(scene.get_node("Cube"), scene.get_node("Tray/CubeHole"))
	await _settle()
	check("part way, nothing is saved and the screen stays hidden", saves.results(SORTING).is_empty() and not scene.success_screen.visible)
	check("the panel counts the steps done", scene.tutor_panel.text().contains("2 of 4 done"), scene.tutor_panel.text())
	_put(scene.get_node("Ball"), scene.get_node("Tray/BallHole"))
	await _settle()
	check("the last required step ends the lesson", scene.runner.state == LessonRunner.State.DONE and finished.size() == 1)
	var runs: Array = saves.results(SORTING)
	check("the result is saved once, through SaveService", runs.size() == 1 and runs[0].completed and runs[0].score == 75 and runs[0].mistakes == 1, runs)
	check("...with every step, by its stable id", runs[0].step_results.size() == 4 and runs[0].step_results[0].step_id == "shapes.sorting.place_tray")
	check("the lesson counts as done for this learner", saves.is_lesson_done(SORTING))
	check("the success screen shows the score and what was learned",
		scene.success_screen.visible and scene.success_screen.text().contains("Score: 75 (out of 100)")
		and scene.success_screen.text().contains("A shape only fits a hole of its size.") and scene.success_screen.text().contains("Saved to your progress"), scene.success_screen.text())
	check("the tutor's last words are on the screen and the panel",
		scene.success_screen.text().contains("All sorted! Score 75.") and scene.last_message == "All sorted! Score 75.", scene.last_message)
	check("the zones are locked", scene.get_node("Table/Spare").locked)
	_put(scene.get_node("BigCube"), scene.get_node("Table/Spare"))
	scene.give_hint()
	await _settle()
	check("nothing counts after the end", not scene.get_node("BigCube").is_installed and scene.runner.mistakes() == 1 and scene.runner.hints() == 0
		and saves.results(SORTING).size() == 1)


func _test_lesson_hint_and_leave() -> void:
	var scene := _sorting_scene()
	await _settle()
	scene.tutor_panel.click(scene.tutor_panel.hint_button)
	await _settle()
	check("the Hint button asks the tutor about the current step", scene.last_message == "Look at the holes. Put the tray on the table.", scene.last_message)
	check("...and the hint is counted", scene.runner.hints() == 1 and scene.runner.result().step_results[0].hints == 1)
	scene.leave()
	check("leaving before starting saves nothing", saves.results(SORTING).is_empty())
	scene._left = false
	_put(scene.get_node("Tray"), scene.get_node("Table/TraySpot"))
	await _settle()
	scene.tutor_panel.click(scene.tutor_panel.exit_button)
	var runs: Array = saves.results(SORTING)
	check("leaving part way saves the run as not completed", runs.size() == 1 and runs[0].completed == false and runs[0].hints == 1, runs)
	check("...and the lesson doesn't count as done", not saves.is_lesson_done(SORTING) and saves.progress(SORTING).attempts == 1)
	scene.leave()
	check("pressing Leave twice doesn't save twice", saves.results(SORTING).size() == 1)


func _test_caption_and_markers() -> void:
	var scene := _path_scene()
	var caption := Label3D.new()
	caption.name = "Caption"
	scene.add_child(caption)
	scene.caption = caption
	for node_name in ["A", "B"]:
		var marker := MeshInstance3D.new()
		marker.name = "Marker"
		scene.get_node("Track/" + node_name).add_child(marker)
	scene._update_guides()
	await _settle()
	var a_marker: Node3D = scene.get_node("Track/A/Marker")
	var b_marker: Node3D = scene.get_node("Track/B/Marker")
	check("once a group of places is reached, each of its markers shows", a_marker.visible and b_marker.visible)
	_put(scene.get_node("Marble"), scene.get_node("Track/A"))
	await _settle()
	check("a place that is done loses its marker; the rest keep theirs", not a_marker.visible and b_marker.visible)
	check("the caption carries the first sentence of what the tutor said", caption.text == "Yes!", caption.text)
	check("first sentences are cut cleanly", LessonScene.first_sentence("Not the left dock. The right one has a flag.") == "Not the left dock."
		and LessonScene.first_sentence("One line only") == "One line only" and LessonScene.first_sentence("Yes! A is the start.\n\nNext: B.") == "Yes!")


func _test_lesson_path_effects_and_decoys() -> void:
	var scene := _path_scene()
	await _settle()
	check("the path scene has no problems", scene.problems.is_empty(), scene.problems)
	var marble: GrabbableObject = scene.get_node("Marble")
	var flag: Node3D = scene.get_node("Flag")
	_put(marble, scene.get_node("Track/B"))
	await _settle()
	check("skipping ahead on the path is too early", scene.runner.mistakes() == 1 and scene.last_message.begins_with("Not yet. First: Roll to A."), scene.last_message)
	_put(marble, scene.get_node("Dock/Left"))
	await _settle()
	check("a decoy says too early just as the right place would, so it doesn't give itself away",
		scene.runner.mistakes() == 2 and scene.last_message.begins_with("Not yet. First: Roll to B."), scene.last_message)
	_put(marble, scene.get_node("Track/A"))
	_put(marble, scene.get_node("Track/B"))
	await _settle()
	check("the same object passes through each point in turn", scene.runner.done_count() == 2 and marble.can_grab())
	check("a step's effects happen when it is done: a node is shown", flag.visible)
	var material = marble.get_node("Mesh").material_override
	check("...and a node is tinted", material is StandardMaterial3D and material.albedo_color.is_equal_approx(Color.RED), material)
	_put(marble, scene.get_node("Dock/Left"))
	await _settle()
	check("the right place and its decoys glow alike, so the glow gives nothing away",
		scene.get_node("Dock/Right").is_highlighted() and scene.get_node("Dock/Left").is_highlighted())
	check("now the decoy is a wrong_place mistake", scene.runner.mistakes() == 3
		and scene.runner.result().step_results[2].mistakes[1].kind == "wrong_place", scene.runner.result().step_results[2])
	check("...and the tutor names the place and gives the hint", scene.last_message == "Not the left dock. The right dock is the one with the flag.", scene.last_message)
	_put(marble, scene.get_node("Dock/Right"))
	await _settle()
	check("the right place finishes the lesson", scene.runner.state == LessonRunner.State.DONE and marble.is_installed)
	check("the last step's effect hides the node again", not flag.visible)
	check("the score reflects the three mistakes", saves.results(PATH)[0].score == 70, saves.results(PATH))


func _test_lesson_reports_scene_problems() -> void:
	var scene: Node3D = LessonScene.new()
	scene.lesson_id = SORTING
	scene.catalog = catalog
	scene.menu_scene = ""
	_object(scene, "Cube", Vector3.ZERO)
	_object(scene, "Stray", Vector3.ZERO)
	_zone(scene, "Loose", Vector3.ZERO)
	stage.add_child(scene)
	var text := "\n".join(scene.problems)
	check("a missing object is reported by its path", text.contains('object "Tray"'), text)
	check("a missing zone is reported by its path", text.contains('zone "Tray/CubeHole"'), text)
	check("an object the data doesn't list is reported", text.contains('"Stray" is in the scene but not in the lesson'), text)
	check("a zone no step uses is reported", text.contains('"Loose" is in the scene but no step uses it'), text)
	var unknown: Node3D = LessonScene.new()
	unknown.lesson_id = "nope.nope"
	unknown.catalog = catalog
	_panel(TutorPanel, "TutorPanel", unknown)
	stage.add_child(unknown)
	check("an unknown lesson is reported and shown, not a crash", unknown.problems.size() == 1 and unknown.tutor_panel.message.contains("nope.nope"))
	unknown.give_hint()
	unknown.leave()
	check("...and its buttons are harmless", unknown.runner == null)


# -------------------------------------------------------------------- rules

## VR rule: 3D panels only. A CanvasLayer never shows in the headset.
func _test_no_screen_ui() -> void:
	var hits := _files_with(["res://scripts", "res://scenes", "res://lessons"], ["CanvasLayer"], ["gd", "tscn"])
	check("no script or scene uses a CanvasLayer", hits.is_empty(), hits)


## One theme file holds every panel color and text size.
func _test_theme_owns_the_colors() -> void:
	var hits := []
	for hit in _files_with(["res://scripts/ui"], ["Color(", "Color.html", "font_size\", "], ["gd"]):
		if not hit.begins_with("res://scripts/ui/ui_theme.gd"):
			hits.append(hit)
	check("panels take their colors from ui_theme.gd", hits.is_empty(), hits)
	var sums := _files_with(["res://scripts/ui"], ["SIZE_BODY +", "SIZE_SMALL +", "SIZE_TINY +", "SIZE_HEADING -", "SIZE_DISPLAY -", "SIZE_TITLE -"], ["gd"])
	check("panels use the theme's named text sizes, not sums of them", sums.is_empty(), sums)
	check("seconds read as minutes and seconds", UITheme.clock_text(75) == "1:15" and UITheme.clock_text(5) == "0:05" and UITheme.clock_text(600) == "10:00")
	var first: GradientTexture2D = UITheme.wash("biology.heart")
	var again: GradientTexture2D = UITheme.wash("biology.heart")
	check("the same text always gets the same wash", first.gradient.get_color(0) == again.gradient.get_color(0))
	var colors := {}
	for seed_text in ["a.one", "b.two", "c.three", "d.four", "e.five", "f.six", "g.seven", "h.eight"]:
		colors[UITheme.wash(seed_text).gradient.get_color(0)] = true
	check("different lessons get different washes", colors.size() >= 3, colors.size())


## Lines (outside comments) in files under `folders` that contain any of `words`.
func _files_with(folders: Array, words: Array, extensions: Array) -> Array:
	var hits := []
	var pending := folders.duplicate()
	while not pending.is_empty():
		var folder: String = pending.pop_back()
		var dir := DirAccess.open(folder)
		if dir == null:
			continue
		for sub in dir.get_directories():
			pending.append(folder + "/" + sub)
		for file in dir.get_files():
			if not file.get_extension() in extensions:
				continue
			var number := 0
			for line in FileAccess.get_file_as_string(folder + "/" + file).split("\n"):
				number += 1
				var code := line.get_slice("#", 0) if file.ends_with(".gd") else line
				for word in words:
					if code.contains(word):
						hits.append("%s/%s:%d %s" % [folder, file, number, code.strip_edges()])
	return hits
