extends SceneTree
## Builds lessons/biology/heart/heart.tscn: the heart lesson's scene, with
## the modeled heart (or a stand-in made of simple shapes when the .glb is
## missing).
##
##   godot --headless --script res://tools/make_heart_scene.gd
##
## The heart is lessons/biology/heart/heart.glb, a model made for this lesson
## (see docs/CREDITS.md). Everything under Heart/Model is only for looks; the
## zones, labels and panels around it are built here. Where each zone goes is
## read from the model's own markers (its `snap_*` and `flow_*` nodes), so a
## new version of the model with the same node names needs only a re-run of
## this tool.
##
## Without the .glb the tool builds a stand-in heart from simple shapes, at
## the positions written below.
## Positions are in meters. The heart is drawn about eight times real size
## and seen from the front, so the heart's right side is on the viewer's left.

const OUT := "res://lessons/biology/heart/heart.tscn"

const LessonScene := preload("res://scripts/core/lesson_scene.gd")
const SnapZone := preload("res://scripts/core/snap_zone.gd")
const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")
const Pulse := preload("res://scripts/core/pulse.gd")
const ModelView := preload("res://scripts/core/model_view.gd")
const Sounds := preload("res://scripts/core/sounds.gd")
const PathFlow := preload("res://scripts/core/path_flow.gd")
const Tempo := preload("res://scripts/core/tempo.gd")
const ChoiceBar := preload("res://scripts/ui/choice_bar.gd")
const QuizPanel := preload("res://scripts/ui/quiz_panel.gd")
const PausePanel := preload("res://scripts/ui/pause_panel.gd")
const TutorPanel := preload("res://scripts/ui/tutor_panel.gd")
const SuccessScreen := preload("res://scripts/ui/success_screen.gd")
const NameTag := preload("res://scripts/ui/name_tag.gd")
const TagSlot := preload("res://scripts/ui/tag_slot.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")

# The lesson's own colors: blue for blood low in oxygen, red for blood rich in it.
const BLUE := Color("#3B6FD4")
const BLUE_DARK := Color("#2A4E9C")
const RED := Color("#D8434A")
const RED_DARK := Color("#A32D36")
const MUSCLE := Color("#8E2F3A")
const MUSCLE_DARK := Color("#6E222C")
const VALVE := Color("#F2E3C6")
const PLATE := Color("#F4F6FB")
const INK := Color("#141821")
const STEEL := Color("#C9D2E0")
const GUIDE := Color("#0A84FF")
const LUNG := Color("#E9A9B0")

## The modeled heart. It is real size (about 14 cm tall); MODEL_SCALE makes
## it about 1.2 m tall, big enough to walk around and reach into.
const MODEL := "res://lessons/biology/heart/heart.glb"
const MODEL_SCALE := 8.5

## Where the heart's center is in the room.
var HEART_AT := Vector3(0, 1.12, -1.0)

# The middle of each part, in the heart's own space (meters). These are the
# stand-in heart's; with the model they are read from its markers.
var RIGHT_ATRIUM := Vector3(-0.21, 0.19, 0.0)
var RIGHT_VENTRICLE := Vector3(-0.15, -0.19, 0.02)
var LEFT_ATRIUM := Vector3(0.2, 0.21, -0.01)
var LEFT_VENTRICLE := Vector3(0.17, -0.2, 0.0)
var TRICUSPID := Vector3(-0.19, 0.01, 0.03)
var MITRAL := Vector3(0.19, 0.02, 0.02)
var PULMONARY_VALVE := Vector3(-0.05, 0.08, 0.1)
var AORTIC_VALVE := Vector3(0.06, 0.1, 0.03)
var VENA_CAVA_TOP := Vector3(-0.27, 0.52, -0.02)
var PULMONARY_TOP := Vector3(-0.04, 0.42, 0.12)
var AORTA_TOP := Vector3(0.09, 0.6, 0.0)
## A stand-in for the lungs, where the blood picks up oxygen.
var LUNGS := Vector3(0.6, 0.6, -0.02)

var _scene: Node3D
## The modeled heart, when there is one.
var _real: Node3D = null
## With the model: where each label's line ends, where each of the blood
## drop's places is, and where each label slot floats.
var _anchors := {}
var _flow_spots := {}
var _tag_spots := {}
## Meshes every name card and slot share, so the scene file holds each once.
var _shared_meshes := {}


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	_scene = Node3D.new()
	_scene.name = "HeartLesson"
	_scene.set_script(LessonScene)
	_scene.lesson_id = "biology.heart"
	# Seconds from the last step to the success screen, and how far in front
	# of a headset player it comes up (meters).
	_scene.finish_delay = 3.0
	_scene.success_distance = 1.4
	# Seconds from the fixed valve to the first question.
	_scene.question_delay = 2.0

	var room: Node3D = load("res://scenes/room.tscn").instantiate()
	room.focus = HEART_AT + Vector3(0.42, -0.05, 0.0)
	room.distance = 2.9
	room.pitch_degrees = 4.0
	_add(_scene, room)

	if ResourceLoader.exists(MODEL):
		_read_model()
	var heart := _node(_scene, "Heart", HEART_AT)
	_model(heart)
	_tags(heart)
	_flow(heart)
	_seats(heart)
	_leak(heart)
	_beats(heart)
	_labels()
	_loose_objects()
	_panels()
	_sounds()
	_flow_loop(heart)
	_pace(heart)
	_quiz()

	var packed := PackedScene.new()
	var result := packed.pack(_scene)
	if result == OK:
		DirAccess.make_dir_recursive_absolute(OUT.get_base_dir())
		result = ResourceSaver.save(packed, OUT)
	print("%s: %s" % [OUT, error_string(result)])
	_scene.free()
	quit(0 if result == OK else 1)


# ------------------------------------------------------------------ helpers

## Adds a node and makes the scene own it, so it is saved.
func _add(parent: Node, node: Node) -> Node:
	parent.add_child(node)
	node.owner = _scene
	return node


func _node(parent: Node, node_name: String, at := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = at
	return _add(parent, node)


func _material(color: Color, roughness := 0.55, unshaded := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _mesh(parent: Node, node_name: String, mesh: Mesh, at: Vector3, color: Color, scale := Vector3.ONE, unshaded := false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = at
	instance.scale = scale
	instance.material_override = _material(color, 0.55, unshaded)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(parent, instance)
	return instance


func _ball(radius := 0.5, segments := 28) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = segments / 2
	return mesh


func _tube(radius: float, length: float, segments := 20) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


func _slab(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


## A tube from one point to another.
func _pipe(parent: Node, node_name: String, from: Vector3, to: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var pipe := _mesh(parent, node_name, _tube(radius, from.distance_to(to)), (from + to) / 2.0, color)
	pipe.basis = _basis_along(to - from)
	return pipe


## A basis whose up axis points along `direction`.
func _basis_along(direction: Vector3) -> Basis:
	var y := direction.normalized()
	var x := y.cross(Vector3.FORWARD)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


func _shape(parent: Node, size: Vector3, at := Vector3.ZERO) -> void:
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	_add(parent, shape)


func _text(parent: Node, node_name: String, words: String, at: Vector3, size := 40, color := INK) -> Label3D:
	var label := Label3D.new()
	label.name = node_name
	label.text = words
	label.position = at
	label.font_size = size
	label.pixel_size = 0.0009
	label.modulate = color
	label.outline_size = 0
	label.double_sided = true
	_add(parent, label)
	return label


func _zone(parent: Node, node_name: String, at: Vector3, size: Vector3) -> Area3D:
	var zone := Area3D.new()
	zone.name = node_name
	zone.position = at
	zone.set_script(SnapZone)
	_add(parent, zone)
	_shape(zone, size)
	return zone


## A glow to show while the zone is the next thing to do.
func _glow(zone: Node, mesh: Mesh, at := Vector3.ZERO) -> void:
	var glow := _mesh(zone, "Highlight", mesh, at, Color(0.04, 0.52, 1.0, 0.4), Vector3.ONE, true)
	glow.visible = false


# -------------------------------------------------------------------- heart

## Loads the modeled heart and reads where its parts are from its markers.
func _read_model() -> void:
	_real = (load(MODEL) as PackedScene).instantiate()
	HEART_AT = Vector3(0, 1.25, -1.0)
	RIGHT_ATRIUM = _marker("flow_right_atrium")
	RIGHT_VENTRICLE = _marker("flow_right_ventricle")
	LEFT_ATRIUM = _marker("flow_left_atrium")
	LEFT_VENTRICLE = _marker("flow_left_ventricle")
	TRICUSPID = _marker("snap_valve_tricuspid")
	MITRAL = _marker("snap_valve_mitral")
	PULMONARY_VALVE = _marker("snap_valve_pulmonary")
	AORTIC_VALVE = _marker("snap_valve_aortic")
	VENA_CAVA_TOP = _marker("flow_vena_cava")
	PULMONARY_TOP = _marker("flow_pulmonary_artery")
	AORTA_TOP = _marker("flow_aorta")
	LUNGS = Vector3(0.66, 0.52, -0.05)
	_anchors = {
		"RightAtrium": _marker("snap_right_atrium"),
		"RightVentricle": _marker("snap_right_ventricle"),
		"LeftAtrium": _marker("snap_left_atrium"),
		"LeftVentricle": _marker("snap_left_ventricle"),
		"Tricuspid": TRICUSPID,
		"Mitral": MITRAL,
	}
	# The drop's places are a little in front of the middle of each space, so
	# their rings show; for a vessel, in front of its wall.
	_flow_spots = {
		"VenaCava": VENA_CAVA_TOP + Vector3(0, 0.07, 0.17),
		"RightAtrium": RIGHT_ATRIUM + Vector3(0, 0, 0.08),
		"RightVentricle": RIGHT_VENTRICLE + Vector3(0, 0, 0.08),
		"Lungs": LUNGS + Vector3(0, 0, 0.12),
		"LeftAtrium": LEFT_ATRIUM + Vector3(0, 0, 0.1),
		"LeftVentricle": LEFT_VENTRICLE + Vector3(0, 0, 0.1),
		"Aorta": AORTA_TOP + Vector3(0, 0.1, 0.2),
	}
	_tag_spots = {
		"RightAtrium": Vector3(-0.72, 0.3, 0.2), "Tricuspid": Vector3(-0.76, 0.05, 0.2), "RightVentricle": Vector3(-0.7, -0.22, 0.2),
		"LeftAtrium": Vector3(0.74, 0.22, 0.2), "Mitral": Vector3(0.78, -0.02, 0.2), "LeftVentricle": Vector3(0.72, -0.26, 0.2),
	}


## Where one of the model's markers is, in the heart's own space.
func _marker(marker_name: String) -> Vector3:
	var node := _real.find_child(marker_name, true, false) as Node3D
	if node == null:
		push_error("heart.glb has no node named %s" % marker_name)
		return Vector3.ZERO
	var placed := Transform3D()
	var at: Node = node
	while at != null and at != _real:
		placed = (at as Node3D).transform * placed
		at = at.get_parent()
	return placed.origin * MODEL_SCALE


## Puts the modeled heart in the scene, opened up: the front of the wall is
## hidden, so the four chambers and the valves show.
func _real_model(heart: Node3D) -> void:
	var model := _node(heart, "Model")
	model.set_script(ModelView)
	model.hide_nodes = PackedStringArray(["heart_shell_front"])
	# The model stays an instance of its file: only this one node is saved in
	# the scene, and a new heart.glb is picked up as it is.
	_real.name = "Body"
	_real.scale = Vector3.ONE * MODEL_SCALE
	_add(model, _real)
	# The lungs aren't part of a heart model: a soft shape stands in for
	# them, joined to the pulmonary artery (blue) and the pulmonary veins (red).
	_mesh(model, "Lung", _ball(), LUNGS, LUNG, Vector3(0.24, 0.34, 0.18))
	var lung_name := _text(model, "LungName", "Lungs", LUNGS + Vector3(0, 0.22, 0), 38, PLATE)
	lung_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lung_name.outline_size = 10
	lung_name.outline_modulate = INK
	var veins := _marker("flow_pulmonary_veins")
	_pipe(model, "ToLungs", PULMONARY_TOP + Vector3(0.3, 0.02, -0.14), LUNGS + Vector3(-0.07, 0.02, 0.0), 0.04, BLUE)
	_pipe(model, "FromLungs", LUNGS + Vector3(-0.05, -0.1, -0.04), veins + Vector3(0.12, 0.0, 0.0), 0.035, RED)


func _model(heart: Node3D) -> void:
	if _real:
		_real_model(heart)
		return
	var model := _node(heart, "Model")
	# The muscle behind the chambers: from the front the heart is open, from
	# behind it is whole.
	_mesh(model, "Wall", _ball(), Vector3(0.01, -0.03, -0.1), MUSCLE, Vector3(0.9, 1.02, 0.34))
	_mesh(model, "Apex", _ball(), Vector3(0.1, -0.44, -0.08), MUSCLE_DARK, Vector3(0.42, 0.36, 0.3))
	_mesh(model, "Septum", _slab(Vector3(0.035, 0.6, 0.2)), Vector3(0.015, -0.15, -0.01), MUSCLE_DARK).rotation_degrees.z = -7.0
	_mesh(model, "RightAtrium", _ball(), RIGHT_ATRIUM, BLUE, Vector3(0.31, 0.3, 0.24))
	_mesh(model, "RightVentricle", _ball(), RIGHT_VENTRICLE, BLUE_DARK, Vector3(0.3, 0.44, 0.24))
	_mesh(model, "LeftAtrium", _ball(), LEFT_ATRIUM, RED, Vector3(0.3, 0.28, 0.24))
	_mesh(model, "LeftVentricle", _ball(), LEFT_VENTRICLE, RED_DARK, Vector3(0.3, 0.47, 0.25))
	# The thick wall of the left ventricle, the strongest pump.
	_mesh(model, "LeftWall", _ball(), LEFT_VENTRICLE + Vector3(0.05, -0.02, -0.06), MUSCLE_DARK, Vector3(0.44, 0.6, 0.26))
	_pipe(model, "VenaCava", RIGHT_ATRIUM + Vector3(-0.04, 0.08, -0.02), VENA_CAVA_TOP, 0.06, BLUE)
	_pipe(model, "VenaCavaLower", RIGHT_ATRIUM + Vector3(-0.07, -0.08, -0.06), Vector3(-0.3, -0.5, -0.1), 0.055, BLUE)
	# The way out of each ventricle, up to its valve.
	_pipe(model, "RightOutflow", RIGHT_VENTRICLE + Vector3(0.04, 0.12, 0.06), PULMONARY_VALVE, 0.06, BLUE_DARK)
	_pipe(model, "LeftOutflow", LEFT_VENTRICLE + Vector3(-0.06, 0.12, 0.02), AORTIC_VALVE, 0.065, RED_DARK)
	# The pulmonary artery forks under the arch of the aorta. Its left branch
	# runs out to the lungs.
	_pipe(model, "PulmonaryArtery", PULMONARY_VALVE, PULMONARY_TOP, 0.065, BLUE)
	_pipe(model, "PulmonaryArteryLeft", PULMONARY_TOP, LUNGS + Vector3(-0.08, -0.04, 0.06), 0.05, BLUE)
	_pipe(model, "PulmonaryArteryRight", PULMONARY_TOP, PULMONARY_TOP + Vector3(-0.2, 0.04, -0.16), 0.05, BLUE)
	_mesh(model, "PulmonaryJoint", _ball(0.5, 16), PULMONARY_TOP, BLUE, Vector3.ONE * 0.13)
	_mesh(model, "Lung", _ball(), LUNGS, LUNG, Vector3(0.24, 0.34, 0.18))
	var lung_name := _text(model, "LungName", "Lungs", LUNGS + Vector3(0, 0.22, 0), 38, PLATE)
	lung_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lung_name.outline_size = 10
	lung_name.outline_modulate = INK
	_pipe(model, "Aorta", AORTIC_VALVE, AORTA_TOP, 0.075, RED)
	_mesh(model, "AortaBend", _ball(0.5, 16), AORTA_TOP, RED, Vector3.ONE * 0.15)
	_pipe(model, "AortaArch", AORTA_TOP, AORTA_TOP + Vector3(0.24, -0.04, -0.14), 0.072, RED)
	_pipe(model, "AortaDown", AORTA_TOP + Vector3(0.24, -0.04, -0.14), Vector3(0.36, -0.3, -0.22), 0.065, RED)
	_mesh(model, "AortaKnee", _ball(0.5, 16), AORTA_TOP + Vector3(0.24, -0.04, -0.14), RED, Vector3.ONE * 0.144)
	_pipe(model, "PulmonaryVeinUpper", LEFT_ATRIUM + Vector3(0.08, 0.05, -0.04), LUNGS + Vector3(-0.06, -0.1, -0.04), 0.035, RED)
	_pipe(model, "PulmonaryVeinLower", LEFT_ATRIUM + Vector3(0.08, -0.04, -0.04), LUNGS + Vector3(-0.02, -0.16, -0.04), 0.035, RED)
	# The valves: pale one-way doors between chambers and into the vessels.
	_valve(model, "ValveTricuspid", TRICUSPID, Vector3.UP, 0.09)
	_valve(model, "ValveMitral", MITRAL, Vector3.UP, 0.09)
	_valve(model, "ValvePulmonary", PULMONARY_VALVE, PULMONARY_TOP - PULMONARY_VALVE, 0.07)
	_valve(model, "ValveAortic", AORTIC_VALVE, AORTA_TOP - AORTIC_VALVE, 0.08)


func _valve(model: Node, node_name: String, at: Vector3, facing: Vector3, radius: float) -> void:
	var disc := _mesh(model, node_name, _tube(radius, 0.022, 24), at, VALVE)
	disc.basis = _basis_along(facing)


## The label slots around the heart, each with a line to the part it names.
func _tags(heart: Node3D) -> void:
	var tags := _node(heart, "Tags")
	if _real:
		for node_name in _tag_spots:
			_tag(tags, node_name, _tag_spots[node_name], _anchors[node_name])
		return
	var plane := 0.2
	_tag(tags, "RightAtrium", Vector3(-0.68, 0.34, plane), RIGHT_ATRIUM + Vector3(-0.05, 0.03, 0.11))
	_tag(tags, "Tricuspid", Vector3(-0.72, 0.06, plane), TRICUSPID + Vector3(-0.03, 0.0, 0.06))
	_tag(tags, "RightVentricle", Vector3(-0.66, -0.24, plane), RIGHT_VENTRICLE + Vector3(-0.04, -0.03, 0.11))
	_tag(tags, "LeftAtrium", Vector3(0.7, 0.36, plane), LEFT_ATRIUM + Vector3(0.05, 0.03, 0.11))
	_tag(tags, "Mitral", Vector3(0.74, 0.07, plane), MITRAL + Vector3(0.03, 0.0, 0.06))
	_tag(tags, "LeftVentricle", Vector3(0.68, -0.25, plane), LEFT_VENTRICLE + Vector3(0.04, -0.03, 0.12))


func _tag(tags: Node, node_name: String, at: Vector3, points_at: Vector3) -> void:
	var size := UiTheme.TAG_SIZE
	var zone := _zone(tags, node_name, at, Vector3(size.x + 0.04, 0.14, 0.2))
	# The glow for a guided step: a soft card shape behind the slot.
	var glow := _tag_piece(zone, "Highlight", _rounded("glow", size + Vector3(0.03, 0.03, -0.01), UiTheme.TAG_RADIUS + 0.015), UiTheme.ACCENT_SOFT)
	glow.position = Vector3(0, 0, -0.012)
	glow.visible = false
	var look := _node(zone, "Look")
	look.set_script(TagSlot)
	# A dark plate in a soft light frame, the shape of a card, so the empty
	# slot shows against any real room, light or dark.
	var frame := Vector3(UiTheme.TAG_EDGE_WIDTH * 2.0, UiTheme.TAG_EDGE_WIDTH * 2.0, -0.008)
	_tag_piece(look, "Frame", _rounded("frame", size + frame, UiTheme.TAG_RADIUS + UiTheme.TAG_EDGE_WIDTH), UiTheme.TAG_SLOT_EDGE).position = Vector3(0, 0, -0.011)
	_tag_piece(look, "Slot", _rounded("slot", Vector3(size.x, size.y, 0.004), UiTheme.TAG_RADIUS), UiTheme.TAG_SLOT).position = Vector3(0, 0, -0.009)
	# A thin line from the slot's inner edge to a dot on the part.
	var edge := Vector3(-signf(at.x) * size.x / 2.0, 0, 0)
	var line := _pipe(look, "Line", edge, points_at - at, UiTheme.TAG_LINE_RADIUS, UiTheme.TAG_LINE)
	line.material_override = UiTheme.tag_material(UiTheme.TAG_LINE)
	var dot := _mesh(look, "Dot", _ball(UiTheme.TAG_DOT_SIZE / 2.0, 12), points_at - at, UiTheme.TAG_DOT)
	dot.material_override = UiTheme.tag_material(UiTheme.TAG_DOT)


## Where the drop of blood goes, in order. Each is in the middle of a space.
func _flow(heart: Node3D) -> void:
	var flow := _node(heart, "Flow")
	var forward := Vector3(0, 0, 0.17)
	var spots := {
		"VenaCava": VENA_CAVA_TOP + Vector3(0, 0.04, 0.05),
		"RightAtrium": RIGHT_ATRIUM + forward,
		"RightVentricle": RIGHT_VENTRICLE + forward,
		"Lungs": LUNGS + Vector3(0, 0, 0.12),
		"LeftAtrium": LEFT_ATRIUM + forward,
		"LeftVentricle": LEFT_VENTRICLE + forward,
		"Aorta": AORTA_TOP + Vector3(0.0, 0.06, 0.09),
	}
	if _real:
		spots = _flow_spots
	for node_name in spots:
		var zone := _zone(flow, node_name, spots[node_name], Vector3(0.17, 0.17, 0.2))
		# A ring shows there is a place here, without saying it is next. The
		# lesson shows the rings once the blood drop's turn comes.
		var ring := TorusMesh.new()
		ring.inner_radius = 0.042
		ring.outer_radius = 0.052
		ring.rings = 20
		ring.ring_segments = 6
		_mesh(zone, "Marker", ring, Vector3.ZERO, GUIDE, Vector3.ONE, true).rotation_degrees.x = 90.0
		_glow(zone, _ball(0.06, 16))


## The four valves, as places a replacement valve could go.
func _seats(heart: Node3D) -> void:
	var seats := _node(heart, "Seats")
	# Each seat is in front of its valve and pushed a little away from its
	# neighbors, so a near miss can't land on the wrong one.
	var spots := {
		"Tricuspid": [Vector3(-0.24, 0.01, 0.12), TRICUSPID],
		"Mitral": [Vector3(0.24, 0.02, 0.11), MITRAL],
		"Pulmonary": [Vector3(-0.05, 0.14, 0.2), PULMONARY_VALVE],
		"Aortic": [Vector3(0.07, 0.2, 0.06), AORTIC_VALVE],
	}
	if _real:
		# The model's valves are well apart: each seat is just in front of its valve.
		for node_name in spots:
			spots[node_name][0] = spots[node_name][1] + Vector3(0, 0, 0.09)
	for node_name in spots:
		var zone := _zone(seats, node_name, spots[node_name][0], Vector3(0.11, 0.1, 0.12))
		# The new valve ends up on the valve itself, not out at the seat.
		var snap := Marker3D.new()
		snap.name = "SnapPoint"
		snap.position = spots[node_name][1] - spots[node_name][0] + Vector3(0, 0.014, 0)
		_add(zone, snap)
		# All four glow alike when a valve has to be chosen.
		var ring := TorusMesh.new()
		ring.inner_radius = 0.05
		ring.outer_radius = 0.06
		ring.rings = 24
		ring.ring_segments = 8
		_glow(zone, ring)
		zone.get_node("Highlight").rotation_degrees.x = 90.0


## Blood slipping back up through the mitral valve. Hidden until the lesson
## reaches it.
func _leak(heart: Node3D) -> void:
	var leak := _node(heart, "Leak", MITRAL + Vector3(0, 0.0, 0.12))
	leak.visible = false
	for i in 3:
		var arrow := CylinderMesh.new()
		arrow.top_radius = 0.0
		arrow.bottom_radius = 0.028
		arrow.height = 0.07
		arrow.radial_segments = 12
		arrow.rings = 1
		_mesh(leak, "Arrow%d" % (i + 1), arrow, Vector3((i - 1) * 0.055, 0.05 + absf(i - 1) * -0.015, 0), Color("#FFD166"), Vector3.ONE, true)
	var beat: Node = Node.new()
	beat.name = "Beat"
	beat.set_script(Pulse)
	var arrows: Array[NodePath] = [NodePath("../Arrow1"), NodePath("../Arrow2"), NodePath("../Arrow3")]
	beat.targets = arrows
	beat.amount = 1.25
	# Blood leaks back only while the ventricle squeezes: same timing as
	# Heart/BeatVentricles.
	beat.period = 1.0
	beat.beat_time = 0.32
	beat.delay = 0.22
	beat.nudge = 0.06
	_add(leak, beat)


## The heartbeat: the atria squeeze, then the ventricles.
func _beats(heart: Node3D) -> void:
	var atria: Node = Node.new()
	atria.name = "BeatAtria"
	atria.set_script(Pulse)
	var upper: Array[NodePath] = [NodePath("../Model/RightAtrium"), NodePath("../Model/LeftAtrium")]
	if _real:
		upper = [_beat_path("right_atrium"), _beat_path("left_atrium")]
		atria.about_center = true
	atria.targets = upper
	atria.amount = 0.9
	atria.period = 1.0
	atria.beat_time = 0.25
	_add(heart, atria)
	var ventricles: Node = Node.new()
	ventricles.name = "BeatVentricles"
	ventricles.set_script(Pulse)
	var lower: Array[NodePath] = [NodePath("../Model/RightVentricle"), NodePath("../Model/LeftVentricle"), NodePath("../Model/LeftWall")]
	if _real:
		lower = [_beat_path("right_ventricle"), _beat_path("left_ventricle")]
		ventricles.about_center = true
	ventricles.targets = lower
	ventricles.amount = 0.9
	ventricles.period = 1.0
	ventricles.beat_time = 0.32
	ventricles.delay = 0.22
	_add(heart, ventricles)


## The path from a beat node (a child of Heart) to a part of the model.
## The lesson's sounds come from the heart, and its beat is heard each time
## the ventricles squeeze: "lub" as they start, "dub" as they finish.
func _sounds() -> void:
	var sounds := _node(_scene, "Sounds", HEART_AT)
	sounds.set_script(Sounds)
	sounds.beat_with = NodePath("../Heart/BeatVentricles")
	sounds.reach = 3.0


## Blood that keeps going round once the student has traced the route by
## hand: blue in from the body and out to the lungs, red back and out to the
## body, pushed along by each squeeze of the ventricles. Hidden until the
## last step of the route shows it.
func _flow_loop(heart: Node3D) -> void:
	var loop := _node(heart, "FlowLoop")
	loop.set_script(PathFlow)
	var places: Array[NodePath] = []
	for place in ["VenaCava", "RightAtrium", "RightVentricle", "Lungs", "LeftAtrium", "LeftVentricle", "Aorta"]:
		places.append(NodePath("../Flow/" + place))
	loop.route = places
	loop.change_at = 3
	loop.color = BLUE
	loop.color_after = RED
	loop.count = 10
	loop.speed = 0.32
	loop.beat_with = NodePath("../BeatVentricles")
	loop.visible = false


## The heart rate: one dial that runs every beat in the scene, and a small
## panel beside the heart to turn it. What the choices are and what the
## tutor says about them is in data/lessons.json ("controls").
func _pace(heart: Node3D) -> void:
	var tempo := Node.new()
	tempo.name = "Tempo"
	tempo.set_script(Tempo)
	var beats: Array[NodePath] = [NodePath("../BeatAtria"), NodePath("../BeatVentricles"), NodePath("../Leak/Beat")]
	tempo.targets = beats
	# The beats are built at one a second.
	tempo.base = 60.0
	tempo.value = 60.0
	_add(heart, tempo)
	var bar := Node3D.new()
	bar.name = "PaceBar"
	bar.set_script(ChoiceBar)
	bar.size = Vector2(0.7, 0.24)
	bar.pixels_per_meter = 900.0
	bar.position = HEART_AT + Vector3(-1.3, 0.5, 0.3)
	bar.rotation_degrees = Vector3(0, 32, 0)
	_add(_scene, bar)


## The quick check at the end: its questions are "answer" steps in
## data/lessons.json. It comes up where the success screen will, in front of
## the heart (in the headset, in front of the player).
func _quiz() -> void:
	var quiz := Node3D.new()
	quiz.name = "QuizPanel"
	quiz.set_script(QuizPanel)
	quiz.size = Vector2(1.0, 0.7)
	quiz.pixels_per_meter = 1000.0
	quiz.follow_player = true
	quiz.position = HEART_AT + Vector3(0.0, 0.1, 0.5)
	_add(_scene, quiz)
	# The pause panel: the menu button (Esc on a laptop) brings it up in the
	# same place, a little nearer.
	var pause := Node3D.new()
	pause.name = "PausePanel"
	pause.set_script(PausePanel)
	pause.size = Vector2(0.62, 0.62)
	pause.pixels_per_meter = 1290.0
	pause.position = HEART_AT + Vector3(0.0, 0.1, 0.62)
	_add(_scene, pause)


func _beat_path(part: String) -> NodePath:
	var node := _real.find_child(part, true, false)
	return NodePath("../Model/" + str(_real.get_path_to(node)).insert(0, "Body/")) if node else NodePath("")


# ---------------------------------------------------------- things to grab

## The six labels, waiting in two rows in front of the heart at about waist
## height, in a mixed-up order.
func _labels() -> void:
	var labels := _node(_scene, "Labels")
	var order := ["LeftVentricle", "Tricuspid", "RightAtrium", "Mitral", "RightVentricle", "LeftAtrium"]
	for i in order.size():
		var column := i % 3
		var row := i / 3
		var at := HEART_AT + Vector3(-0.38 + column * 0.38, -0.34 - row * 0.12, 0.5)
		var label := RigidBody3D.new()
		label.name = order[i]
		label.position = at
		label.set_script(GrabbableObject)
		_add(labels, label)
		_shape(label, UiTheme.TAG_SIZE + Vector3(0, 0, 0.016))
		_name_card(label, order[i])


## A name card's look: a rounded dark card inside a colored edge, and its
## words always turned to the player.
func _name_card(label: Node, part: String) -> void:
	var size := UiTheme.TAG_SIZE
	var looks := _node(label, "Mesh")
	looks.set_script(NameTag)
	looks.side = "right" if part.begins_with("Right") else ("left" if part.begins_with("Left") else "valve")
	_tag_piece(looks, "Edge", _rounded("edge", size, UiTheme.TAG_RADIUS), UiTheme.tag_edge(looks.side))
	var inset := Vector3(UiTheme.TAG_EDGE_WIDTH * 2.0, UiTheme.TAG_EDGE_WIDTH * 2.0, -0.002)
	_tag_piece(looks, "Card", _rounded("card", size - inset, UiTheme.TAG_RADIUS - UiTheme.TAG_EDGE_WIDTH), UiTheme.TAG_CARD)
	var words := _text(label, "Name", part.capitalize(), Vector3(0, 0, size.z / 2.0 + 0.004), UiTheme.TAG_TEXT_SIZE, UiTheme.TAG_TEXT)
	_tag_text(words)
	# One line about the part, under the card. The words come from the
	# lesson's data; it shows once the card is in its place.
	var fact := _text(label, "Fact", "", Vector3(0, -size.y / 2.0 - 0.02, size.z / 2.0 + 0.004), UiTheme.TAG_FACT_SIZE, UiTheme.TAG_FACT_COLOR)
	_tag_text(fact)
	fact.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fact.width = UiTheme.TAG_FACT_WIDTH / UiTheme.TAG_PIXEL
	fact.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	fact.visible = false


## A rounded slab, made once per `key` and shared.
func _rounded(key: String, size: Vector3, radius: float) -> Mesh:
	if not _shared_meshes.has(key):
		_shared_meshes[key] = UiTheme.rounded_slab(size, radius)
	return _shared_meshes[key]


func _tag_piece(parent: Node, node_name: String, mesh: Mesh, color: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = node_name
	piece.mesh = mesh
	piece.material_override = UiTheme.tag_material(color)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return _add(parent, piece)


## Tag words: crisp, with a dark outline, lying on the card's front. The
## card (scripts/ui/name_tag.gd) turns to face the player and takes its
## words with it, so they are never half hidden behind it.
func _tag_text(words: Label3D) -> void:
	words.pixel_size = UiTheme.TAG_PIXEL
	words.outline_size = UiTheme.TAG_OUTLINE
	words.outline_modulate = UiTheme.TAG_OUTLINE_COLOR


func _loose_objects() -> void:
	var drop := RigidBody3D.new()
	drop.name = "BloodDrop"
	drop.position = HEART_AT + Vector3(-0.72, -0.52, 0.5)
	drop.set_script(GrabbableObject)
	_add(_scene, drop)
	_shape(drop, Vector3(0.1, 0.1, 0.1))
	_mesh(drop, "Mesh", _ball(0.045, 20), Vector3.ZERO, BLUE)
	_floating_name(drop, "Blood drop")

	var valve := RigidBody3D.new()
	valve.name = "NewValve"
	valve.position = HEART_AT + Vector3(0.72, -0.52, 0.5)
	valve.set_script(GrabbableObject)
	valve.hide_name_when_installed = true
	_add(_scene, valve)
	_shape(valve, Vector3(0.1, 0.06, 0.1))
	var looks := _node(valve, "Mesh")
	var ring := TorusMesh.new()
	ring.inner_radius = 0.055
	ring.outer_radius = 0.08
	ring.rings = 24
	ring.ring_segments = 10
	_mesh(looks, "Ring", ring, Vector3.ZERO, STEEL)
	_mesh(looks, "Leaflets", _tube(0.056, 0.008, 24), Vector3.ZERO, VALVE)
	_floating_name(valve, "Replacement valve")


## A name over a loose object: light text with a dark edge, so it reads
## against any real room, and always turned to the player.
func _floating_name(object: Node, words: String) -> void:
	var tag := _text(object, "Name", words, Vector3(0, 0.085, 0), 34, PLATE)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.outline_size = 10
	tag.outline_modulate = INK


func _panels() -> void:
	var tutor := Node3D.new()
	tutor.name = "TutorPanel"
	tutor.set_script(TutorPanel)
	tutor.size = Vector2(1.3, 0.9)
	tutor.pixels_per_meter = 1050.0
	tutor.follow_player = true
	tutor.position = HEART_AT + Vector3(1.5, 0.12, 0.45)
	tutor.rotation_degrees = Vector3(0, -42, 0)
	_add(_scene, tutor)

	var success := Node3D.new()
	success.name = "SuccessScreen"
	success.set_script(SuccessScreen)
	success.size = Vector2(1.2, 0.74)
	success.pixels_per_meter = 1300.0
	success.follow_player = true

	# What the tutor just said, in one line over the heart, where the player
	# is already looking.
	var caption := _text(_scene, "Caption", "", HEART_AT + Vector3(0, 0.84, 0.1), 40, PLATE)
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	caption.outline_size = 12
	caption.outline_modulate = INK
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.width = 1500.0
	success.position = HEART_AT + Vector3(0.0, 0.1, 0.5)
	_add(_scene, success)
