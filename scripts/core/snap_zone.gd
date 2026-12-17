extends Area3D
## A place an object goes: a socket, a slot, a spot on a diagram.
##
## The zone only handles the drop. It tells an object when it is over it, and
## when the object is dropped it asks `judge_with` what to do, then either
## installs the object (`snapped`) or turns it away (`rejected`, with the
## verdict that says why). What counts as right is the lesson's business:
## the lesson scene sets `judge_with` to the lesson runner's judge().
##
## A child Marker3D named "SnapPoint" sets where an installed object's origin
## goes; without one the zone's own origin is used.
##
## A child named "Marker", if the scene has one, shows that there is a place
## here at all; the lesson shows it when its turn comes and hides it once the
## zone is done.
##
## A child named "Highlight" is shown while the zone is a place to look at.
## If the scene doesn't have one, the zone makes a soft glowing ball that
## fits inside its collision box, so it shows from every side.

const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")

## An object was dropped here and is now installed.
signal snapped(zone, object)
## An object was turned away. `verdict` is what judge_with returned:
## {outcome, ...}, e.g. {"outcome": "wrong_fit", "problem": "..."}.
signal rejected(zone, object, verdict)
## An object was pulled out of a removable zone.
signal removed(zone, object)

## The object type this zone is for. Matches GrabbableObject.object_type.
@export var accepts: StringName = &""
## What the zone is called in hints.
@export var display_name: String = ""
## How many objects fill it, and how far apart they sit (meters).
@export var capacity := 1
@export var stack_spacing := 0.05
## An installed object can be grabbed and pulled out again.
@export var removable := false
## The object only passes through: it is set down here and the zone counts as
## done, but the object stays free to carry on to the next zone.
@export var pass_through := false
## The highlight pad's color when the zone makes its own.
@export var highlight_color := Color(0.04, 0.52, 1.0, 0.35)

## Callable(zone, object) -> Dictionary with an "outcome": "ok" to install,
## "ignored" to send the object home quietly, anything else to reject.
## Without one, the zone takes any object of its type.
var judge_with: Callable
## Set once the lesson is over: the zone takes and gives up nothing more.
var locked := false
## True once an object has passed through a pass_through zone.
var visited := false
## Objects installed here, oldest first.
var installed_objects: Array[GrabbableObject] = []

var _highlight: Node3D
var _pulse: Tween

@onready var _snap_point: Node3D = get_node_or_null("SnapPoint")


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_highlight = get_node_or_null("Highlight")
	if _highlight == null:
		_highlight = _make_highlight()
	if _highlight:
		_highlight.visible = false
	set_marker(false)


func is_filled() -> bool:
	return visited or installed_objects.size() >= capacity


## Where an installed object's origin goes.
func snap_transform() -> Transform3D:
	if _snap_point == null:
		_snap_point = get_node_or_null("SnapPoint")
	return _snap_point.global_transform if _snap_point else global_transform


## Decides about an object dropped on this zone.
func judge(object: GrabbableObject) -> void:
	# A place that is out of sight (put away by an exploded view) takes nothing.
	if locked or object.is_installed or (is_inside_tree() and not is_visible_in_tree()):
		return
	var verdict := {"outcome": "ok" if object.object_type == accepts else "wrong_object"}
	if judge_with.is_valid():
		verdict = judge_with.call(self, object)
	match verdict.get("outcome", "ignored"):
		"ok":
			if is_filled():
				return
			var at := snap_transform() * Transform3D(Basis(), Vector3(stack_spacing * installed_objects.size(), 0, 0))
			# The object takes the zone's place and facing but keeps its own
			# size, even when the zone sits under something scaled.
			at.basis = at.basis.orthonormalized().scaled(object.global_transform.basis.get_scale())
			if pass_through:
				visited = true
				object.move_home(at)
			else:
				installed_objects.append(object)
				object.install(self, at)
			snapped.emit(self, object)
		"ignored":
			pass
		_:
			rejected.emit(self, object, verdict)
			object.turned_away.emit(object, self)


## True when the player may pull this installed object out right now.
func can_remove(object: GrabbableObject) -> bool:
	return removable and not locked and installed_objects.has(object)


## Takes an object out as the player pulls it: the zone has room again.
func remove(object: GrabbableObject) -> void:
	if not installed_objects.has(object):
		return
	installed_objects.erase(object)
	object.pull_out()
	removed.emit(self, object)


## Shows or hides the zone's "Marker" child, if it has one.
func set_marker(on: bool) -> void:
	var marker := get_node_or_null("Marker") as Node3D
	if marker:
		marker.visible = on


## Shows or hides the "do this next" glow.
func set_highlight(on: bool) -> void:
	if _highlight == null or _highlight.visible == on:
		return
	_highlight.visible = on
	if _pulse:
		_pulse.kill()
		_pulse = null
	if on and is_inside_tree():
		_highlight.scale = Vector3.ONE
		_pulse = create_tween().set_loops()
		_pulse.tween_property(_highlight, "scale", Vector3.ONE * 1.12, 0.7).set_trans(Tween.TRANS_SINE)
		_pulse.tween_property(_highlight, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_SINE)


func is_highlighted() -> bool:
	return _highlight != null and _highlight.visible


## A glowing ball at the snap point, sized from the zone's collision box.
func _make_highlight() -> Node3D:
	var size := Vector3(0.06, 0.06, 0.06)
	for child in get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			size = child.shape.size
			break
	var radius := minf(size.x, minf(size.y, size.z)) * 0.3
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = highlight_color
	mesh.material = material
	var pad := MeshInstance3D.new()
	pad.name = "Highlight"
	pad.mesh = mesh
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _snap_point == null:
		_snap_point = get_node_or_null("SnapPoint")
	pad.position = _snap_point.position if _snap_point else Vector3.ZERO
	add_child(pad)
	return pad


func _on_body_entered(body: Node) -> void:
	var object := body as GrabbableObject
	# An object's own zones move with it, so they never judge the object itself.
	if object and not object.zones_under.has(self) and not object.is_ancestor_of(self):
		object.zones_under.append(self)


func _on_body_exited(body: Node) -> void:
	var object := body as GrabbableObject
	if object:
		object.zones_under.erase(self)
