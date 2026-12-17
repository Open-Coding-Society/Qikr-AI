extends "res://tests/suite.gd"
## Beads that travel a route (scripts/core/path_flow.gd), and the blood that
## keeps going round the heart once the student has traced it.
##
##   godot --headless --script res://tests/run_flow_tests.gd

const PathFlow := preload("res://scripts/core/path_flow.gd")
const Pulse := preload("res://scripts/core/pulse.gd")
const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")
const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")
const SnapZone := preload("res://scripts/core/snap_zone.gd")

const HEART := "res://lessons/biology/heart/heart.tscn"
const LABELS := ["RightAtrium", "RightVentricle", "LeftAtrium", "LeftVentricle", "Tricuspid", "Mitral"]
const FLOW := ["VenaCava", "RightAtrium", "RightVentricle", "Lungs", "LeftAtrium", "LeftVentricle", "Aorta"]
## An L: one meter along x, then one meter up.
const CORNER := [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0)]

var made: Array[Node] = []


func tests() -> Array:
	return [_test_route, _test_beads_spread_and_move, _test_color_changes_at_a_place, _test_ends_shrink,
		_test_pace, _test_surges_with_a_beat, _test_rests_while_hidden, _test_route_from_places,
		_test_empty_route_is_harmless, _test_heart_loop_waits_for_the_route, _test_heart_loop_follows_the_blood]


func before_each() -> void:
	for node in made:
		if is_instance_valid(node):
			node.free()
	made.clear()


func after_all() -> void:
	before_each()


func _flow(setup := Callable(), points := CORNER) -> Node3D:
	var flow := PathFlow.new()
	flow.change_at = -1
	if setup.is_valid():
		setup.call(flow)
	root.add_child(flow)
	made.append(flow)
	flow.set_process(false)
	flow.set_points(PackedVector3Array(points))
	return flow


func _test_route() -> void:
	var flow := _flow()
	check("the route is about as long as its legs", flow.length > 1.85 and flow.length < 2.05, flow.length)
	check("it starts at the first place", flow.position_at(0.0).distance_to(CORNER[0]) < 0.01, flow.position_at(0.0))
	check("...and ends at the last", flow.position_at(flow.length - 0.001).distance_to(CORNER[2]) < 0.01)
	var closest := 9.0
	for i in 200:
		closest = minf(closest, flow.position_at(flow.length * i / 200.0).distance_to(CORNER[1]))
	check("it goes through the place in the middle", closest < 0.02, closest)
	check("past the end it starts again", flow.position_at(flow.length + 0.3).distance_to(flow.position_at(0.3)) < 0.001)


func _test_beads_spread_and_move() -> void:
	var flow := _flow(func(node) -> void: node.count = 6)
	var beads := flow.get_children()
	check("it makes the beads it was asked for", beads.size() == 6, beads.size())
	var spots := {}
	for bead in beads:
		spots[bead.position.snappedf(0.01)] = true
	check("they are spread along the route, not stacked", spots.size() == 6, spots.size())
	var before: Vector3 = beads[1].position
	flow._process(0.5)
	check("they move as time passes", beads[1].position.distance_to(before) > 0.05, beads[1].position.distance_to(before))
	check("at the set speed", is_equal_approx(flow._travelled, flow.speed * 0.5), flow._travelled)
	flow.set_points(PackedVector3Array(CORNER))
	check("setting the route again doesn't double the beads", flow.get_child_count() == 6, flow.get_child_count())


func _test_color_changes_at_a_place() -> void:
	var flow := _flow(func(node) -> void: node.change_at = 1)
	check("before the place the beads are the first color", flow.color_at(0.5) == flow.color)
	check("from the place on they are the second", flow.color_at(1.5) == flow.color_after)
	check("a new lap starts in the first color again", flow.color_at(flow.length + 0.2) == flow.color)
	var first := 0
	var second := 0
	for bead in flow.get_children():
		if bead.material_override.albedo_color == flow.color:
			first += 1
		elif bead.material_override.albedo_color == flow.color_after:
			second += 1
	check("the beads on the route show both colors", first > 0 and second > 0 and first + second == flow.count, [first, second])
	var plain := _flow()
	check("with no place set they never change", plain.color_at(1.9) == plain.color)


func _test_ends_shrink() -> void:
	var flow := _flow()
	check("a bead starts from nothing", flow.size_at(0.0) == 0.0)
	check("is full size along the way", flow.size_at(flow.length * 0.5) == 1.0)
	check("and shrinks away at the end, so none pops in or out", flow.size_at(flow.length - 0.001) < 0.05)


func _test_pace() -> void:
	var flow := _flow()
	var usual: float = flow.speed_now()
	flow.pace = 2.0
	check("pace speeds the flow up", is_equal_approx(flow.speed_now(), usual * 2.0), flow.speed_now())
	flow.pace = 0.0
	flow._process(1.0)
	check("at pace 0 nothing moves", flow._travelled == 0.0, flow._travelled)


func _test_surges_with_a_beat() -> void:
	var pulse := Pulse.new()
	pulse.name = "Beater"
	pulse.period = 1.0
	root.add_child(pulse)
	made.append(pulse)
	pulse.set_process(false)
	var flow := _flow(func(node) -> void: node.beat_with = NodePath("../Beater"))
	var resting: float = flow.speed_now()
	pulse._process(0.01)
	var pushed: float = flow.speed_now()
	check("a beat pushes the beads faster", pushed > resting * 3.0, [resting, pushed])
	check("between beats they still drift", resting > 0.0, resting)
	var moved := 0.0
	for i in 100:
		flow._process(0.01)
	moved = flow._travelled
	check("over a beat a second the average is about the set speed", absf(moved - flow.speed) < flow.speed * 0.2, moved)
	var steady := _flow()
	check("with nothing to beat with, the flow is steady", is_equal_approx(steady.speed_now(), steady.speed))


func _test_rests_while_hidden() -> void:
	var flow := _flow()
	flow.visible = false
	check("a hidden flow does no work", not flow.is_processing())
	flow.visible = true
	check("a shown one runs", flow.is_processing())


func _test_route_from_places() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	made.append(holder)
	for i in CORNER.size():
		var place := Node3D.new()
		place.name = "P%d" % i
		place.position = CORNER[i] + Vector3(5, 0, 0)
		holder.add_child(place)
	var flow := PathFlow.new()
	flow.position = Vector3(5, 0, 0)
	var places: Array[NodePath] = [NodePath("../P0"), NodePath("../P1"), NodePath("../P2"), NodePath("../Missing")]
	flow.route = places
	holder.add_child(flow)
	check("the route is read from the places' positions", flow.length > 1.85 and flow.length < 2.05, flow.length)
	check("...in the flow's own space", flow.position_at(0.0).distance_to(CORNER[0]) < 0.01, flow.position_at(0.0))


func _test_empty_route_is_harmless() -> void:
	var flow := _flow(Callable(), [])
	check("no route means no beads", flow.get_child_count() == 0)
	check("...and no work", not flow.is_processing() and flow.position_at(1.0) == Vector3.ZERO)
	var one := _flow(Callable(), [Vector3.ONE])
	check("one place isn't a route either", one.length == 0.0 and one.get_child_count() == 0)


func _heart() -> Node3D:
	var scene: Node3D = load(HEART).instantiate()
	scene.catalog = LessonCatalog.load_from()
	scene.menu_scene = ""
	scene.finish_delay = 0.0
	root.add_child(scene)
	made.append(scene)
	return scene


func _put(object: GrabbableObject, zone: SnapZone) -> void:
	object.grab()
	object.global_position = zone.snap_transform().origin
	object.drop(zone)


## The stretches of blood that make up the heart's flow loop.
func _stretches(loop: Node) -> Array:
	return loop.get_children().filter(func(node) -> bool: return node is PathFlow) if loop else []


func _test_heart_loop_waits_for_the_route() -> void:
	var scene := _heart()
	var loop: Node3D = scene.get_node_or_null("Heart/FlowLoop")
	var stretches := _stretches(loop)
	check("the heart has a flow loop, made of stretches of blood", loop != null and stretches.size() >= 6, stretches.size())
	if stretches.is_empty():
		return
	var running := func() -> bool: return stretches.all(func(flow) -> bool: return flow.is_processing())
	var resting := func() -> bool: return stretches.all(func(flow) -> bool: return not flow.is_processing())
	check("it is hidden while the student still has to find the route", not loop.visible and resting.call())
	for node_name in LABELS:
		_put(scene.get_node("Labels/" + node_name), scene.get_node("Heart/Tags/" + node_name))
	for node_name in FLOW.slice(0, 6):
		_put(scene.get_node("BloodDrop"), scene.get_node("Heart/Flow/" + node_name))
	check("...right up to the last place", not loop.visible)
	_put(scene.get_node("BloodDrop"), scene.get_node("Heart/Flow/Aorta"))
	check("once the route is traced, the blood keeps going round by itself", loop.visible and running.call())
	_put(scene.get_node("NewValve"), scene.get_node("Heart/Seats/Mitral"))
	check("and it stays after the valve is fixed", loop.visible)


## How near a stretch of the given color passes a place: [meters, stretch name].
func _nearest(stretches: Array, at: Vector3, red: bool) -> Array:
	var best := [INF, ""]
	for flow in stretches:
		if (flow.color.r > flow.color.b) != red:
			continue
		for n in 400:
			var gap: float = flow.to_global(flow.position_at(flow.length * n / 400.0)).distance_to(at)
			if gap < best[0]:
				best = [gap, String(flow.name)]
	return best


func _test_heart_loop_follows_the_blood() -> void:
	var scene := _heart()
	var loop: Node3D = scene.get_node("Heart/FlowLoop")
	var stretches := _stretches(loop)
	var problems := []
	# A place's ring sits a little in front of the space it marks, so the
	# blood, which runs down the middle of each space, passes within reach.
	for i in FLOW.size():
		var at: Vector3 = scene.get_node("Heart/Flow/" + FLOW[i]).global_position
		var wants_red := i >= 4
		var right: Array = _nearest(stretches, at, wants_red)
		var wrong: Array = _nearest(stretches, at, not wants_red)
		if FLOW[i] == "Lungs":
			# Blue goes into the lungs and red comes out: either color is right.
			wrong = [INF, ""]
			var red: Array = _nearest(stretches, at, true)
			right = right if right[0] <= red[0] else red
		if right[0] > 0.25:
			problems.append("%s missed by %.2f m" % [FLOW[i], right[0]])
		elif wrong[0] < right[0]:
			problems.append("%s is nearer %s, the wrong color (%.2f m against %.2f m)" % [FLOW[i], wrong[1], wrong[0], right[0]])
	check("the loop passes every place the student traced, blue to the lungs and red after", problems.is_empty(), problems)
	var colors := []
	for flow in stretches:
		var right_side: bool = String(flow.name).begins_with("FromBody") or String(flow.name) in ["RightFill", "ToLungs", "ToLungsRight"]
		var is_blue: bool = flow.color.b > flow.color.r and flow.color_after == flow.color
		var is_red: bool = flow.color.r > flow.color.b * 2.0 and flow.color_after == flow.color
		if (right_side and not is_blue) or (not right_side and not is_red):
			colors.append(String(flow.name))
	check("blue is blue on the right side and red is red on the left", colors.is_empty(), colors)
	var timing := []
	var cycle := scene.get_node("Heart/Cycle")
	for flow in stretches:
		var flow_name := String(flow.name)
		var wants := "coronary" if flow_name.begins_with("Coronary") else "filling" if flow_name.ends_with("Fill") else "ejection" if flow_name.begins_with("To") else "return"
		if flow.get_node_or_null(flow.follow) != cycle or flow.track != wants or not cycle.has_track(wants):
			timing.append("%s follows %s on %s" % [flow_name, flow.follow, flow.track])
	check("each stretch is pushed along by the heart's beat, on the track for its valve", timing.is_empty(), timing)
	var lap := 0.0
	for flow_name in ["FromBody", "RightFill", "ToLungs", "FromLungs", "LeftFill", "ToBody"]:
		var flow: Node = loop.get_node_or_null(flow_name)
		lap += flow.length / flow.speed if flow else 0.0
	check("one trip round takes a few seconds, slow enough to follow", lap > 4.0 and lap < 20.0, lap)
	var beads := 0
	for flow in stretches:
		beads += flow.get_child_count()
	check("few enough beads to stay cheap in the headset", beads <= 40, beads)
