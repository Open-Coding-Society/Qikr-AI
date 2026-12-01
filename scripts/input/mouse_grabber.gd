extends Node
## The laptop's grab layer: press on an object to pick it up, move the mouse
## to carry it, release to drop it.
##
## A held object stays at the distance it was picked up at and follows the
## mouse. When the mouse points at a SnapZone the object jumps to it, so
## things can be placed on a model at any depth with a flat mouse.
##
## This is the only script that knows the mouse can grab. Objects and
## SnapZones only see grab() and drop(), so the controller grabber
## (vr_grabber.gd) replaces this node in the headset and nothing else changes.

const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")

## Emitted when an object is picked up or let go.
signal object_grabbed(object)
signal object_dropped(object)

## The camera the mouse looks through.
@export var camera: Camera3D
## How far the mouse ray reaches (meters).
@export var reach: float = 6.0
## A zone for the held kind of object wins over the zone in front of it only
## when it is this close behind (meters). Zones for different things often
## share a spot; a zone far behind is a different answer.
@export var same_spot := 0.2

var held: GrabbableObject = null
## The zone the mouse points at while carrying, or null.
var aimed_zone: Area3D = null

## The plane a held object is carried in: facing the camera, through the
## point where the object was picked up.
var _carry_plane := Plane()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			try_grab_at(event.position)
		else:
			release()
	elif event is InputEventMouseMotion and held:
		carry_to(event.position)


## Picks up the object under a screen position, if there is one.
func try_grab_at(screen_pos: Vector2) -> GrabbableObject:
	if held or camera == null:
		return null
	var object := object_at(screen_pos)
	if object and object.grab():
		held = object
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


## The nearest SnapZone the ray passes through that isn't part of the held
## object, or null.
func zone_at(origin: Vector3, direction: Vector3) -> Area3D:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * reach)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var skipped: Array[RID] = []
	var first: Area3D = null
	var first_at := Vector3.ZERO
	for i in 12:
		query.exclude = skipped
		var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			break
		var zone := hit.collider as Area3D
		if zone and zone.has_method("snap_transform") and not (held and held.is_ancestor_of(zone)) and not zone.is_filled():
			if first == null:
				first = zone
				first_at = hit.position
				if held == null or zone.accepts == held.object_type:
					return zone
			elif zone.accepts == held.object_type and hit.position.distance_to(first_at) <= same_spot:
				return zone
			elif hit.position.distance_to(first_at) > same_spot:
				break
		skipped.append(hit.rid)
	return first


## Lets go without dropping it anywhere: it goes straight back home.
func cancel() -> void:
	if held == null:
		return
	var object := held
	held = null
	aimed_zone = null
	object.cancel_grab()


func release() -> void:
	if held == null:
		return
	var object := held
	var zone := aimed_zone
	held = null
	aimed_zone = null
	object.drop(zone)
	object_dropped.emit(object)


## The grabbable object under a screen position, or null.
func object_at(screen_pos: Vector2) -> GrabbableObject:
	var origin := camera.project_ray_origin(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(screen_pos) * reach)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	var object := (hit.collider as GrabbableObject) if hit else null
	return object if object and object.can_grab() else null
