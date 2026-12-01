extends Node
## The headset's grab layer: hold the grip (or trigger) with a controller
## near an object to pick it up, move your hand to carry it, let go to drop.
##
## The twin of mouse_grabber.gd: the same signals and the same `held`, and it
## only calls grab() and drop(), so lessons work the same with either.
##
## A held object comes to the hand and turns with the wrist, so where the
## hand is, is where the object will be dropped. It is
## let go only when every grab button on that hand is up, so squeezing grip
## and trigger together and then relaxing one finger doesn't drop it.

const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")

signal object_grabbed(object)
signal object_dropped(object)

## The two controllers (set by the room).
@export var left_hand: XRController3D
@export var right_hand: XRController3D
## How close (meters) a controller must be to an object to grab it. Small
## objects are a few centimeters across, so this is generous on purpose.
@export var grab_radius: float = 0.14
## Controller actions that count as "grab", from openxr_action_map.tres.
@export var grab_actions: PackedStringArray = ["grip_click", "trigger_click"]
## The haptic action in openxr_action_map.tres, for a tap on grab and drop.
@export var haptic_action := "haptic"

## The object being carried, and the hand carrying it (one at a time).
var held: GrabbableObject = null
var holding_hand: XRController3D = null
## Where the object sits in the hand: its transform in the hand's own space.
var _in_hand := Transform3D()
## Grab buttons that are down, per hand.
var _down := {}


func _ready() -> void:
	for hand in [left_hand, right_hand]:
		if hand:
			hand.button_pressed.connect(_on_pressed.bind(hand))
			hand.button_released.connect(_on_released.bind(hand))


## Every drawn frame, not every physics tick: the headset draws faster than
## physics runs, and a held object must not lag behind the hand.
func _process(_delta: float) -> void:
	if held and holding_hand:
		held.global_transform = holding_hand.global_transform * _in_hand


func _on_pressed(action: String, hand: XRController3D) -> void:
	if not action in grab_actions:
		return
	var buttons: Array = _down.get(hand, [])
	if not buttons.has(action):
		buttons.append(action)
	_down[hand] = buttons
	try_grab_with(hand)


func _on_released(action: String, hand: XRController3D) -> void:
	if not action in grab_actions:
		return
	var buttons: Array = _down.get(hand, [])
	buttons.erase(action)
	_down[hand] = buttons
	if hand == holding_hand and buttons.is_empty():
		release()


## Picks up the object nearest the hand, if one is within grab_radius.
func try_grab_with(hand: XRController3D) -> GrabbableObject:
	if held or hand == null:
		return null
	var object := object_near(hand.global_position)
	if object and object.grab():
		held = object
		holding_hand = hand
		_in_hand = hand.global_transform.affine_inverse() * object.global_transform
		# Bring it to the hand: what gets judged on a drop is where the
		# object is, and small targets can't be hit with an offset.
		_in_hand.origin = Vector3.ZERO
		_tap(hand, 0.35)
		object_grabbed.emit(object)
		return object
	return null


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
	held = null
	holding_hand = null
	object.cancel_grab()


func release() -> void:
	if held == null:
		return
	var object := held
	var hand := holding_hand
	held = null
	holding_hand = null
	object.drop()
	# A firm tap when it snapped in, a light one when it went back.
	_tap(hand, 0.6 if object.is_installed else 0.15)
	object_dropped.emit(object)


func _tap(hand: XRController3D, strength: float) -> void:
	if hand and haptic_action != "" and hand.is_inside_tree():
		hand.trigger_haptic_pulse(haptic_action, 0.0, strength, 0.05, 0.0)
