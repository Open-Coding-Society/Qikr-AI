extends RigidBody3D
## Something the player can pick up and put down: a part, a label, a model.
##
## This node holds the logic and a simple collision shape, and the visual mesh
## is a child, so swapping in a better model only replaces that child. The
## node's origin is its snap point, so a SnapZone places it by matching
## transforms.
##
## The object never knows what is moving it. A grabber (the mouse, a
## controller) calls grab(), moves it, then calls drop(). SnapZones tell the
## object when it is over them; on drop() it asks one zone to judge it. One
## drop is one decision, even when a big object covers several zones.
##
## The lesson's data says what the object is: the lesson scene fills in
## `object_type`, `display_name` and `spec` from data/lessons.json.

## Emitted by drop(), before a zone judges the object.
signal dropped(object)
## Emitted when a SnapZone takes the object.
signal installed(object, zone)
## Emitted when the object leaves the zone it was in.
signal removed(object, zone)
## Emitted when a SnapZone turned the object away (a wrong place), just
## before it goes home. Its looks can use this to show the mistake.
signal turned_away(object, zone)

## What kind of thing this is. A SnapZone takes objects whose type is its own.
@export var object_type: StringName = &""
## The name shown to students.
@export var display_name: String = ""
## Hide the "Name" tag once the object is in its place (it would float over
## whatever it was put on).
@export var hide_name_when_installed := false

## Everything the lesson data says about it (LessonCatalog.object_spec).
var spec: Dictionary = {}

var is_held := false
var is_installed := false
## The SnapZone it is in (null when it isn't in one).
var installed_zone: Area3D = null
## Where it goes back to when it's dropped somewhere it doesn't belong.
var home_transform: Transform3D
## SnapZones it is over right now (they add and remove themselves).
var zones_under: Array[Area3D] = []


func _ready() -> void:
	# Kinematic: objects never fall or tumble. Dropping one outside a zone
	# sends it home, so nothing ends up on the floor out of reach.
	freeze = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	home_transform = global_transform
	add_to_group(&"grabbable")


## Gives the object its lesson data, and shows its name on a child Label3D
## called "Name" if it has one (or the spec's "label", when the words on the
## object should differ from what it is called in a sentence). A child
## Label3D called "Fact" gets the spec's "fact", shown only while the object
## is in its place.
func describe(new_spec: Dictionary) -> void:
	spec = new_spec
	object_type = StringName(str(new_spec.get("type", "")))
	display_name = str(new_spec.get("name", ""))
	var tag := get_node_or_null("Name") as Label3D
	if tag:
		var words := str(new_spec.get("label", display_name))
		tag.text = words.left(1).to_upper() + words.substr(1)
	var fact := get_node_or_null("Fact") as Label3D
	if fact:
		fact.text = str(new_spec.get("fact", ""))
		fact.visible = is_installed and fact.text != ""


func can_grab() -> bool:
	if is_held:
		return false
	# An installed object stays put, unless its zone lets it be pulled out.
	return not is_installed or (installed_zone != null and installed_zone.can_remove(self))


## Where a hand reaches for it: its origin, or a child Marker3D named
## GrabPoint, for a big object whose origin (its snap point) is at one edge.
func grab_position() -> Vector3:
	var point := get_node_or_null("GrabPoint") as Node3D
	return point.global_position if point else global_position


func grab() -> bool:
	if not can_grab():
		return false
	if is_installed:
		installed_zone.remove(self)
	is_held = true
	return true


## Lets go. The zone it is over gets to judge it; if none takes it, it goes
## home. A grabber that knows which zone was aimed at (the mouse) passes it.
func drop(aimed_zone: Area3D = null) -> void:
	if not is_held:
		return
	is_held = false
	dropped.emit(self)
	var zone := aimed_zone if aimed_zone else zone_for_drop()
	if zone:
		zone.judge(self)
	if not is_installed:
		return_home()


## The grab is called off: it goes back where it was and no zone judges it.
func cancel_grab() -> void:
	if not is_held:
		return
	is_held = false
	return_home()


## The one zone that decides about this drop, or null when over none: the
## nearest zone for this kind of object, else the nearest zone at all. So
## when zones overlap, the one that is about this object is the one that
## answers.
func zone_for_drop() -> Area3D:
	var own_kind := zones_under.filter(func(zone) -> bool: return zone.accepts == object_type and not zone.is_filled())
	var pool := own_kind if not own_kind.is_empty() else zones_under
	var best: Area3D = null
	for zone in pool:
		if best == null or _distance_to(zone) < _distance_to(best):
			best = zone
	return best


func _distance_to(zone: Area3D) -> float:
	return global_position.distance_to(zone.snap_transform().origin)


func return_home() -> void:
	global_transform = home_transform


## Puts the object somewhere new and makes that its home, still free to grab.
## Used by pass-through zones.
func move_home(at: Transform3D) -> void:
	global_transform = at
	home_transform = at


## Called by the SnapZone that took the object.
func install(zone: Area3D, at: Transform3D) -> void:
	global_transform = at
	is_installed = true
	installed_zone = zone
	var tag := get_node_or_null("Name") as Node3D
	if tag and hide_name_when_installed:
		tag.visible = false
	var fact := get_node_or_null("Fact") as Label3D
	if fact:
		fact.visible = fact.text != ""
	installed.emit(self, zone)


## Called by a removable SnapZone as the player pulls it out: free again,
## and still in the hand.
func pull_out() -> void:
	var zone := installed_zone
	is_installed = false
	installed_zone = null
	var tag := get_node_or_null("Name") as Node3D
	if tag:
		tag.visible = true
	var fact := get_node_or_null("Fact") as Label3D
	if fact:
		fact.visible = false
	if zone:
		removed.emit(self, zone)
