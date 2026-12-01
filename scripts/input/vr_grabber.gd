extends Node
## The headset's grab layer: hold the grip (or trigger) with a controller
## near an object to pick it up, move your hand to carry it, let go to drop.
##
## The twin of mouse_grabber.gd: the same signals and the same `held`, and it
## only calls grab() and drop(), so lessons work the same with either.

const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")

signal object_grabbed(object)
signal object_dropped(object)

## The two controllers (set by the room).
@export var left_hand: XRController3D
@export var right_hand: XRController3D
## How close (meters) a controller must be to an object to grab it. Small
## objects are a few centimeters across, so this is generous on purpose.
@export var grab_radius: float = 0.12
## Controller actions that count as "grab", from openxr_action_map.tres.
@export var grab_actions: PackedStringArray = ["grip_click", "trigger_click"]

## The object being carried, and the hand carrying it (one at a time).
var held: GrabbableObject = null
var holding_hand: XRController3D = null
## The object's offset from the hand when it was picked up, so it doesn't jump.
var _offset := Vector3.ZERO


func _ready() -> void:
	for hand in [left_hand, right_hand]:
		if hand:
			hand.button_pressed.connect(_on_pressed.bind(hand))
			hand.button_released.connect(_on_released.bind(hand))


func _physics_process(_delta: float) -> void:
	if held and holding_hand:
		held.global_position = holding_hand.global_position + _offset


func _on_pressed(action: String, hand: XRController3D) -> void:
	if action in grab_actions:
		try_grab_with(hand)


func _on_released(action: String, hand: XRController3D) -> void:
	if action in grab_actions and hand == holding_hand:
		release()


## Picks up the object nearest the hand, if one is within grab_radius.
func try_grab_with(hand: XRController3D) -> GrabbableObject:
	if held or hand == null:
		return null
	var object := object_near(hand.global_position)
	if object and object.grab():
		held = object
		holding_hand = hand
		_offset = object.global_position - hand.global_position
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
	held = null
	holding_hand = null
	object.drop()
	object_dropped.emit(object)
