extends Node
## The laptop's grab layer: press on an object to pick it up, move the mouse
## to carry it, release to drop it.
##
## A held object stays at the distance it was picked up at and follows the
## mouse. When the mouse points at a SnapZone the object jumps to it, so
## things can be placed on a model at any depth with a flat mouse.
##
## With `click_to_place` on there is a second way: click an object (press
## and let go without dragging) and it stays picked up, following the mouse
## with no button held. The next click puts it where the mouse points: into
## the zone there, or back home when there is none.
##
## This is the only script that knows the mouse can grab. Objects and
## SnapZones only see grab() and drop(), so the controller grabber
## (vr_grabber.gd) replaces this node in the headset and nothing else changes.

const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")
const Aim := preload("res://scripts/input/aim.gd")

## Emitted when an object is picked up or let go.
signal object_grabbed(object)
signal object_dropped(object)

## The camera the mouse looks through.
@export var camera: Camera3D
## How far the mouse ray reaches (meters).
@export var reach: float = 6.0
## A zone for the held kind of object wins over the zone pointed at only
## when the two are this close (meters). Zones for different things often
## share a spot; a zone farther off is a different answer.
@export var same_spot := 0.2
## A click on an object keeps it picked up until the next click (the "Grab
## from afar" setting).
@export var click_to_place := true
## A press counts as a click when it is let go within this many seconds and
## this many pixels of where it went down. Anything else is a drag.
@export var click_time := 0.3
@export var click_slop := 10.0

var held: GrabbableObject = null
## The zone the mouse points at while carrying, or null.
var aimed_zone: Area3D = null
## True while the held object was clicked, not dragged: no button is down
## and the next click places it.
var picked := false

## The plane a held object is carried in: facing the camera, through the
## point where the object was picked up.
var _carry_plane := Plane()
var _pressed_at := 0
var _pressed_pos := Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press_at(event.position)
		else:
			let_go_at(event.position)
	elif event is InputEventMouseMotion and held:
		carry_to(event.position)


## The button went down: picks up what is there, or places the object that
## an earlier click picked up.
func press_at(screen_pos: Vector2) -> void:
	if picked:
		carry_to(screen_pos)
		release()
		return
	try_grab_at(screen_pos)


## The button came up: a click keeps the object picked up, a drag drops it.
func let_go_at(screen_pos: Vector2) -> void:
	if held == null or picked:
		return
	if click_to_place and was_click(screen_pos):
		picked = true
	else:
		release()


## True when the press that picked the object up was a click, not a drag.
func was_click(screen_pos: Vector2) -> bool:
	var seconds := (Time.get_ticks_msec() - _pressed_at) / 1000.0
	return seconds < click_time and screen_pos.distance_to(_pressed_pos) <= click_slop


## Picks up the object under a screen position, if there is one.
func try_grab_at(screen_pos: Vector2) -> GrabbableObject:
	if held or camera == null:
		return null
	var object := object_at(screen_pos)
	if object and object.grab():
		held = object
		picked = false
		_pressed_at = Time.get_ticks_msec()
		_pressed_pos = screen_pos
		var facing := -camera.global_transform.basis.z
		_carry_plane = Plane(facing, object.global_position)
		object_grabbed.emit(object)
		carry_to(screen_pos)
		return object
	return null


## Moves the held object to the zone the mouse points at, or else to where
## the mouse ray meets the carry plane.
func carry_to(screen_pos: Vector2) -> void:
	if held == null or camera == null:
		return
	var origin := camera.project_ray_origin(screen_pos)
	var direction := camera.project_ray_normal(screen_pos)
	aimed_zone = zone_at(origin, direction)
	if aimed_zone:
		held.global_position = aimed_zone.snap_transform().origin
		return
	var hit = _carry_plane.intersects_ray(origin, direction)
	if hit != null:
		held.global_position = hit


## The SnapZone the ray points at (see aim.gd), or null.
func zone_at(origin: Vector3, direction: Vector3) -> Area3D:
	return Aim.zone_on_ray(camera.get_world_3d().direct_space_state, origin, direction, reach, held, same_spot)


## Lets go without dropping it anywhere: it goes straight back home.
func cancel() -> void:
	if held == null:
		return
	var object := held
	held = null
	aimed_zone = null
	picked = false
	object.cancel_grab()


func release() -> void:
	if held == null:
		return
	var object := held
	var zone := aimed_zone
	held = null
	aimed_zone = null
	picked = false
	object.drop(zone)
	object_dropped.emit(object)


## The grabbable object under a screen position, or null.
func object_at(screen_pos: Vector2) -> GrabbableObject:
	return Aim.object_on_ray(camera.get_world_3d().direct_space_state, camera.project_ray_origin(screen_pos),
		camera.project_ray_normal(screen_pos), reach)
