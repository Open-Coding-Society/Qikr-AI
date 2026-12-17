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
const Cycle := preload("res://scripts/core/cycle.gd")
const ExplodedView := preload("res://scripts/core/exploded_view.gd")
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
## A newer, more detailed heart made to be pulled apart. It is used when it
## is there and has everything the lesson is built from (MODEL_NEEDS);
## otherwise the lesson falls back to MODEL, and without that to the
## stand-in shapes.
const DETAILED_MODEL := "res://lessons/biology/heart/heart_exploded.glb"
const MODEL_NEEDS := [
	"right_atrium", "right_ventricle", "left_atrium", "left_ventricle",
	"flow_right_atrium", "flow_right_ventricle", "flow_left_atrium", "flow_left_ventricle",
	"snap_right_atrium", "snap_right_ventricle", "snap_left_atrium", "snap_left_ventricle",
	"snap_valve_tricuspid", "snap_valve_mitral", "snap_valve_pulmonary", "snap_valve_aortic",
	"flow_vena_cava", "flow_pulmonary_artery", "flow_pulmonary_veins", "flow_aorta",
]
const MODEL_SCALE := 8.5

## The heart's resting rate, in beats a minute. One beat of the cycle below
## takes 60 / REST_RATE seconds.
const REST_RATE := 72.0

## One heartbeat, from docs/HEART_BEHAVIOR.md: each track is a number from 0
## to 1 over the beat (x is the time in the beat, y the value). The beat
## starts as the atria squeeze; the ventricles start at 0.14, the outflow
## valves open at 0.20 and shut at 0.48, and the ventricles fill from 0.56.
var CYCLE := {
	# How squeezed the atria and the ventricles are.
	"atria": PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.09, 1.0), Vector2(0.2, 0.0), Vector2(1.0, 0.0)]),
	"ventricles": PackedVector2Array([Vector2(0.0, 0.23), Vector2(0.14, 0.0), Vector2(0.2, 0.06), Vector2(0.32, 0.7), Vector2(0.48, 1.0), Vector2(0.56, 0.94), Vector2(0.71, 0.42), Vector2(0.85, 0.28), Vector2(1.0, 0.23)]),
	# How open the valves are: tricuspid and mitral, then pulmonary and aortic.
	"av_valves": PackedVector2Array([Vector2(0.0, 1.0), Vector2(0.11, 1.0), Vector2(0.14, 0.0), Vector2(0.56, 0.0), Vector2(0.6, 1.0), Vector2(1.0, 1.0)]),
	"outflow_valves": PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.2, 0.0), Vector2(0.23, 1.0), Vector2(0.45, 1.0), Vector2(0.48, 0.0), Vector2(1.0, 0.0)]),
	# How fast blood moves: atrium to ventricle, ventricle to artery, veins to atria.
	"filling": PackedVector2Array([Vector2(0.0, 0.15), Vector2(0.06, 0.6), Vector2(0.13, 0.0), Vector2(0.56, 0.0), Vector2(0.62, 1.0), Vector2(0.71, 0.5), Vector2(0.85, 0.18), Vector2(1.0, 0.15)]),
	"ejection": PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.2, 0.0), Vector2(0.26, 1.0), Vector2(0.4, 0.45), Vector2(0.48, 0.0), Vector2(1.0, 0.0)]),
	"return": PackedVector2Array([Vector2(0.0, 0.6), Vector2(0.07, 0.4), Vector2(0.2, 0.7), Vector2(0.48, 1.0), Vector2(0.62, 0.9), Vector2(1.0, 0.6)]),
	# The leaky valve lets blood back only while the ventricle squeezes.
	# The heart's own arteries fill mostly while the muscle is relaxed.
	"coronary": PackedVector2Array([Vector2(0.0, 0.8), Vector2(0.14, 0.5), Vector2(0.2, 0.15), Vector2(0.3, 0.3), Vector2(0.48, 0.5), Vector2(0.58, 1.0), Vector2(0.8, 0.9), Vector2(1.0, 0.8)]),
	"leak": PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.14, 0.0), Vector2(0.22, 1.0), Vector2(0.42, 1.0), Vector2(0.5, 0.0), Vector2(1.0, 0.0)]),
}

## The exploded view: how far each part of the model goes when the heart is
## pulled apart, in the heart's own space (meters). A model that brings its
## own `explode_<part>` markers is pulled apart to those instead. The second
## name is the part's name in the stand-in heart.
var EXPLODE := {
	"right_atrium": [Vector3(-0.3, 0.2, 0.08), "RightAtrium"],
	"right_ventricle": [Vector3(-0.3, -0.27, 0.12), "RightVentricle"],
	"left_atrium": [Vector3(0.3, 0.2, 0.02), "LeftAtrium"],
	"left_ventricle": [Vector3(0.32, -0.29, 0.08), "LeftVentricle"],
	"septum": [Vector3(0.0, -0.12, -0.08), "Septum"],
	"valve_tricuspid": [Vector3(-0.3, -0.03, 0.3), "ValveTricuspid"],
	"valve_mitral": [Vector3(0.3, -0.04, 0.3), "ValveMitral"],
	"valve_pulmonary": [Vector3(-0.1, 0.12, 0.38), "ValvePulmonary"],
	"valve_aortic": [Vector3(0.1, 0.2, 0.3), "ValveAortic"],
	"aorta": [Vector3(0.12, 0.42, -0.04), "Aorta"],
	"pulmonary_artery": [Vector3(-0.16, 0.4, 0.16), "PulmonaryArtery"],
	"pulmonary_veins": [Vector3(0.5, 0.3, -0.2), "PulmonaryVeinUpper"],
	"pulmonary_veins_lower": [Vector3(0.5, 0.3, -0.2), "PulmonaryVeinLower"],
	"vena_cava": [Vector3(-0.5, 0.34, -0.12), "VenaCava"],
	"heart_shell_back": [Vector3(0.0, -0.02, -0.42), "Wall"],
	"lungs": [Vector3(0.3, 0.22, 0.0), "Lung"],
}

## The same for the detailed heart, laid out for a player standing in front
## of it. Each part goes straight out from where it sits, so the open heart
## still reads as a heart and closes back the way it came: the right side to
## the viewer's left, the left side to the right, the vessels up, the right
## ventricle (the front of a real heart) down and toward the viewer, the
## left atrium (the back) up and away. A valve goes with its cords and its
## papillary muscles as one piece, into the gap between its two chambers.
## A part that isn't listed goes to the model's own `explode_` marker.
var EXPLODE_DETAILED := {
	# Kept clear of the panels: the heart rate and view panels on the left,
	# the tutor on the right, and the panels that come up in front.
	"right_atrium": Vector3(-0.62, 0.05, 0.05),
	"right_ventricle": Vector3(-0.25, -0.5, 0.3),
	"left_ventricle": Vector3(0.5, -0.4, 0.05),
	"left_atrium": Vector3(0.45, 0.35, -0.45),
	"septum_interventricular": Vector3(0.0, 0.0, 0.0),
	"septum_interatrial": Vector3(0.0, 0.12, -0.3),
	"valve_tricuspid": Vector3(-0.45, -0.15, 0.18),
	"chordae_right": Vector3(-0.45, -0.15, 0.18),
	"papillary_right": Vector3(-0.45, -0.15, 0.18),
	"valve_mitral": Vector3(0.4, 0.05, -0.15),
	"chordae_left": Vector3(0.4, 0.05, -0.15),
	"papillary_left": Vector3(0.4, 0.05, -0.15),
	# The pulmonary trunk stays to the left of the aorta (the viewer's
	# right), as it is in the whole heart, and each exit valve sits between
	# its ventricle and its artery.
	"valve_pulmonary": Vector3(0.05, 0.3, 0.4),
	"valve_aortic": Vector3(0.3, 0.1, -0.05),
	"pulmonary_trunk": Vector3(0.15, 0.55, 0.3),
	"aorta": Vector3(-0.1, 0.5, 0.0),
	"pulmonary_artery_left": Vector3(0.7, 0.45, -0.2),
	"pulmonary_artery_right": Vector3(-0.65, 0.5, -0.2),
	"vena_cava_superior": Vector3(-0.85, 0.45, 0.1),
	"vena_cava_inferior": Vector3(-0.6, -0.3, 0.0),
	"pulmonary_veins_left": Vector3(0.75, 0.1, -0.4),
	# Both sets of pulmonary veins stay by the left atrium, which they feed.
	"pulmonary_veins_right": Vector3(0.0, 0.3, -0.75),
	"coronary_arteries": Vector3(0.0, 0.0, -0.85),
	"coronary_veins": Vector3(0.0, 0.0, -0.85),
	"lungs": Vector3(0.6, 0.45, -0.3),
}

## A model's own explode markers are for a heart on a table. Drawn eight
## times its size in front of a standing player, the parts go wider to the
## sides and back than up or toward the player.
const EXPLODE_SPREAD := Vector3(2.0, 1.2, 1.3)

## The parts each stretch of the blood's route runs through, in order (the
## names of both hearts; the ones a model doesn't have are skipped).
var STRETCH_PARTS := {
	"FromBody": ["vena_cava", "vena_cava_superior", "right_atrium"],
	"FromBodyBelow": ["vena_cava_inferior", "right_atrium"],
	"RightFill": ["right_atrium", "valve_tricuspid", "right_ventricle"],
	"ToLungs": ["right_ventricle", "valve_pulmonary", "pulmonary_artery", "pulmonary_trunk", "pulmonary_artery_left", "lungs"],
	"ToLungsRight": ["pulmonary_trunk", "pulmonary_artery_right"],
	"FromLungs": ["lungs", "pulmonary_veins", "pulmonary_veins_left", "left_atrium"],
	"FromLungsRight": ["pulmonary_veins_right", "left_atrium"],
	"LeftFill": ["left_atrium", "valve_mitral", "left_ventricle"],
	"ToBody": ["left_ventricle", "valve_aortic", "aorta"],
	"Coronary": ["coronary_arteries"],
	"CoronaryRight": ["coronary_arteries"],
}

## What rides along with each part when it moves: paths from the Heart node.
## A part can go by more than one name (the names a newer model uses).
var RIDERS := {
	"right_atrium": ["Tags/RightAtrium", "Flow/RightAtrium"],
	"right_ventricle": ["Tags/RightVentricle", "Flow/RightVentricle"],
	"left_atrium": ["Tags/LeftAtrium", "Flow/LeftAtrium"],
	"left_ventricle": ["Tags/LeftVentricle", "Flow/LeftVentricle"],
	"valve_tricuspid": ["Tags/Tricuspid", "Seats/Tricuspid", "Valves/Tricuspid"],
	"valve_mitral": ["Tags/Mitral", "Seats/Mitral", "Valves/Mitral", "Leak"],
	"valve_pulmonary": ["Seats/Pulmonary", "Valves/Pulmonary"],
	"valve_aortic": ["Seats/Aortic", "Valves/Aortic"],
	"aorta": ["Flow/Aorta"],
	"vena_cava": ["Flow/VenaCava"],
	"vena_cava_superior": ["Flow/VenaCava"],
	"lungs": ["Model/LungName", "Flow/Lungs"],
}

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
## The markers the blood's route goes through, to ride along with the parts.
var _route_markers := {}
var _model_path := ""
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

	_model_path = _pick_model()
	if _model_path != "":
		_read_model()
	var heart := _node(_scene, "Heart", HEART_AT)
	_model(heart)
	_tags(heart)
	_flow(heart)
	_seats(heart)
	_leak(heart)
	_beats(heart)
	_valves(heart)
	_labels()
	_loose_objects()
	_panels()
	_sounds()
	_flow_loop(heart)
	_pace(heart)
	_explode(heart)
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

## The model to build the lesson around: the detailed one when it loads and
## has every node the lesson needs, else the first heart, else none.
func _pick_model() -> String:
	for path in [DETAILED_MODEL, MODEL]:
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		var model: Node = packed.instantiate() if packed else null
		if model == null:
			push_warning("%s didn't load, so it isn't used" % path)
			continue
		var missing := MODEL_NEEDS.filter(func(node_name) -> bool: return model.find_child(node_name, true, false) == null)
		model.free()
		if missing.is_empty():
			print("heart model: %s" % path)
			return path
		push_warning("%s has no %s, so it isn't used" % [path, ", ".join(missing)])
	return ""


## Loads the modeled heart and reads where its parts are from its markers.
func _read_model() -> void:
	_real = (load(_model_path) as PackedScene).instantiate()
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
	if _model_path == DETAILED_MODEL:
		# This heart is whole and drawn see-through, so the drop's places are
		# the middles of the chambers themselves: brought forward they would
		# run into each other.
		for chamber in ["RightAtrium", "RightVentricle", "LeftAtrium", "LeftVentricle"]:
			_flow_spots[chamber] = _marker("flow_" + chamber.to_snake_case())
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
	if _real.find_child("heart_shell_front", true, false):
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
	var veins := _marker("flow_pulmonary_veins") + Vector3(0.12, 0.0, 0.0)
	var artery := PULMONARY_TOP + Vector3(0.3, 0.02, -0.14)
	if _real.find_child("flow_rv_to_pulmonary_left_00", true, false):
		# Join the lung to where this model's own vessels end.
		var out := _chain("rv_to_pulmonary_left")
		var back := _chain("pv_to_la")
		artery = out[out.size() - 1]
		veins = back[0] if back.size() > 0 else veins
	_pipe(model, "ToLungs", artery, LUNGS + Vector3(-0.07, 0.02, 0.0), 0.04, BLUE)
	_pipe(model, "FromLungs", LUNGS + Vector3(-0.05, -0.1, -0.04), veins, 0.035, RED)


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
	# Blood leaks back only while the ventricle squeezes.
	beat.follow = NodePath("../../Cycle")
	beat.track = "leak"
	beat.nudge = 0.06
	_add(leak, beat)


## The heartbeat: one cycle that everything keeps time with. The atria
## squeeze, then the ventricles, as its tracks say.
func _beats(heart: Node3D) -> void:
	var cycle := Node.new()
	cycle.name = "Cycle"
	cycle.set_script(Cycle)
	cycle.period = 60.0 / REST_RATE
	cycle.tracks = CYCLE
	# The beat is heard as the ventricles start to squeeze.
	cycle.beat_at = 0.14
	# And again as the exit valves shut.
	cycle.second_beat_at = 0.48
	_add(heart, cycle)
	var atria: Node = Node.new()
	atria.name = "BeatAtria"
	atria.set_script(Pulse)
	var upper: Array[NodePath] = [NodePath("../Model/RightAtrium"), NodePath("../Model/LeftAtrium")]
	if _real:
		upper = [_beat_path("right_atrium"), _beat_path("left_atrium")]
		atria.about_center = true
	atria.targets = upper
	atria.amount = 0.92
	atria.follow = NodePath("../Cycle")
	atria.track = "atria"
	atria.shape_key = "contract"
	_add(heart, atria)
	var ventricles: Node = Node.new()
	ventricles.name = "BeatVentricles"
	ventricles.set_script(Pulse)
	var lower: Array[NodePath] = [NodePath("../Model/RightVentricle"), NodePath("../Model/LeftVentricle"), NodePath("../Model/LeftWall")]
	if _real:
		lower = [_beat_path("right_ventricle"), _beat_path("left_ventricle")]
		ventricles.about_center = true
	if _real:
		# Every other part the model can squeeze by itself (a "contract"
		# shape key) beats too: with the atria or with the ventricles, as the
		# model says (`beat_group`) or as its name suggests.
		for mesh in _real.find_children("*", "MeshInstance3D", true, false):
			if mesh.find_blend_shape_by_name("contract") < 0:
				continue
			var path := NodePath("../Model/Body/" + str(_real.get_path_to(mesh)))
			if upper.has(path) or lower.has(path):
				continue
			var extras: Dictionary = mesh.get_meta("extras", {})
			var group := str(extras.get("beat_group", ""))
			if group == "":
				group = "atria" if ["atri", "vena_cava", "pulmonary_vein"].any(func(word) -> bool: return String(mesh.name).contains(word)) else "ventricles"
			if group == "atria":
				upper.append(path)
			else:
				lower.append(path)
	atria.targets = upper
	ventricles.targets = lower
	ventricles.amount = 0.88
	ventricles.follow = NodePath("../Cycle")
	ventricles.track = "ventricles"
	ventricles.shape_key = "contract"
	_add(heart, ventricles)


## The four valves at work. A model whose valves have an "open" shape key is
## driven by that. Otherwise each valve gets flat cusps made here, hinged at
## its rim: the tricuspid and mitral swing down into the ventricle, the
## pulmonary and aortic swing up into the artery, and they lie flat across
## the opening when shut.
func _valves(heart: Node3D) -> void:
	var valves := _node(heart, "Valves")
	var inflow: Array[NodePath] = []
	var outflow: Array[NodePath] = []
	var rings := [
		["Tricuspid", "valve_tricuspid", TRICUSPID, RIGHT_VENTRICLE - RIGHT_ATRIUM, 0.075, 3, inflow],
		["Mitral", "valve_mitral", MITRAL, LEFT_VENTRICLE - LEFT_ATRIUM, 0.075, 2, inflow],
		["Pulmonary", "valve_pulmonary", PULMONARY_VALVE, PULMONARY_TOP - PULMONARY_VALVE, 0.055, 3, outflow],
		["Aortic", "valve_aortic", AORTIC_VALVE, AORTA_TOP - AORTIC_VALVE, 0.06, 3, outflow],
	]
	for ring in rings:
		var holder := _node(valves, ring[0], ring[2])
		holder.basis = _basis_along(ring[3])
		var modeled := _real.find_child(ring[1], true, false) as MeshInstance3D if _real else null
		if modeled and modeled.find_blend_shape_by_name("open") >= 0:
			ring[6].append(NodePath("../Model/Body/" + str(_real.get_path_to(modeled))))
			continue
		var radius: float = ring[4]
		if modeled and _model_path == DETAILED_MODEL:
			# The stand-in cusps take the modeled valve's place and size
			# until the model can open and shut its own.
			var sides: Array = [modeled.get_aabb().size.x, modeled.get_aabb().size.y, modeled.get_aabb().size.z]
			sides.sort()
			radius = (sides[1] + sides[2]) / 4.0 * MODEL_SCALE * 0.7
			var model_view := heart.get_node("Model")
			model_view.hide_nodes = model_view.hide_nodes + PackedStringArray([ring[1]])
		for i in ring[5]:
			var around: float = TAU * (float(i) / ring[5]) + (PI / 2.0 if ring[5] == 2 else 0.0)
			var out := Vector3(cos(around), 0.0, sin(around))
			var hinge := _node(holder, "Cusp%d" % (i + 1), out * radius)
			hinge.basis = Basis(Vector3.UP.cross(-out), Vector3.UP, -out)
			var cusp := MeshInstance3D.new()
			cusp.name = "Mesh"
			cusp.mesh = _cusp(snappedf(radius, 0.001), ring[5])
			cusp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_add(hinge, cusp)
			ring[6].append(NodePath("../Valves/%s/Cusp%d" % [ring[0], i + 1]))
	if _real:
		# Anything else the model opens with a valve (the cords that hold a
		# valve's flaps) moves with that valve's pair.
		for mesh in _real.find_children("*", "MeshInstance3D", true, false):
			if mesh.find_blend_shape_by_name("open") < 0:
				continue
			var path := NodePath("../Model/Body/" + str(_real.get_path_to(mesh)))
			if inflow.has(path) or outflow.has(path):
				continue
			var extras: Dictionary = mesh.get_meta("extras", {})
			var out_side: bool = str(extras.get("beat_group", "")) == "semilunar_valves" or String(mesh.name).contains("aortic") or String(mesh.name).contains("pulmonary")
			if out_side:
				outflow.append(path)
			else:
				inflow.append(path)
	for group in [["BeatInflowValves", inflow, "av_valves"], ["BeatOutflowValves", outflow, "outflow_valves"]]:
		var beat := Node.new()
		beat.name = group[0]
		beat.set_script(Pulse)
		beat.targets = group[1]
		beat.amount = 1.0
		beat.follow = NodePath("../Cycle")
		beat.track = group[2]
		# Open is the cusp swung toward where the blood is going.
		beat.swing = Vector3(-72, 0, 0)
		beat.shape_key = "open"
		_add(heart, beat)


## One cusp of a valve with `count` cusps: a flat slice of a disc, hinged at
## the rim (its origin) and reaching to the middle. Made once per size.
func _cusp(radius: float, count: int) -> Mesh:
	var key := "cusp %s %d" % [radius, count]
	if _shared_meshes.has(key):
		return _shared_meshes[key]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := PI / count * 0.94
	var steps := 8
	var middle := Vector3(0, 0, radius * 0.97)
	for i in steps:
		var a := lerpf(-half, half, float(i) / steps)
		var b := lerpf(-half, half, float(i + 1) / steps)
		for corner in [middle, Vector3(radius * sin(a), 0, radius * (1.0 - cos(a))), Vector3(radius * sin(b), 0, radius * (1.0 - cos(b)))]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(corner)
	var material := _material(Color("#E9C7BC"), 0.7)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(material)
	_shared_meshes[key] = tool.commit()
	return _shared_meshes[key]


## The path from a beat node (a child of Heart) to a part of the model.
## The lesson's sounds come from the heart, and its beat is heard each time
## the ventricles squeeze: "lub" as they start, "dub" as they finish.
func _sounds() -> void:
	var sounds := _node(_scene, "Sounds", HEART_AT)
	sounds.set_script(Sounds)
	sounds.beat_with = NodePath("../Heart/Cycle")
	# "Lub" as the ventricles start to squeeze and "dub" as they finish, each
	# on the cycle's own mark, so they stay right at any heart rate.
	sounds.extra = {"beat": [[0.0, 78.0, 46.0, 0.11, 0.9]], "beat2": [[0.0, 96.0, 58.0, 0.08, 0.7]]}
	sounds.reach = 3.0


## Blood that keeps going round once the student has traced the route by
## hand, and whenever the heart is pulled apart: blue in from the body and
## out to the lungs, red back and out to the body. It is six stretches, and
## each moves only when the heart lets it: through the tricuspid and mitral
## while the ventricles fill, out through the pulmonary and aortic valves
## while they squeeze, and in from the veins all the time. Hidden until the
## last step of the route shows it.
func _flow_loop(heart: Node3D) -> void:
	var route := _node(heart, "Route")
	var loop := _node(heart, "FlowLoop")
	loop.visible = false
	for stretch in _stretches():
		var places: Array[NodePath] = []
		var points: PackedVector3Array = stretch[1]
		for i in points.size():
			var marker := Marker3D.new()
			marker.name = "%s%d" % [stretch[0], i + 1]
			marker.position = points[i]
			_add(route, marker)
			if not _route_markers.has(stretch[0]):
				_route_markers[stretch[0]] = []
			_route_markers[stretch[0]].append(marker)
			places.append(NodePath("../../Route/" + marker.name))
		var flow := _node(loop, stretch[0])
		flow.set_script(PathFlow)
		flow.route = places
		flow.color = stretch[2]
		flow.color_after = stretch[2]
		flow.count = stretch[4]
		flow.speed = 0.38
		flow.size = stretch[5]
		flow.follow = NodePath("../../Cycle")
		flow.track = stretch[3]
		flow.live = true


## The stretches of the route: [name, points, color, track, beads, bead size].
## A model that brings its own `flow_<route>_NN` markers down the middle of
## each vessel is followed along those; otherwise the route goes from the
## middle of one part to the next.
func _stretches() -> Array:
	if _real and _real.find_child("flow_ra_to_rv_00", true, false):
		var to_lungs := _chain("rv_to_pulmonary")
		to_lungs.append_array(_chain("rv_to_pulmonary_left"))
		to_lungs = _thin(to_lungs)
		# The model's vessels stop a little way out of the heart. The blood
		# goes on to the shape that stands in for the lungs, and comes back
		# from it.
		to_lungs.append(LUNGS)
		var from_lungs := PackedVector3Array([LUNGS])
		from_lungs.append_array(_chain("pv_to_la"))
		var all := [
			["FromBody", _chain("svc_to_ra"), BLUE, "return", 4, 0.02],
			["FromBodyBelow", _chain("ivc_to_ra"), BLUE, "return", 3, 0.02],
			["RightFill", _chain("ra_to_rv"), BLUE, "filling", 3, 0.02],
			["ToLungs", to_lungs, BLUE, "ejection", 5, 0.02],
			["ToLungsRight", _chain("rv_to_pulmonary_right"), BLUE, "ejection", 3, 0.02],
			["FromLungs", from_lungs, RED, "return", 4, 0.02],
			["FromLungsRight", _chain("pv_to_la_right"), RED, "return", 3, 0.02],
			["LeftFill", _chain("la_to_lv"), RED, "filling", 3, 0.02],
			["ToBody", _chain("lv_to_aorta"), RED, "ejection", 5, 0.02],
			["Coronary", _chain("coronary"), RED, "coronary", 4, 0.011],
			["CoronaryRight", _chain("coronary_right"), RED, "coronary", 3, 0.011],
		]
		return all.filter(func(stretch) -> bool: return stretch[1].size() >= 2)
	var veins := _marker("flow_pulmonary_veins") if _real else LEFT_ATRIUM + Vector3(0.12, 0.0, -0.04)
	return [
		["FromBody", PackedVector3Array([VENA_CAVA_TOP, RIGHT_ATRIUM]), BLUE, "return", 3, 0.02],
		["RightFill", PackedVector3Array([RIGHT_ATRIUM, TRICUSPID, RIGHT_VENTRICLE]), BLUE, "filling", 3, 0.02],
		["ToLungs", PackedVector3Array([RIGHT_VENTRICLE, PULMONARY_VALVE, PULMONARY_TOP, LUNGS]), BLUE, "ejection", 5, 0.02],
		["FromLungs", PackedVector3Array([LUNGS, veins, LEFT_ATRIUM]), RED, "return", 4, 0.02],
		["LeftFill", PackedVector3Array([LEFT_ATRIUM, MITRAL, LEFT_VENTRICLE]), RED, "filling", 3, 0.02],
		["ToBody", PackedVector3Array([LEFT_VENTRICLE, AORTIC_VALVE, AORTA_TOP]), RED, "ejection", 4, 0.02],
	]


## The model's markers for one route, in order, thinned to a few points.
func _chain(route_name: String) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in 200:
		var marker_name := "flow_%s_%02d" % [route_name, i]
		if _real.find_child(marker_name, true, false) == null:
			break
		points.append(_marker(marker_name))
	return _thin(points)


## At most nine of a line's points, keeping both ends.
func _thin(points: PackedVector3Array) -> PackedVector3Array:
	if points.size() <= 9:
		return points
	var fewer := PackedVector3Array()
	for i in 9:
		fewer.append(points[int(round(i * (points.size() - 1) / 8.0))])
	return fewer


## The "Explode heart" view: the parts of the heart pulled apart so each can
## be looked at, with its label slot, its places and its valve going along.
## A small panel under the heart rate opens and closes it; what the buttons
## and the parts say is in data/lessons.json ("controls" and "explore").
func _explode(heart: Node3D) -> void:
	var view := _node(heart, "Explode")
	view.set_script(ExplodedView)
	var parts: Array[NodePath] = []
	var offsets := PackedVector3Array()
	var riders: Array[NodePath] = []
	var rides := PackedInt32Array()
	var boxes: Array[AABB] = []
	var part_names: Array[String] = []
	var names := EXPLODE.keys()
	var own_markers: Array = _real.find_children("explode_*", "", true, false) if _real else []
	if not own_markers.is_empty():
		names = own_markers.map(func(marker) -> String: return String(marker.name).trim_prefix("explode_"))
		names.append("lungs")
	for part_name in names:
		var part: Node = null
		var offset: Vector3 = EXPLODE[part_name][0] if EXPLODE.has(part_name) else Vector3.ZERO
		if part_name == "lungs":
			part = heart.get_node_or_null("Model/Lung")
			if _model_path == DETAILED_MODEL:
				offset = EXPLODE_DETAILED.lungs
		elif _real:
			part = _real.find_child(part_name, true, false)
			if part and _model_path == DETAILED_MODEL and EXPLODE_DETAILED.has(part_name):
				offset = EXPLODE_DETAILED[part_name]
			elif part and _real.find_child("explode_" + part_name, true, false):
				offset = (_marker("explode_" + part_name) - _marker(part_name)) * EXPLODE_SPREAD
		else:
			part = heart.get_node_or_null("Model/" + EXPLODE[part_name][1])
		if part == null:
			continue
		for rider in RIDERS.get(part_name, []):
			if heart.has_node(rider):
				riders.append(NodePath("../" + rider))
				rides.append(parts.size())
		parts.append(view.get_path_to(part))
		part_names.append(part_name)
		offsets.append(offset)
		boxes.append(_box_of(part))
		if OS.has_environment("HEART_BOXES"):
			print("BOX %s c=%s s=%s" % [part_name, _box_of(part).get_center().snappedf(0.01), _box_of(part).size.snappedf(0.01)])
	# Each point of the blood's route rides with one of the parts its
	# stretch runs through, and never with an earlier part than the point
	# before it: blood goes vein, atrium, valve, ventricle, valve, artery.
	for stretch in _route_markers:
		var through: Array[int] = []
		for part_name in STRETCH_PARTS.get(stretch, []):
			if part_names.has(part_name):
				through.append(part_names.find(part_name))
		var reached := 0
		for marker in _route_markers[stretch]:
			if through.is_empty():
				break
			var choices: Array[AABB] = []
			for index in through:
				choices.append(boxes[index])
			reached = maxi(reached, _part_at(marker.position, choices))
			riders.append(NodePath("../Route/" + marker.name))
			rides.append(through[reached])
	view.parts = parts
	view.offsets = offsets
	view.riders = riders
	view.rides = rides
	var loose: Array[NodePath] = [NodePath("../../BloodDrop")]
	view.carried = loose
	var shown: Array[NodePath] = [NodePath("../FlowLoop")]
	view.show_when_open = shown
	# The line of words over the heart would sit in the middle of the parts.
	var hidden: Array[NodePath] = [NodePath("../../Caption")]
	for pipe in ["Model/ToLungs", "Model/FromLungs"]:
		if heart.has_node(pipe):
			hidden.append(NodePath("../" + pipe))
	view.hide_when_open = hidden
	view.room = NodePath("../../Room")
	# With the heart open, the cards still waiting to be placed and the
	# slots still empty are put out of sight.
	var away: Array[NodePath] = [NodePath("../../BloodDrop"), NodePath("../../NewValve")]
	for label in _scene.get_node("Labels").get_children():
		away.append(NodePath("../../Labels/" + label.name))
	for slot in heart.get_node("Tags").get_children():
		away.append(NodePath("../Tags/" + slot.name))
	view.put_away = away
	# A whole, closed heart is drawn see-through so the valves and the blood
	# inside it show. The first heart is cut open instead.
	if _model_path == DETAILED_MODEL:
		var walls: Array[NodePath] = []
		for wall in ["right_atrium", "right_ventricle", "left_atrium", "left_ventricle", "septum_interatrial", "septum_interventricular", "aorta", "pulmonary_trunk", "pulmonary_artery_left", "pulmonary_artery_right", "vena_cava_superior", "vena_cava_inferior", "pulmonary_veins_left", "pulmonary_veins_right"]:
			var node := _real.find_child(wall, true, false)
			if node:
				walls.append(view.get_path_to(node))
		view.see_through = walls
	var bar := Node3D.new()
	bar.name = "ViewBar"
	bar.set_script(ChoiceBar)
	bar.size = Vector2(0.7, 0.24)
	bar.pixels_per_meter = 900.0
	bar.position = HEART_AT + Vector3(-1.4, -0.36, 0.45)
	bar.rotation_degrees = Vector3(0, 32, 0)
	_add(_scene, bar)


## The heart rate: one dial that runs every beat in the scene, and a small
## panel beside the heart to turn it. What the choices are and what the
## tutor says about them is in data/lessons.json ("controls").
func _pace(heart: Node3D) -> void:
	var tempo := Node.new()
	tempo.name = "Tempo"
	tempo.set_script(Tempo)
	var beats: Array[NodePath] = [NodePath("../Cycle"), NodePath("../BeatAtria"), NodePath("../BeatVentricles"), NodePath("../Leak/Beat")]
	tempo.targets = beats
	# The cycle is built at the resting rate.
	tempo.base = REST_RATE
	tempo.value = REST_RATE
	_add(heart, tempo)
	var bar := Node3D.new()
	bar.name = "PaceBar"
	bar.set_script(ChoiceBar)
	bar.size = Vector2(0.7, 0.24)
	bar.pixels_per_meter = 900.0
	bar.position = HEART_AT + Vector3(-1.4, -0.08, 0.45)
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


## The box around a part's meshes, in the heart's own space.
func _box_of(part: Node) -> AABB:
	var meshes: Array = part.find_children("*", "MeshInstance3D", true, false)
	if part is MeshInstance3D:
		meshes.append(part)
	var box := AABB()
	var first := true
	var heart := _scene.get_node("Heart") as Node3D
	for mesh in meshes:
		if mesh.mesh == null:
			continue
		var placed := Transform3D()
		var at: Node = mesh
		while at != null and at != heart:
			placed = (at as Node3D).transform * placed
			at = at.get_parent()
		var one: AABB = placed * mesh.mesh.get_aabb()
		box = one if first else box.merge(one)
		first = false
	return box


## Which of some boxes a point belongs to: the smallest one that holds it,
## or else the one whose middle is nearest.
func _part_at(point: Vector3, boxes: Array[AABB]) -> int:
	var best := -1
	for i in boxes.size():
		if boxes[i].has_point(point) and (best < 0 or boxes[i].get_volume() < boxes[best].get_volume()):
			best = i
	if best >= 0:
		return best
	for i in boxes.size():
		if boxes[i].size != Vector3.ZERO and (best < 0 or boxes[i].get_center().distance_to(point) < boxes[best].get_center().distance_to(point)):
			best = i
	return best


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
