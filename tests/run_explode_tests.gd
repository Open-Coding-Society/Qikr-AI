extends "res://tests/suite.gd"
## The heart pulled apart and its beat: the one clock (scripts/core/cycle.gd),
## the pulses and the blood that keep time with it, the exploded view
## (scripts/core/exploded_view.gd), the room dimming around it, and the heart
## lesson with its "view" control. The heart's timing is checked against
## docs/HEART_BEHAVIOR.md.
##
##   godot --headless --script res://tests/run_explode_tests.gd

const Cycle := preload("res://scripts/core/cycle.gd")
const Pulse := preload("res://scripts/core/pulse.gd")
const PathFlow := preload("res://scripts/core/path_flow.gd")
const ExplodedView := preload("res://scripts/core/exploded_view.gd")
const SnapZone := preload("res://scripts/core/snap_zone.gd")
const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")
const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")
const SaveServiceScript := preload("res://scripts/save/save_service.gd")
const TutorServiceScript := preload("res://scripts/tutor/tutor_service.gd")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")

const HEART := "res://lessons/biology/heart/heart.tscn"
const TEST_SAVE := "user://test_explode_save.json"
const LABELS := ["RightAtrium", "RightVentricle", "LeftAtrium", "LeftVentricle", "Tricuspid", "Mitral"]
const FLOW := ["VenaCava", "RightAtrium", "RightVentricle", "Lungs", "LeftAtrium", "LeftVentricle", "Aorta"]
## Which part of the heart each label slot names.
const SLOT_PARTS := {"RightAtrium": "right_atrium", "RightVentricle": "right_ventricle", "LeftAtrium": "left_atrium",
	"LeftVentricle": "left_ventricle", "Tricuspid": "valve_tricuspid", "Mitral": "valve_mitral"}
## A rise to the middle of the cycle and back down.
const HILL := [Vector2(0.0, 0.0), Vector2(0.5, 1.0), Vector2(1.0, 0.0)]
const CORNER := [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0)]
const OFFSET_A := Vector3(0, 0, 1)
const OFFSET_B := Vector3(0, 1, 0)

var made: Array[Node] = []
var saves: Node
var tutor: Node


func tests() -> Array:
	return [_test_cycle_tracks, _test_cycle_beats_once_a_cycle, _test_cycle_mean,
		_test_heart_valves_take_turns, _test_heart_flow_waits_for_its_valve, _test_heart_chambers_in_order,
		_test_pulse_scales_with_its_track, _test_pulse_swings, _test_pulse_drives_a_shape_key, _test_pulse_gentle,
		_test_pulse_adds_to_other_movement,
		_test_flow_follows_its_track, _test_flow_follows_moving_places,
		_test_view_opens_by_offsets, _test_view_closes_exactly, _test_view_survives_many_toggles, _test_view_now,
		_test_view_shows_and_hides, _test_view_puts_away_loose_things, _test_view_gentle, _test_view_see_through,
		_test_view_names, _test_view_focus,
		_test_room_dims,
		_test_heart_scene_is_clean, _test_heart_view_control, _test_heart_slots_ride_their_parts,
		_test_heart_placed_card_stays_on_its_slot, _test_heart_names_wait_for_their_labels,
		_test_heart_flow_shown_while_open, _test_heart_flow_kept_once_earned_while_open, _test_heart_flow_kept_once_earned_before,
		_test_heart_cards_wait_while_open, _test_heart_room_dims_while_open, _test_heart_rapid_toggles, _test_heart_reopened_while_closing, _test_heart_budget,
		_test_catalog_checks_explore]


func before_each() -> void:
	for node in made:
		if is_instance_valid(node):
			node.free()
	made.clear()


func after_all() -> void:
	before_each()
	_clear_save()


func _add(node: Node, parent: Node = null) -> Node:
	(parent if parent else root).add_child(node)
	if parent == null:
		made.append(node)
	return node


func _points(list: Array) -> PackedVector2Array:
	return PackedVector2Array(list)


## A cycle of one second with a track called "t", under `parent` (or the root).
func _cycle(points := HILL, parent: Node = null) -> Node:
	var cycle := Cycle.new()
	cycle.name = "Cycle"
	cycle.tracks = {"t": _points(points)}
	_add(cycle, parent)
	cycle.set_process(false)
	return cycle


# --- the cycle -------------------------------------------------------------


func _test_cycle_tracks() -> void:
	var cycle := _cycle()
	check("a track is its points' values at its points", is_zero_approx(cycle.value("t", 0.0)) and is_equal_approx(cycle.value("t", 0.5), 1.0))
	check("between two points it is in between", is_equal_approx(cycle.value("t", 0.25), 0.5), cycle.value("t", 0.25))
	var low: float = cycle.value("t", 0.05)
	check("it eases: slow near a point, faster in the middle", low > 0.0 and low < 0.1, low)
	check("a moment past the end of the cycle is the same moment in the next", is_equal_approx(cycle.value("t", 1.25), cycle.value("t", 0.25)) and is_equal_approx(cycle.value("t", 3.25), cycle.value("t", 0.25)))
	cycle.phase = 0.9
	cycle.advance(0.3)
	check("moving on past the end starts the cycle again", is_equal_approx(cycle.phase, 0.2), cycle.phase)
	check("value with no moment is the value now", is_equal_approx(cycle.value("t"), cycle.value("t", 0.2)))
	check("a track that isn't there is 0", cycle.value("nothing", 0.3) == 0.0 and not cycle.has_track("nothing") and cycle.has_track("t"))


func _test_cycle_beats_once_a_cycle() -> void:
	var problems := []
	for rate in [0.5, 1.0, 2.0, 3.7]:
		var cycle := _cycle()
		cycle.beat_at = 0.3
		cycle.rate = rate
		var when := []
		cycle.beat.connect(func() -> void: when.append(cycle.phase))
		var step := 1.0 / 60.0
		# Ten whole cycles, in frames.
		for i in int(round(10.0 / rate / step)):
			cycle.advance(step)
		if when.size() != 10:
			problems.append("at rate %s it beat %d times in 10 cycles" % [rate, when.size()])
		for phase in when:
			if fposmod(phase - cycle.beat_at, 1.0) > step * rate + 1e-6:
				problems.append("at rate %s a beat came at %.3f" % [rate, phase])
				break
	check("beat comes once a cycle, as it passes beat_at, at any rate", problems.is_empty(), problems)
	var stopped := _cycle()
	var count := [0]
	stopped.beat.connect(func() -> void: count[0] += 1)
	stopped.rate = 0.0
	stopped.advance(5.0)
	check("at rate 0 the cycle stands still and doesn't beat", count[0] == 0 and stopped.phase == 0.0)


func _test_cycle_mean() -> void:
	var cycle := Cycle.new()
	cycle.tracks = {"flat": _points([Vector2(0, 0.4), Vector2(1, 0.4)]), "hill": _points(HILL), "half": _points([Vector2(0, 0), Vector2(0.5, 0), Vector2(0.5001, 1), Vector2(1, 1)])}
	_add(cycle)
	check("a flat track's mean is its value", is_equal_approx(cycle.mean("flat"), 0.4), cycle.mean("flat"))
	check("a hill's mean is half its top", absf(cycle.mean("hill") - 0.5) < 0.01, cycle.mean("hill"))
	check("a track that is on half the time averages a half", absf(cycle.mean("half") - 0.5) < 0.02, cycle.mean("half"))


# --- the heart's timing (docs/HEART_BEHAVIOR.md) ---------------------------


## The built heart's cycle, read without opening the lesson.
func _heart_cycle() -> Node:
	var scene: Node = load(HEART).instantiate()
	made.append(scene)
	return scene.get_node("Heart/Cycle")


func _moments() -> Array:
	var list := []
	for i in 100:
		list.append(i / 100.0)
	return list


func _test_heart_valves_take_turns() -> void:
	var cycle := _heart_cycle()
	check("the heart's beat takes 60/72 of a second at rest", is_equal_approx(cycle.period, 60.0 / 72.0), cycle.period)
	var together := []
	var open_when_shut := []
	for at in _moments():
		var inflow: float = cycle.value("av_valves", at)
		var outflow: float = cycle.value("outflow_valves", at)
		if inflow > 0.05 and outflow > 0.05:
			together.append(at)
		var all_shut: bool = (at >= 0.14 and at <= 0.20) or (at >= 0.48 and at <= 0.56)
		if all_shut and (inflow > 0.05 or outflow > 0.05):
			open_when_shut.append("%.2f: %.2f %.2f" % [at, inflow, outflow])
	check("the two pairs of valves are never open together", together.is_empty(), together)
	check("all four valves are shut from 0.14 to 0.20 and from 0.48 to 0.56", open_when_shut.is_empty(), open_when_shut)


func _test_heart_flow_waits_for_its_valve() -> void:
	var cycle := _heart_cycle()
	var ejected := []
	var filled := []
	for at in _moments():
		if is_zero_approx(cycle.value("outflow_valves", at)) and not is_zero_approx(cycle.value("ejection", at)):
			ejected.append(at)
		if is_zero_approx(cycle.value("av_valves", at)) and not is_zero_approx(cycle.value("filling", at)):
			filled.append(at)
	check("no blood leaves the ventricles while the pulmonary and aortic valves are shut", ejected.is_empty(), ejected)
	check("no blood fills the ventricles while the tricuspid and mitral are shut", filled.is_empty(), filled)


## The moment of the 100 at which a track is highest (or lowest).
func _peak(cycle: Node, track: String, lowest := false) -> float:
	var best := 0.0
	var best_value := INF if lowest else -INF
	for at in _moments():
		var now: float = cycle.value(track, at)
		if (now < best_value) if lowest else (now > best_value):
			best_value = now
			best = at
	return best


func _test_heart_chambers_in_order() -> void:
	var cycle := _heart_cycle()
	var atria_top := _peak(cycle, "atria")
	var ventricles_start := _peak(cycle, "ventricles", true)
	check("the atria squeeze hardest before the ventricles start", atria_top < ventricles_start, [atria_top, ventricles_start])
	check("the ventricles are fullest at 0.14", is_equal_approx(ventricles_start, 0.14) and is_zero_approx(cycle.value("ventricles", 0.14)), [ventricles_start, cycle.value("ventricles", 0.14)])
	var squeezed := _peak(cycle, "ventricles")
	check("...and most squeezed at 0.48", is_equal_approx(squeezed, 0.48) and is_equal_approx(cycle.value("ventricles", 0.48), 1.0), squeezed)
	# By the end of the beat the ventricles have filled from 0.94 down to
	# what is left for the atria to push in.
	var share: float = cycle.value("ventricles", 1.0) / cycle.value("ventricles", 0.56)
	check("about three quarters of the filling happens before the atria squeeze", share > 0.2 and share < 0.3, share)
	check("the beat is heard as the ventricles start", is_equal_approx(cycle.beat_at, 0.14), cycle.beat_at)


# --- a pulse that follows a cycle ------------------------------------------


## A holder with a cycle, a target "A" and a pulse on track "t" that moves A.
func _pulsed(setup: Callable, target: Node3D = null) -> Array:
	var holder := Node3D.new()
	_add(holder)
	var cycle := _cycle(HILL, holder)
	var part := target if target else Node3D.new()
	part.name = "A"
	holder.add_child(part)
	var pulse := Pulse.new()
	pulse.name = "Pulse"
	var list: Array[NodePath] = [NodePath("../A")]
	pulse.targets = list
	pulse.follow = NodePath("../Cycle")
	pulse.track = "t"
	setup.call(pulse)
	holder.add_child(pulse)
	pulse.set_process(false)
	return [cycle, part, pulse]


func _at(trio: Array, phase: float) -> void:
	trio[0].phase = phase
	trio[2]._process(0.0)


func _test_pulse_scales_with_its_track() -> void:
	var trio := _pulsed(func(pulse) -> void: pulse.amount = 1.5)
	_at(trio, 0.5)
	check("at the top of the track the target is `amount` times its size", trio[1].scale.is_equal_approx(Vector3.ONE * 1.5), trio[1].scale)
	_at(trio, 0.25)
	check("half way up it is half way there", trio[1].scale.is_equal_approx(Vector3.ONE * 1.25) and is_equal_approx(trio[2].strength, 0.5), [trio[1].scale, trio[2].strength])
	_at(trio, 0.0)
	check("at rest it is its own size", trio[1].scale.is_equal_approx(Vector3.ONE), trio[1].scale)
	var beats := [0]
	trio[2].beat.connect(func() -> void: beats[0] += 1)
	for i in 120:
		trio[0].advance(1.0 / 60.0)
		trio[2]._process(1.0 / 60.0)
	check("it says beat once each time the track rises", beats[0] == 2, beats[0])


func _test_pulse_swings() -> void:
	var trio := _pulsed(func(pulse) -> void:
		pulse.amount = 1.0
		pulse.swing = Vector3(0, 0, 90))
	_at(trio, 0.5)
	check("swing turns the target by its degrees at the top of the track", trio[1].basis.x.is_equal_approx(Vector3.UP) and trio[1].scale.is_equal_approx(Vector3.ONE), trio[1].basis)
	_at(trio, 0.0)
	check("and back at rest", trio[1].basis.is_equal_approx(Basis()), trio[1].basis)


func _shaped_mesh() -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(0.5, 0, 0), Vector3(0, 0.5, 0)])
	shape[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	var mesh := ArrayMesh.new()
	mesh.add_blend_shape("contract")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [shape])
	var node := MeshInstance3D.new()
	node.mesh = mesh
	return node


func _test_pulse_drives_a_shape_key() -> void:
	var shaped := _shaped_mesh()
	var trio := _pulsed(func(pulse) -> void:
		pulse.amount = 1.5
		pulse.shape_key = "contract", shaped)
	var key := shaped.find_blend_shape_by_name("contract")
	check("the made-up mesh has its shape key", key >= 0, key)
	_at(trio, 0.5)
	check("a target with the shape key is morphed by the track", is_equal_approx(shaped.get_blend_shape_value(key), 1.0), shaped.get_blend_shape_value(key))
	check("...and not scaled", shaped.scale.is_equal_approx(Vector3.ONE), shaped.scale)
	_at(trio, 0.25)
	check("half way up the shape is half on", is_equal_approx(shaped.get_blend_shape_value(key), 0.5), shaped.get_blend_shape_value(key))


func _test_pulse_gentle() -> void:
	var trio := _pulsed(func(pulse) -> void:
		pulse.amount = 1.5
		pulse.nudge = 0.2)
	trio[0].gentle = true
	_at(trio, 0.5)
	check("the gentle show moves half as much", trio[1].scale.is_equal_approx(Vector3.ONE * 1.25) and trio[1].position.is_equal_approx(Vector3(0, 0.1, 0)), [trio[1].scale, trio[1].position])


func _test_pulse_adds_to_other_movement() -> void:
	var trio := _pulsed(func(pulse) -> void:
		pulse.amount = 1.0
		pulse.nudge = 0.2)
	var part: Node3D = trio[1]
	_at(trio, 0.5)
	check("a nudge moves the target", part.position.is_equal_approx(Vector3(0, 0.2, 0)), part.position)
	# Something else (an exploded view) moves it too.
	part.position += Vector3(1, 0, 0)
	_at(trio, 0.0)
	check("at rest the other movement is kept", part.position.is_equal_approx(Vector3(1, 0, 0)), part.position)
	_at(trio, 0.5)
	check("and the beat adds to it", part.position.is_equal_approx(Vector3(1, 0.2, 0)), part.position)


# --- blood that follows a cycle --------------------------------------------


func _test_flow_follows_its_track() -> void:
	var holder := Node3D.new()
	_add(holder)
	# Still for the first half of the cycle, moving for the second.
	var cycle := _cycle([Vector2(0, 0), Vector2(0.45, 0), Vector2(0.55, 1), Vector2(0.95, 1), Vector2(1.0, 0)], holder)
	var flow := PathFlow.new()
	flow.follow = NodePath("../Cycle")
	flow.track = "t"
	flow.count = 4
	holder.add_child(flow)
	flow.set_process(false)
	flow.set_points(PackedVector3Array(CORNER))
	var bead: Node3D = flow.get_child(1)
	var before := bead.position
	cycle.phase = 0.2
	flow._process(0.5)
	check("while the track is 0 the beads stay still", bead.position == before and flow._travelled == 0.0, flow._travelled)
	cycle.phase = 0.75
	flow._process(0.1)
	check("while it is 1 they move", bead.position.distance_to(before) > 0.01, bead.position.distance_to(before))
	flow._travelled = 0.0
	cycle.phase = 0.0
	for i in 600:
		cycle.advance(1.0 / 600.0)
		flow._process(1.0 / 600.0)
	check("over a whole cycle they still go `speed` meters a second on average", absf(flow._travelled - flow.speed) < flow.speed * 0.05, [flow._travelled, flow.speed])


func _test_flow_follows_moving_places() -> void:
	var holder := Node3D.new()
	_add(holder)
	for i in CORNER.size():
		var place := Node3D.new()
		place.name = "P%d" % i
		place.position = CORNER[i]
		holder.add_child(place)
	var flows := []
	for live in [true, false]:
		var flow := PathFlow.new()
		var places: Array[NodePath] = [NodePath("../P0"), NodePath("../P1"), NodePath("../P2")]
		flow.route = places
		flow.live = live
		holder.add_child(flow)
		flow.set_process(false)
		flows.append(flow)
	holder.get_node("P2").position = Vector3(1, 2, 0)
	for flow in flows:
		flow._process(0.0)
	var end: Vector3 = flows[0].position_at(flows[0].length - 0.0001)
	check("a live route follows a place that moved", end.distance_to(Vector3(1, 2, 0)) < 0.01, end)
	check("one that isn't live keeps the route it read", flows[1].position_at(flows[1].length - 0.0001).distance_to(CORNER[2]) < 0.01)


# --- the exploded view on a made-up model ----------------------------------


func _box(node_name: String, at: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * 0.2
	mesh.material = StandardMaterial3D.new()
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.position = at
	return node


func _zone(node_name: String, at: Vector3) -> SnapZone:
	var zone := SnapZone.new()
	zone.name = node_name
	zone.accepts = &"tag"
	zone.position = at
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3.ONE * 0.1
	zone.add_child(shape)
	return zone


func _object(node_name: String, at: Vector3) -> GrabbableObject:
	var object := GrabbableObject.new()
	object.name = node_name
	object.object_type = &"tag"
	object.position = at
	object.collision_layer = 4
	return object


## Two parts, A and B, with what rides on them, and a view over them:
## {rig, view, a, b, slot, marker, shelf, card, drop, loose, show, hide}.
func _rig(setup := Callable()) -> Dictionary:
	var rig := Node3D.new()
	rig.name = "Rig"
	var bits := {"rig": rig}
	bits.a = _box("PartA", Vector3(0, 0, 0))
	bits.b = _box("PartB", Vector3(1, 0, 0))
	bits.slot = _zone("Slot", Vector3(0, 0.5, 0))
	bits.shelf = _zone("Shelf", Vector3(1, 0.5, 0))
	bits.marker = Node3D.new()
	bits.marker.name = "Marker"
	bits.marker.position = Vector3(1, -0.3, 0)
	bits.card = _object("Card", Vector3(3, 0, 0))
	# Set down on the shelf, not installed.
	bits.drop = _object("Drop", Vector3(1, 0.5, 0))
	bits.loose = _object("Loose", Vector3(-3, 0, 0))
	bits.show = Node3D.new()
	bits.show.name = "ShowMe"
	bits.show.visible = false
	bits.hide = Node3D.new()
	bits.hide.name = "HideMe"
	for key in ["a", "b", "slot", "shelf", "marker", "card", "drop", "loose", "show", "hide"]:
		rig.add_child(bits[key])
	var view := ExplodedView.new()
	view.name = "View"
	var parts: Array[NodePath] = [NodePath("../PartA"), NodePath("../PartB")]
	view.parts = parts
	view.offsets = PackedVector3Array([OFFSET_A, OFFSET_B])
	var riders: Array[NodePath] = [NodePath("../Slot"), NodePath("../Marker"), NodePath("../Shelf")]
	view.riders = riders
	view.rides = PackedInt32Array([0, 1, 1])
	var carried: Array[NodePath] = [NodePath("../Drop")]
	view.carried = carried
	var shown: Array[NodePath] = [NodePath("../ShowMe")]
	view.show_when_open = shown
	var hidden: Array[NodePath] = [NodePath("../HideMe")]
	view.hide_when_open = hidden
	var away: Array[NodePath] = [NodePath("../Loose"), NodePath("../Card")]
	view.put_away = away
	var glass: Array[NodePath] = [NodePath("../PartA")]
	view.see_through = glass
	view.dim_time = 0.1
	view.open_time = 0.5
	view.stagger = 0.05
	if setup.is_valid():
		setup.call(view)
	rig.add_child(view)
	bits.view = view
	_add(rig)
	view.set_process(false)
	# The card goes in its slot, as a player would put it.
	bits.card.grab()
	bits.card.global_position = bits.slot.snap_transform().origin
	bits.card.drop(bits.slot)
	return bits


## Where everything that should move is now.
func _where(bits: Dictionary) -> Dictionary:
	var at := {}
	for key in ["a", "b", "slot", "shelf", "marker", "card", "drop"]:
		at[key] = bits[key].global_position
	return at


func _play_view(view: Node, seconds: float) -> void:
	for i in int(ceil(seconds * 60.0)):
		view._process(1.0 / 60.0)


func _off(bits: Dictionary, start: Dictionary, moves := {}) -> Array:
	var wrong := []
	var now := _where(bits)
	for key in start:
		var wanted: Vector3 = start[key] + moves.get(key, Vector3.ZERO)
		if now[key].distance_to(wanted) > 1e-4:
			wrong.append("%s is %.5f m off" % [key, now[key].distance_to(wanted)])
	return wrong


const OPEN_MOVES := {"a": OFFSET_A, "slot": OFFSET_A, "card": OFFSET_A, "b": OFFSET_B, "marker": OFFSET_B, "shelf": OFFSET_B, "drop": OFFSET_B}


func _test_view_opens_by_offsets() -> void:
	var bits := _rig()
	var view: Node3D = bits.view
	check("the view finds its parts", view.part_count() == 2 and bits.card.is_installed, view.part_count())
	var start := _where(bits)
	var heard := []
	view.changed.connect(func(open: bool) -> void: heard.append(open))
	view.set_value(1.0)
	check("opening says so at once", view.is_open and heard == [true], heard)
	_play_view(view, 1.0)
	var parts_only := {"a": start.a, "b": start.b}
	check("open, each part has moved by its offset", _off(bits, parts_only, OPEN_MOVES).is_empty(), _off(bits, parts_only, OPEN_MOVES))
	check("what rides on a part moves just as far: a slot, a marker, a shelf", _off(bits, start, OPEN_MOVES).is_empty(), _off(bits, start, OPEN_MOVES))
	check("the card in the slot is still on its snap point", bits.card.global_position.distance_to(bits.slot.snap_transform().origin) < 1e-4 and bits.card.is_installed)
	check("a drop resting on the shelf went with it, home and all", bits.drop.home_transform.origin.distance_to(start.drop + OFFSET_B) < 1e-4)
	check("and it is fully apart", is_equal_approx(view.amount, 1.0), view.amount)


func _test_view_closes_exactly() -> void:
	var bits := _rig()
	var view: Node3D = bits.view
	var start := _where(bits)
	view.set_value(1.0)
	_play_view(view, 1.0)
	var heard := []
	view.changed.connect(func(open: bool) -> void: heard.append(open))
	view.set_value(0.0)
	_play_view(view, 1.0)
	check("closed, every part and everything on it is back where it was", _off(bits, start).is_empty(), _off(bits, start))
	check("closing says so, and the view rests", heard == [false] and not view.is_open and view.amount == 0.0 and not view.is_processing(), [heard, view.amount])


func _test_view_survives_many_toggles() -> void:
	var bits := _rig()
	var view: Node3D = bits.view
	var start := _where(bits)
	for i in 30:
		view.toggle()
		_play_view(view, (i % 7 + 1) / 60.0)
	view.set_value(0.0)
	_play_view(view, 2.0)
	check("pressed again and again mid way, a final close puts everything back", _off(bits, start).is_empty(), _off(bits, start))


func _test_view_now() -> void:
	var bits := _rig()
	var view: Node3D = bits.view
	var start := _where(bits)
	view.set_value(1.0, true)
	check("set_value(1, true) is apart at once", _off(bits, start, OPEN_MOVES).is_empty() and view.amount == 1.0, _off(bits, start, OPEN_MOVES))
	view.set_value(0.0, true)
	check("set_value(0, true) is together at once", _off(bits, start).is_empty() and view.amount == 0.0 and not view.is_processing(), _off(bits, start))


func _test_view_shows_and_hides() -> void:
	var bits := _rig()
	var view: Node3D = bits.view
	view.set_value(1.0, true)
	check("open shows what only belongs to the open view", bits.show.visible)
	check("...and hides what would be in the way", not bits.hide.visible)
	view.set_value(0.0, true)
	check("closed puts both back as they were", not bits.show.visible and bits.hide.visible)
	view.set_value(1.0, true)
	# The lesson shows the node for good while the view is open.
	view.note_shown(bits.show, true)
	check("told the lesson showed it, it is still shown while open", bits.show.visible)
	view.set_value(0.0, true)
	check("...and stays shown after closing", bits.show.visible)


func _test_view_puts_away_loose_things() -> void:
	var bits := _rig()
	var view: Node3D = bits.view
	view.set_value(1.0, true)
	check("open, a loose object is put out of sight and can't be touched", not bits.loose.visible and bits.loose.collision_layer == 0, [bits.loose.visible, bits.loose.collision_layer])
	check("one already in its place stays", bits.card.visible and bits.card.collision_layer == 4)
	view.set_value(0.0, true)
	check("closed, the loose one comes back as it was", bits.loose.visible and bits.loose.collision_layer == 4, [bits.loose.visible, bits.loose.collision_layer])


## How far along its offset each part got at most, over an opening, and how
## long the opening took (seconds until fully apart).
func _opening(gentle: bool) -> Array:
	var bits := _rig()
	# Set after the view has read the learner's motion setting.
	bits.view.set_gentle(gentle)
	var view: Node3D = bits.view
	var start := _where(bits)
	var furthest := 0.0
	var took := 0.0
	view.set_value(1.0)
	for i in 240:
		view._process(1.0 / 60.0)
		furthest = maxf(furthest, (bits.a.global_position - start.a).dot(OFFSET_A) / OFFSET_A.length_squared())
		furthest = maxf(furthest, (bits.b.global_position - start.b).dot(OFFSET_B) / OFFSET_B.length_squared())
		if took == 0.0 and view.amount >= 1.0:
			took = (i + 1) / 60.0
	return [furthest, took]


func _test_view_gentle() -> void:
	var usual := _opening(false)
	var gentle := _opening(true)
	check("the usual opening swings a little past and settles", usual[0] > 1.01, usual)
	check("the gentle one never goes past a part's place", gentle[0] <= 1.0 + 1e-6, gentle)
	check("...and takes longer", gentle[1] > usual[1] and usual[1] > 0.0, [usual[1], gentle[1]])


func _test_view_see_through() -> void:
	var bits := _rig()
	var view: Node3D = bits.view
	var glass := bits.a.get_surface_override_material(0) as BaseMaterial3D
	check("together, a see-through part is drawn clear", glass != null and glass.albedo_color.a < 1.0 and glass.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, glass)
	check("a part not listed is left alone", bits.b.get_surface_override_material(0) == null)
	view.set_value(1.0)
	_play_view(view, 1.0)
	check("fully apart, it is solid again, with no override", bits.a.get_surface_override_material(0) == null)
	view.set_value(0.0, true)
	var again := bits.a.get_surface_override_material(0) as BaseMaterial3D
	check("together again, it is clear again", again != null and again.albedo_color.a < 1.0)


func _test_view_names() -> void:
	var bits := _rig()
	var view: Node3D = bits.view
	check("a part's key is its node name in snake_case", view.part_key(0) == "part_a" and view.part_key(1) == "part_b")
	check("a part's middle is where its mesh is", view.part_center(1).is_equal_approx(Vector3(1, 0, 0)), view.part_center(1))
	view.describe({"part_a": {"name": "Part A", "about": "The first part."}}, "Name it first.")
	check("describe gives a part its name", view.name_shown("part_a") == "Part A", view.name_shown("part_a"))
	check("a part with no words has no name tag", view.name_shown("part_b") == "")
	view.set_known({"part_a": false})
	check("a part the player may not know yet shows ?", view.name_shown("part_a") == "?", view.name_shown("part_a"))
	view.set_known({"part_a": true})
	check("once known it shows its name again", view.name_shown("part_a") == "Part A")


func _test_view_focus() -> void:
	var bits := _rig()
	var view: Node3D = bits.view
	view.describe({"part_a": {"name": "Part A", "about": "A."}, "part_b": {"name": "Part B", "about": "B."}})
	var heard := []
	view.focused.connect(func(part: String) -> void: heard.append(part))
	view.set_value(1.0, true)
	var b_at: Vector3 = view.part_center(1)
	view.aim_override = [b_at + Vector3(0.05, 0, 3), Vector3.FORWARD]
	view._process(0.0)
	check("pointing near a part's middle picks it", view.focus == "part_b" and heard == ["part_b"], [view.focus, heard])
	view.aim_override = [view.part_center(0) + Vector3(0, 0, 3), Vector3.FORWARD]
	view._process(0.0)
	check("pointing at another picks that one", view.focus == "part_a" and heard[-1] == "part_a", heard)
	view.aim_override = [Vector3(5, 5, 3), Vector3.FORWARD]
	view._process(0.0)
	check("pointing at nothing picks nothing", view.focus == "" and heard[-1] == "", heard)
	view.aim_override = [b_at + Vector3(0, 0, -3), Vector3.FORWARD]
	view._process(0.0)
	check("a part behind the player isn't picked", view.focus == "", view.focus)


# --- the room ---------------------------------------------------------------


func _test_room_dims() -> void:
	var room: Node3D = load("res://scenes/room.tscn").instantiate()
	_add(room)
	check("a room starts undimmed, with no shell", room.dim == 0.0 and room.get_node_or_null("Dim") == null)
	room.set_dim(0.0)
	check("dimming by nothing makes no shell", room.get_node_or_null("Dim") == null)
	room.set_dim(0.3)
	var shell := room.get_node_or_null("Dim") as MeshInstance3D
	check("dimming makes the dark shell", shell != null and shell.visible)
	if shell == null:
		return
	var alpha := func() -> float: return (shell.material_override as StandardMaterial3D).albedo_color.a
	check("the shell is as dark as asked", is_equal_approx(alpha.call(), 0.3) and is_equal_approx(room.dim, 0.3), alpha.call())
	room.set_dim(0.7)
	check("darker when asked", is_equal_approx(alpha.call(), 0.7), alpha.call())
	room.set_dim(4.0)
	check("never darker than black", room.dim == 1.0)
	room.set_dim(0.0)
	check("at 0 the shell is hidden", not shell.visible and room.dim == 0.0)


# --- the heart lesson -------------------------------------------------------


func _clear_save() -> void:
	for suffix in ["", ".tmp", ".bak", ".bad"]:
		if FileAccess.file_exists(TEST_SAVE + suffix):
			DirAccess.remove_absolute(TEST_SAVE + suffix)


func _heart() -> Node3D:
	if saves == null:
		saves = service("SaveService", SaveServiceScript)
		tutor = service("TutorService", TutorServiceScript)
	_clear_save()
	saves.use_sync(null)
	saves.use_backend(LocalSaveBackend.new(TEST_SAVE))
	tutor.use_catalog(LessonCatalog.load_from())
	tutor.use_provider("local")
	var scene: Node3D = load(HEART).instantiate()
	scene.catalog = LessonCatalog.load_from()
	scene.menu_scene = ""
	scene.finish_delay = 0.0
	scene.question_delay = 0.0
	_add(scene)
	return scene


## Picks an object up and lets it go on a zone, as a grabber would.
func _put(object: GrabbableObject, zone: SnapZone) -> void:
	object.grab()
	object.global_position = zone.snap_transform().origin
	object.drop(zone)


## Runs the view until it is fully open, or closed and at rest.
func _finish(view: Node) -> void:
	for i in 600:
		view._process(1.0 / 60.0)
		if (view.is_open and view.amount >= 1.0) or (not view.is_open and not view.is_processing()):
			return


func _part_index(view: Node, key: String) -> int:
	for i in view.parts.size():
		if view.part_key(i) == key:
			return i
	return -1


func _parts_at(view: Node) -> Array:
	var list := []
	for part in view._parts:
		list.append(part.global_position if part else Vector3.ZERO)
	return list


func _test_heart_scene_is_clean() -> void:
	var scene := _heart()
	check("the heart lesson builds with no problems", scene.problems.is_empty(), scene.problems)
	var view: Node = scene.get_node_or_null("Heart/Explode")
	check("it has an exploded view with the lesson's words", view is ExplodedView and scene.explore == view and view.part_count() >= 6, view)


func _test_heart_view_control() -> void:
	var scene := _heart()
	var view: Node = scene.get_node("Heart/Explode")
	var sounds: Node = scene.get_node("Sounds")
	check("it opens whole", not view.is_open and scene.controls.view.chosen == "whole", scene.controls.view.chosen)
	sounds.played.clear()
	check("Explode heart opens the view", scene.choose("view", "open") and view.is_open)
	check("opening plays the sound of coming apart", Array(sounds.played).has("apart"), sounds.played)
	_finish(view)
	check("it comes fully apart", is_equal_approx(view.amount, 1.0), view.amount)
	check("Whole closes it", scene.choose("view", "whole") and not view.is_open)
	check("closing plays the sound of coming together", Array(sounds.played).has("together"), sounds.played)
	_finish(view)
	check("and it comes fully together", view.amount == 0.0 and not view.is_processing(), view.amount)


func _test_heart_slots_ride_their_parts() -> void:
	var scene := _heart()
	var view: Node = scene.get_node("Heart/Explode")
	var problems := []
	var before := {}
	var parts_before := _parts_at(view)
	for slot_name in SLOT_PARTS:
		before[slot_name] = scene.get_node("Heart/Tags/" + slot_name).global_position
	scene.choose("view", "open")
	_finish(view)
	var parts_after := _parts_at(view)
	for slot_name in SLOT_PARTS:
		var i := _part_index(view, SLOT_PARTS[slot_name])
		var slot: Node3D = scene.get_node("Heart/Tags/" + slot_name)
		if i < 0:
			problems.append("no part %s for %s" % [SLOT_PARTS[slot_name], slot_name])
			continue
		var part_moved: Vector3 = parts_after[i] - parts_before[i]
		var slot_moved: Vector3 = slot.global_position - before[slot_name]
		if part_moved.length() < 0.01 or slot_moved.distance_to(part_moved) > 1e-4:
			problems.append("%s moved %s, its part %s" % [slot_name, slot_moved, part_moved])
	check("each label slot moves with the part it names, by exactly as much", problems.is_empty(), problems)


func _test_heart_placed_card_stays_on_its_slot() -> void:
	var scene := _heart()
	var view: Node = scene.get_node("Heart/Explode")
	var card: GrabbableObject = scene.get_node("Labels/RightAtrium")
	var slot: SnapZone = scene.get_node("Heart/Tags/RightAtrium")
	_put(card, slot)
	check("the card is in its slot", card.is_installed and card.installed_zone == slot)
	scene.choose("view", "open")
	_finish(view)
	check("opened, the card is still on its slot's snap point", card.global_position.distance_to(slot.snap_transform().origin) < 1e-4 and card.visible, card.global_position.distance_to(slot.snap_transform().origin))
	scene.choose("view", "whole")
	_finish(view)
	check("closed, it still is", card.global_position.distance_to(slot.snap_transform().origin) < 1e-4 and card.is_installed, card.global_position.distance_to(slot.snap_transform().origin))


func _test_heart_names_wait_for_their_labels() -> void:
	var scene := _heart()
	var view: Node = scene.get_node("Heart/Explode")
	check("a part is ? until its label is on", view.name_shown("right_atrium") == "?", view.name_shown("right_atrium"))
	check("a part with no label to place is named from the start", view.name_shown("aorta") == "Aorta", view.name_shown("aorta"))
	_put(scene.get_node("Labels/RightAtrium"), scene.get_node("Heart/Tags/RightAtrium"))
	check("once its label step is done it shows its real name", view.name_shown("right_atrium") == "Right atrium", view.name_shown("right_atrium"))
	check("the others still wait", view.name_shown("left_ventricle") == "?", view.name_shown("left_ventricle"))


## Does every label and every place of the route but the last.
func _trace_until_aorta(scene: Node3D) -> void:
	for node_name in LABELS:
		_put(scene.get_node("Labels/" + node_name), scene.get_node("Heart/Tags/" + node_name))
	for node_name in FLOW.slice(0, 6):
		_put(scene.get_node("BloodDrop"), scene.get_node("Heart/Flow/" + node_name))


func _test_heart_flow_shown_while_open() -> void:
	var scene := _heart()
	var view: Node = scene.get_node("Heart/Explode")
	var loop: Node3D = scene.get_node("Heart/FlowLoop")
	check("before the route is traced the blood isn't shown", not loop.visible)
	scene.choose("view", "open")
	_finish(view)
	check("open, the blood is shown going round", loop.visible)
	scene.choose("view", "whole")
	_finish(view)
	check("closed again, it is hidden: the student hasn't earned it yet", not loop.visible)


func _test_heart_flow_kept_once_earned_while_open() -> void:
	var scene := _heart()
	var view: Node = scene.get_node("Heart/Explode")
	var loop: Node3D = scene.get_node("Heart/FlowLoop")
	_trace_until_aorta(scene)
	scene.choose("view", "open")
	_finish(view)
	_put(scene.get_node("BloodDrop"), scene.get_node("Heart/Flow/Aorta"))
	check("the route is finished while the heart is open", scene.runner.is_done("biology.heart.flow_to_body"))
	scene.choose("view", "whole")
	_finish(view)
	check("closed, the blood keeps going round: the lesson showed it", loop.visible)


func _test_heart_flow_kept_once_earned_before() -> void:
	var scene := _heart()
	var view: Node = scene.get_node("Heart/Explode")
	var loop: Node3D = scene.get_node("Heart/FlowLoop")
	_trace_until_aorta(scene)
	_put(scene.get_node("BloodDrop"), scene.get_node("Heart/Flow/Aorta"))
	check("once the route is traced the blood is shown", loop.visible)
	scene.choose("view", "open")
	_finish(view)
	scene.choose("view", "whole")
	_finish(view)
	check("opening and closing the heart doesn't hide it", loop.visible)


func _test_heart_cards_wait_while_open() -> void:
	var scene := _heart()
	var view: Node = scene.get_node("Heart/Explode")
	_put(scene.get_node("Labels/RightAtrium"), scene.get_node("Heart/Tags/RightAtrium"))
	var waiting := LABELS.slice(1).map(func(node_name) -> Node3D: return scene.get_node("Labels/" + node_name))
	scene.choose("view", "open")
	_finish(view)
	var shown := waiting.filter(func(card) -> bool: return card.visible).map(func(card) -> String: return String(card.name))
	check("open, the cards not placed yet are out of sight", shown.is_empty(), shown)
	check("the placed one stays on the heart", scene.get_node("Labels/RightAtrium").visible)
	scene.choose("view", "whole")
	_finish(view)
	var hidden := waiting.filter(func(card) -> bool: return not card.visible).map(func(card) -> String: return String(card.name))
	check("closed, they are back", hidden.is_empty(), hidden)


func _test_heart_room_dims_while_open() -> void:
	var scene := _heart()
	var view: Node = scene.get_node("Heart/Explode")
	var room: Node = scene.get_node("Room")
	check("the room starts undimmed", room.dim == 0.0, room.dim)
	scene.choose("view", "open")
	_finish(view)
	check("open, the room around the heart is dimmed", room.dim > 0.0, room.dim)
	scene.choose("view", "whole")
	_finish(view)
	check("closed, it isn't", room.dim == 0.0, room.dim)


func _test_heart_rapid_toggles() -> void:
	var scene := _heart()
	var view: Node = scene.get_node("Heart/Explode")
	var start := _parts_at(view)
	for i in 20:
		view.toggle()
		for n in (i % 5) * 3 + 1:
			view._process(1.0 / 60.0)
	view.set_value(0.0)
	_finish(view)
	var now := _parts_at(view)
	var off := []
	for i in start.size():
		if now[i].distance_to(start[i]) > 1e-3:
			off.append("%s is %.4f m off" % [view.part_key(i), now[i].distance_to(start[i])])
	check("after 20 quick presses and a close every part is back in place", off.is_empty() and not view.is_processing(), off)


## Opened again before it finished closing, the view must still remember what
## was showing before the first opening.
func _test_heart_reopened_while_closing() -> void:
	var scene := _heart()
	var view: Node = scene.get_node("Heart/Explode")
	var watched := ["Heart/FlowLoop", "Caption", "Heart/Model/ToLungs", "Heart/Model/FromLungs"]
	var before := watched.map(func(path) -> bool: return scene.get_node(path).visible)
	view.set_value(1.0)
	_finish(view)
	view.set_value(0.0)
	for i in 20:
		view._process(1.0 / 60.0)
	view.set_value(1.0)
	_finish(view)
	view.set_value(0.0)
	_finish(view)
	var after := watched.map(func(path) -> bool: return scene.get_node(path).visible)
	check("opening again part way through closing leaves nothing shown or hidden that shouldn't be", after == before, [before, after])
	view.set_value(1.0, true)
	view.aim_override = [view.part_center(0) + Vector3(0, 0, 2), Vector3(0, 0, -1)]
	check("a view opened at once still follows where the player points", view.is_processing())
	view._process(1.0 / 60.0)
	check("and picks the part pointed at", view.focus == view.part_key(0), view.focus)
	var shown := 0
	var clashes := []
	var labels: Array = view.find_children("*", "Label3D", false, false).filter(func(label) -> bool: return label.visible and label.font_size == 40)
	for i in labels.size():
		shown += 1
		for j in i:
			if labels[i].global_position.distance_to(labels[j].global_position) < view.name_gap * 0.99 and view.focus == "":
				clashes.append("%s / %s" % [labels[i].text, labels[j].text])
	check("names that would sit on top of each other are not both shown", shown > 5 and clashes.is_empty(), [shown, clashes])
	scene.toggle_pause()
	check("the pause panel coming up puts the heart back together", not view.is_open and scene.controls.view.chosen == "whole"
		and scene.get_node("ViewBar").selected == "whole", scene.controls.view.chosen)
	scene.toggle_pause()
	var slot: SnapZone = scene.get_node("Heart/Tags/RightAtrium")
	view.set_value(1.0, true)
	var card: GrabbableObject = scene.get_node("Labels/RightAtrium")
	check("an empty slot is out of sight while the heart is open", not slot.visible)
	card.is_held = true
	card.drop(slot)
	check("and takes nothing while it is out of sight", not card.is_installed and scene.runner.mistakes() == 0)


func _test_heart_budget() -> void:
	var scene := _heart()
	var triangles := 0
	for mesh in scene.get_node("Heart/Model").find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh:
			triangles += mesh.mesh.get_faces().size() / 3
	check("the heart model is within the headset's budget (under 100,000 triangles)", triangles > 500 and triangles < 100000, triangles)


# --- the catalog ------------------------------------------------------------


func _bad(explore) -> PackedStringArray:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/lessons.json"))
	data.lessons[0]["explore"] = explore
	var catalog = LessonCatalog.new()
	catalog.read(data)
	return catalog.errors


func _has(lines: PackedStringArray, part: String) -> bool:
	for line in lines:
		if line.contains(part):
			return true
	return false


func _test_catalog_checks_explore() -> void:
	var good := {"node": "Model/View", "locked": "Not yet.", "parts": {"lid": {"name": "Lid", "about": "Keeps it shut."}}}
	check("a well formed explore entry loads", _bad(good).is_empty(), _bad(good))
	check("a lesson without one loads", _bad({}).is_empty(), _bad({}))
	var listed := good.duplicate(true)
	listed.parts = ["lid"]
	check("parts must map names to words", _has(_bad(listed), "explore.parts: must map part names"), _bad(listed))
	var nameless := good.duplicate(true)
	nameless.parts.lid.erase("name")
	check("a part needs a name", _has(_bad(nameless), "explore.parts.lid.name: must be text"), _bad(nameless))
	var odd := good.duplicate(true)
	odd.parts.lid = "Lid"
	check("a part must be an object", _has(_bad(odd), "explore.parts.lid: must be an object"), _bad(odd))
	var nowhere := good.duplicate(true)
	nowhere.erase("node")
	check("it needs a node", _has(_bad(nowhere), "explore.node: must be a node path"), _bad(nowhere))
	check("explore must be an object", _has(_bad(["lid"]), "explore: must be an object"), _bad(["lid"]))
