extends Node
## The headset's grab layer: hold the grip (or trigger) with a controller
## near an object to pick it up, move your hand to carry it, let go to drop.
##
## The twin of mouse_grabber.gd: the same signals and the same `held`, and it
## only calls grab() and drop(), so lessons work the same with either.
##
## By hand: a held object comes to the hand and turns with the wrist, so
## where the hand is, is where the object will be dropped. It is
## let go only when every grab button on that hand is up, so squeezing grip
## and trigger together and then relaxing one finger doesn't drop it.
##
## From afar (`far_grab`, the "Grab from afar" setting): a hand that is not
## near anything points instead. A thin ray shows when it points at something
## that can be picked up. Then there are two ways to move it:
##   - hold the button, swing the ray to where it goes, and let go; or
##   - click the object (press and let go without moving), then click where
##     it goes.
## Either way the object rides along the ray at the distance it was picked
## up at, and jumps into a SnapZone the moment the ray points at one, so the
## player sees where it will land before letting go. Let go (or click) away
## from every zone and it goes back home.

const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")
const Aim := preload("res://scripts/input/aim.gd")
const Pointer := preload("res://scripts/input/pointer.gd")

signal object_grabbed(object)
signal object_dropped(object)

## The two controllers (set by the room).
@export var left_hand: XRController3D
@export var right_hand: XRController3D
## The same two controllers' aim poses, which point the way a finger would.
## Left empty, a hand points along its own grip.
@export var left_aim: XRController3D
@export var right_aim: XRController3D
## How close (meters) a controller must be to an object to grab it. Small
## objects are a few centimeters across, so this is generous on purpose.
@export var grab_radius: float = 0.14
## Controller actions that count as "grab", from openxr_action_map.tres.
@export var grab_actions: PackedStringArray = ["grip_click", "trigger_click"]
## The haptic action in openxr_action_map.tres, for a tap on grab and drop.
@export var haptic_action := "haptic"
## Point at something out of reach to pick it up.
@export var far_grab := true
## How far a hand's ray reaches (meters).
@export var reach := 6.0
## See mouse_grabber.gd: how close a zone for the held kind must be to win.
@export var same_spot := 0.2
## A press counts as a click when it is let go within this many seconds and
## the ray has turned less than this many degrees. Anything else is a drag.
@export var click_time := 0.3
@export var click_turn := 4.0
@export var ray_color := Color(1, 1, 1, 0.55)

## The object being carried, and the hand carrying it (one at a time).
var held: GrabbableObject = null
var holding_hand: XRController3D = null
## True while the held object is carried along a ray, not in the hand.
var held_from_afar := false
## True while the held object was clicked, not dragged: no button is down
## and the next click places it.
var picked := false
## The zone the ray points at while carrying from afar, or null.
var aimed_zone: Area3D = null

## Where the object sits in the hand: its transform in the hand's own space.
var _in_hand := Transform3D()
## Grab buttons that are down, per hand.
var _down := {}
## How far along the ray a far-held object rides (meters).
var _carry_distance := 1.0
var _pressed_at := 0
var _pressed_toward := Vector3.FORWARD
## One thin ray per hand.
var _beams := {}


func _ready() -> void:
	for hand in [left_hand, right_hand]:
		if hand:
			hand.button_pressed.connect(_on_pressed.bind(hand))
			hand.button_released.connect(_on_released.bind(hand))
			_beams[hand] = _make_beam()


## Every drawn frame, not every physics tick: the headset draws faster than
## physics runs, and a held object must not lag behind the hand.
func _process(_delta: float) -> void:
	if held and holding_hand:
		if held_from_afar:
			carry_along(holding_hand)
		else:
			held.global_transform = holding_hand.global_transform * _in_hand
	for hand in _beams:
		_show_beam(hand)


func _on_pressed(action: String, hand: XRController3D) -> void:
	if not action in grab_actions:
		return
	var buttons: Array = _down.get(hand, [])
	if not buttons.has(action):
		buttons.append(action)
	_down[hand] = buttons
	if picked:
		# The second click: put it where this hand points.
		holding_hand = hand
		carry_along(hand)
		release()
		return
	if try_grab_with(hand) == null and far_grab:
		try_grab_from_afar(hand)


func _on_released(action: String, hand: XRController3D) -> void:
	if not action in grab_actions:
		return
	var buttons: Array = _down.get(hand, [])
	buttons.erase(action)
	_down[hand] = buttons
	if hand != holding_hand or not buttons.is_empty() or picked:
		return
	if held_from_afar and was_click(hand):
		picked = true
	else:
		release()


## Picks up the object nearest the hand, if one is within grab_radius.
func try_grab_with(hand: XRController3D) -> GrabbableObject:
	if held or hand == null:
		return null
	var object := object_near(hand.global_position)
	if object and object.grab():
		held = object
		holding_hand = hand
		held_from_afar = false
		_in_hand = hand.global_transform.affine_inverse() * object.global_transform
		# Bring it to the hand: what gets judged on a drop is where the
		# object is, and small targets can't be hit with an offset.
		_in_hand.origin = Vector3.ZERO
		_tap(hand, 0.35)
		object_grabbed.emit(object)
		return object
	return null


## Picks up the object the hand points at, however far (within reach).
func try_grab_from_afar(hand: XRController3D) -> GrabbableObject:
	if held or hand == null:
		return null
	var object := object_pointed_at(hand)
	if object and object.grab():
		held = object
		holding_hand = hand
		held_from_afar = true
		picked = false
		aimed_zone = null
		_carry_distance = maxf(0.2, ray_origin(hand).distance_to(object.global_position))
		_pressed_at = Time.get_ticks_msec()
		_pressed_toward = ray_direction(hand)
		_tap(hand, 0.35)
		object_grabbed.emit(object)
		return object
	return null


## Moves a far-held object to the zone the hand's ray points at, or else
## along the ray at the distance it was picked up at.
func carry_along(hand: XRController3D) -> void:
	if held == null or hand == null:
		return
	var origin := ray_origin(hand)
	var direction := ray_direction(hand)
	var was := aimed_zone
	aimed_zone = Aim.zone_on_ray(hand.get_world_3d().direct_space_state, origin, direction, reach, held, same_spot)
	if aimed_zone:
		held.global_position = aimed_zone.snap_transform().origin
		if aimed_zone != was:
			# A light tick as it jumps into a place.
			_tap(hand, 0.2)
	else:
		held.global_position = origin + direction * _carry_distance


## True when the press that picked the object up was a click, not a drag.
func was_click(hand: XRController3D) -> bool:
	var seconds := (Time.get_ticks_msec() - _pressed_at) / 1000.0
	return seconds < click_time and rad_to_deg(ray_direction(hand).angle_to(_pressed_toward)) <= click_turn


## The object a hand's ray hits first, or null.
func object_pointed_at(hand: XRController3D) -> GrabbableObject:
	if hand == null or not hand.is_inside_tree():
		return null
	return Aim.object_on_ray(hand.get_world_3d().direct_space_state, ray_origin(hand), ray_direction(hand), reach)


## Where a hand's ray starts and which way it goes.
func ray_origin(hand: XRController3D) -> Vector3:
	return _aim_of(hand).global_position


func ray_direction(hand: XRController3D) -> Vector3:
	return -_aim_of(hand).global_transform.basis.z.normalized()


## The nearest grabbable object within grab_radius of a point, or null.
func object_near(point: Vector3) -> GrabbableObject:
	var best: GrabbableObject = null
	var best_distance := grab_radius
	for node in get_tree().get_nodes_in_group(&"grabbable"):
		var object := node as GrabbableObject
		if object == null or not object.can_grab() or not object.is_visible_in_tree():
			continue
		var distance := object.grab_position().distance_to(point)
		if distance <= best_distance:
			best = object
			best_distance = distance
	return best


## Lets go without dropping it anywhere: it goes straight back home.
func cancel() -> void:
	if held == null:
		return
	var object := held
	_forget()
	object.cancel_grab()


func release() -> void:
	if held == null:
		return
	var object := held
	var hand := holding_hand
	var zone := aimed_zone if held_from_afar else null
	_forget()
	object.drop(zone)
	# A firm tap when it snapped in, a light one when it went back.
	_tap(hand, 0.6 if object.is_installed else 0.15)
	object_dropped.emit(object)


## True when a hand's ray is showing: it is carrying from afar, or it could
## pick up what it points at.
func is_pointing(hand: XRController3D) -> bool:
	if not far_grab or hand == null:
		return false
	if held:
		return held_from_afar and hand == holding_hand
	return object_near(hand.global_position) == null and object_pointed_at(hand) != null


func _forget() -> void:
	held = null
	holding_hand = null
	held_from_afar = false
	picked = false
	aimed_zone = null


func _aim_of(hand: XRController3D) -> XRController3D:
	if hand == left_hand and left_aim:
		return left_aim
	if hand == right_hand and right_aim:
		return right_aim
	return hand


func _show_beam(hand: XRController3D) -> void:
	var beam: MeshInstance3D = _beams[hand]
	# A controller that is asleep or set down reports no pose: no ray then.
	if not hand.get_has_tracking_data() or not is_pointing(hand):
		beam.visible = false
		return
	var target := held if held else object_pointed_at(hand)
	var origin := ray_origin(hand)
	beam.global_transform = Pointer.ray_transform(origin, ray_direction(hand), maxf(0.05, origin.distance_to(target.global_position)))
	beam.visible = true


func _make_beam() -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = ray_color
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0015
	mesh.bottom_radius = 0.0015
	mesh.height = 1.0
	mesh.radial_segments = 6
	mesh.rings = 1
	mesh.material = material
	var beam := MeshInstance3D.new()
	beam.name = "Beam"
	beam.mesh = mesh
	beam.visible = false
	beam.top_level = true
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	return beam


func _tap(hand: XRController3D, strength: float) -> void:
	if hand and haptic_action != "" and hand.is_inside_tree():
		hand.trigger_haptic_pulse(haptic_action, 0.0, strength, 0.05, 0.0)
