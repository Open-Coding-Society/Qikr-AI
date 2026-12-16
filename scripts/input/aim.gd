extends RefCounted
## What a ray points at: the object it would pick up, and the SnapZone a
## carried object would go in. The mouse and the controllers both aim with
## these, so pointing works the same with either.

const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")


## The grabbable object a ray hits first, or null. Anything solid in front
## of it (a panel, the model) blocks the ray.
static func object_on_ray(space: PhysicsDirectSpaceState3D, origin: Vector3, direction: Vector3, reach: float) -> GrabbableObject:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction.normalized() * reach)
	var hit := space.intersect_ray(query)
	var object := (hit.collider as GrabbableObject) if hit else null
	return object if object and object.can_grab() else null


## The SnapZone a ray points at, or null: of the zones it passes through
## that aren't part of the held object and aren't full, the one whose snap
## point the ray comes closest to. Zones are boxes nobody can see, and from
## the side a ray often clips a neighbor on its way to the place it is aimed
## at, so the first box hit is not the answer.
##
## Zones for different things often share a spot. There, a zone for the held
## kind of object wins when the ray enters it within `same_spot` meters of
## where it enters the one aimed at. A zone farther off is a different
## answer, and stays one.
static func zone_on_ray(space: PhysicsDirectSpaceState3D, origin: Vector3, direction: Vector3, reach: float,
		held: GrabbableObject = null, same_spot := 0.2) -> Area3D:
	var toward := direction.normalized()
	var query := PhysicsRayQueryParameters3D.create(origin, origin + toward * reach)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var skipped: Array[RID] = []
	var zones: Array[Area3D] = []
	var entered: Array[Vector3] = []
	for i in 16:
		query.exclude = skipped
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		var zone := hit.collider as Area3D
		if zone and zone.has_method("snap_transform") and not (held and held.is_ancestor_of(zone)) and not zone.is_filled():
			zones.append(zone)
			entered.append(hit.position)
		skipped.append(hit.rid)
	var best := -1
	var best_off := INF
	for i in zones.size():
		var to_snap: Vector3 = zones[i].snap_transform().origin - origin
		var off: float = (to_snap - toward * to_snap.dot(toward)).length()
		if off < best_off:
			best = i
			best_off = off
	if best < 0:
		return null
	if held == null or zones[best].accepts == held.object_type:
		return zones[best]
	for i in zones.size():
		if zones[i].accepts == held.object_type and entered[i].distance_to(entered[best]) <= same_spot:
			return zones[i]
	return zones[best]
