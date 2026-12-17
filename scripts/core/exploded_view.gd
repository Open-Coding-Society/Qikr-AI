extends Node3D
## Pulls a model apart so each part can be looked at on its own, and puts it
## back together: a heart, an engine, a flower. A lesson scene adds one,
## lists the parts and how far each one goes, and a control (the lesson's
## "controls" in data/lessons.json) opens and closes it with set_value().
##
## Opening first dims the room around the player a little, then the parts
## launch outward one after another and settle. Closing runs it backward.
## It can be pressed again at any moment; the parts turn round where they are.
##
## Things that belong to a part ride along with it (`riders`): the slot its
## label goes in and the label once it is there, a place to drop something,
## a marker on a route. So everything the lesson built around the model
## still lines up when the model is in pieces.
##
## While it is open every part shows its name, and the part the player
## points at (the mouse, or the pointing controller) shows a line about what
## it does. The words come from the lesson's data, through describe().
##
## Parts are only ever moved by what this view adds, so a part can beat
## (scripts/core/pulse.gd) and fly apart at once.

const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")

## Emitted when it starts to open (true) or to close (false).
signal changed(open: bool)
## Emitted when the player points at another part ("" for none).
signal focused(part: String)

## The parts that move.
@export var parts: Array[NodePath] = []
## How far each part goes, in this node's own space (meters), in the same
## order as `parts`.
@export var offsets: PackedVector3Array = []
## Nodes that go wherever a part goes, and which part each one rides
## (its place in `parts`).
@export var riders: Array[NodePath] = []
@export var rides: PackedInt32Array = []
## Loose objects that may be resting on a rider (a blood drop set down in a
## chamber). One that is goes with it.
@export var carried: Array[NodePath] = []
## Shown only while the view is open, and hidden only while it is open.
@export var show_when_open: Array[NodePath] = []
@export var hide_when_open: Array[NodePath] = []
## Loose things put out of sight while the view is open, so only the parts
## are left to look at: an object that isn't in its place yet (it can't be
## grabbed meanwhile), a place that is still empty. One that is filled, or
## in the player's hand, stays. They come back when the view closes.
@export var put_away: Array[NodePath] = []
## Parts drawn see-through while the model is together, so what is inside
## shows (a heart's valves behind its walls), and solid once it is apart.
@export var see_through: Array[NodePath] = []
@export_range(0.0, 1.0) var see_through_alpha := 0.35
## The scripts/core/room.gd whose surroundings are dimmed, and by how much.
@export var room: NodePath
@export_range(0.0, 1.0) var dim := 0.4
## Seconds the dimming takes, before the parts move.
@export var dim_time := 0.4
## Seconds one part takes to fly out, and the gap between one part setting
## off and the next.
@export var open_time := 1.0
@export var stagger := 0.02
## How far past its place a part swings before it settles (0 is none).
@export var overshoot := 0.7
## How near the player's aim has to pass a part's middle to pick it (meters).
@export var focus_reach := 0.16

## Names nearer each other than this (meters) would overlap: only one shows.
@export var name_gap := 0.16

## True from the moment it is told to open.
var is_open := false
## How far apart the parts are right now: 0 together, 1 fully apart.
var amount := 0.0
## The part being pointed at ("" for none).
var focus := ""
## The gentler show: slower, all parts together, no overshoot, less dimming.
var gentle := false
## Set by a test in place of the mouse or the controller: [origin, direction].
var aim_override: Array = []

var _parts: Array[Node3D] = []
var _riders: Array = []
var _applied: Array[Vector3] = []
var _centers: Array[Vector3] = []
var _carried: Array[GrabbableObject] = []
var _clock := 0.0
var _was: Dictionary = {}
var _words: Dictionary = {}
var _locked_words := ""
var _known: Dictionary = {}
var _names: Array[Label3D] = []
var _abouts: Array[Label3D] = []
## [mesh, surface, see-through material] for every see-through surface.
var _glass: Array = []
var _heights: Array[float] = []
## What is put away right now: node -> its collision layer before.
var _away: Dictionary = {}
var _since_tidy := 0.0


func _ready() -> void:
	add_to_group(&"motion")
	add_to_group(&"views")
	for i in parts.size():
		var part := get_node_or_null(parts[i]) as Node3D
		if part == null:
			push_warning("ExplodedView %s: there is no part at %s" % [name, parts[i]])
		_parts.append(part)
		_riders.append([])
		_applied.append(Vector3.ZERO)
		_centers.append(_center_of(part) if part else Vector3.ZERO)
		_heights.append(_height)
		_names.append(null)
		_abouts.append(null)
	for i in riders.size():
		var rider := get_node_or_null(riders[i]) as Node3D
		var on: int = rides[i] if i < rides.size() else -1
		if rider and on >= 0 and on < _riders.size():
			_riders[on].append(rider)
		else:
			push_warning("ExplodedView %s: rider %s has no part to ride" % [name, riders[i]])
	for path in carried:
		var object := get_node_or_null(path) as GrabbableObject
		if object:
			_carried.append(object)
	for path in see_through:
		var node := get_node_or_null(path)
		if node == null:
			continue
		var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
		if node is MeshInstance3D:
			meshes.append(node)
		for mesh in meshes:
			for surface in mesh.get_surface_override_material_count():
				var material := mesh.get_active_material(surface) as BaseMaterial3D
				if material == null:
					continue
				var glass: BaseMaterial3D = material.duplicate()
				glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				glass.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
				_glass.append([mesh, surface, glass])
	var saves := get_node_or_null("/root/SaveService")
	if saves:
		set_gentle(str(saves.setting("motion", "full")) == "gentle")
	_show_glass()
	set_process(false)


func set_gentle(on: bool) -> void:
	gentle = on


## How many parts it found to move.
func part_count() -> int:
	return _parts.filter(func(part) -> bool: return part != null).size()


## Opens (1) or closes (0) the view. With `now` it is there at once.
func set_value(new_value: float, now := false) -> void:
	var open := new_value >= 0.5
	if open != is_open:
		is_open = open
		if open:
			_swap_shown(true)
		changed.emit(open)
	if now:
		_clock = _length() if is_open else 0.0
		_apply()
		_settle()
		set_process(is_open)
	else:
		set_process(true)


func toggle() -> void:
	set_value(0.0 if is_open else 1.0)


## The words for each part: part node name -> {name, about}. `locked` is the
## line shown for a part the lesson hasn't let the player name yet.
func describe(words: Dictionary, locked := "") -> void:
	_words = words
	_locked_words = locked
	for i in _parts.size():
		if _parts[i] == null or not words.has(part_key(i)) or _names[i] != null:
			continue
		_names[i] = _make_label(40, 12)
		_abouts[i] = _make_label(32, 10)
		_abouts[i].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_abouts[i].width = 560.0
		_abouts[i].vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_write_names()


## Which parts the player may be told the name of: part node name -> bool.
## A part that isn't listed is known.
func set_known(known: Dictionary) -> void:
	_known = known
	_write_names()


## What a part's name tag says right now ("" when it has none).
func name_shown(part: String) -> String:
	for i in _parts.size():
		if _parts[i] and part_key(i) == part and _names[i]:
			return _names[i].text
	return ""


## Tells the view that something else showed or hid one of the nodes it
## shows or hides itself, so closing puts back what the lesson wants.
func note_shown(node: Node, on: bool) -> void:
	if _was.has(node):
		_was[node] = on
		node.visible = on != _hides(node)


## Seconds a full opening takes.
func _length() -> float:
	var count := maxi(_parts.size(), 1)
	return dim_time + _fly_time() + _gap() * (count - 1)


func _fly_time() -> float:
	return open_time * (1.8 if gentle else 1.0)


func _gap() -> float:
	return 0.0 if gentle else stagger


func _process(delta: float) -> void:
	var target := _length() if is_open else 0.0
	if _clock != target:
		_clock = move_toward(_clock, target, delta)
		_apply()
	if is_open:
		_point()
		# Something put down or picked up while it is open is tidied too.
		_since_tidy += delta
		if _since_tidy >= 0.25:
			_since_tidy = 0.0
			_tidy()
	_settle()


## Stops the frame-by-frame work once closed and still.
func _settle() -> void:
	if is_open or _clock > 0.0:
		return
	_swap_shown(false)
	_set_focus("")
	set_process(false)


## Puts every part, and what rides on it, where the clock says.
func _apply() -> void:
	var around := get_node_or_null(room)
	if around and around.has_method("set_dim"):
		var darker := clampf(_clock / dim_time, 0.0, 1.0) if dim_time > 0.0 else float(_clock > 0.0)
		around.set_dim(dim * darker * (0.6 if gentle else 1.0))
	var total := 0.0
	var frame := global_basis if is_inside_tree() else basis
	for i in _parts.size():
		var along := clampf((_clock - dim_time - _gap() * i) / maxf(_fly_time(), 0.001), 0.0, 1.0)
		total += along
		var part := _parts[i]
		if part == null or not is_instance_valid(part) or i >= offsets.size():
			continue
		var target: Vector3 = frame * (offsets[i] * _ease(along))
		var step := target - _applied[i]
		if step == Vector3.ZERO:
			continue
		_applied[i] = target
		part.global_position += step
		for rider in _riders[i]:
			_move_rider(rider, step)
	amount = total / maxi(_parts.size(), 1)
	_show_glass()
	_place_names()


func _move_rider(rider: Node3D, step: Vector3) -> void:
	if not is_instance_valid(rider):
		return
	if rider.has_method("snap_transform"):
		# A loose object set down on this place goes with it.
		var at: Vector3 = rider.snap_transform().origin
		for object in _carried:
			if is_instance_valid(object) and not object.is_held and not object.is_installed and object.global_position.distance_to(at) < 0.03:
				object.global_position += step
				object.home_transform.origin += step
	rider.global_position += step
	if "installed_objects" in rider:
		for object in rider.installed_objects:
			if is_instance_valid(object):
				object.global_position += step


## Draws the see-through parts as clear as the view is closed.
func _show_glass() -> void:
	var solid := amount >= 0.999 or see_through_alpha >= 1.0
	for entry in _glass:
		var mesh: MeshInstance3D = entry[0]
		if not is_instance_valid(mesh):
			continue
		var glass: BaseMaterial3D = entry[2]
		glass.albedo_color.a = lerpf(see_through_alpha, 1.0, amount)
		mesh.set_surface_override_material(entry[1], null if solid else glass)


## Out fast, a little too far, then back to rest. The gentle show only eases.
func _ease(along: float) -> float:
	if gentle or overshoot <= 0.0:
		return along * along * (3.0 - 2.0 * along)
	var back := along - 1.0
	return 1.0 + (overshoot + 1.0) * back * back * back + overshoot * back * back


func _hides(node: Node) -> bool:
	return hide_when_open.any(func(path) -> bool: return get_node_or_null(path) == node)


## Shows and hides what only belongs to the open view (true), or puts back
## what was there before (false).
func _swap_shown(open: bool) -> void:
	for list in [show_when_open, hide_when_open]:
		for path in list:
			var node := get_node_or_null(path) as Node3D
			if node == null:
				continue
			if open:
				# Opened again before it had finished closing, what it was
				# before the first opening still stands.
				if not _was.has(node):
					_was[node] = node.visible
				node.visible = list == show_when_open
			elif _was.has(node):
				node.visible = _was[node]
	if not open:
		_was.clear()
	_tidy()


## Puts away the loose things that aren't in use, or brings them back.
func _tidy() -> void:
	for path in put_away:
		var node := get_node_or_null(path) as Node3D
		if node == null:
			continue
		var in_use := false
		if node is GrabbableObject:
			in_use = node.is_installed or node.is_held
		elif node.has_method("is_filled"):
			in_use = node.is_filled()
		var away := is_open and not in_use
		if away and not _away.has(node):
			_away[node] = node.collision_layer if "collision_layer" in node else 0
			node.visible = false
			if "collision_layer" in node:
				node.collision_layer = 0
		elif not away and _away.has(node):
			node.visible = true
			if "collision_layer" in node:
				node.collision_layer = _away[node]
			_away.erase(node)


var _height := 0.0


## The middle of a part's meshes, in the part's own space (and how tall
## they are, left in `_height`).
func _center_of(part: Node3D) -> Vector3:
	var meshes: Array = part.find_children("*", "MeshInstance3D", true, false)
	if part is MeshInstance3D:
		meshes.append(part)
	var box := AABB()
	var first := true
	var inverse := part.global_transform.affine_inverse() if part.is_inside_tree() else Transform3D()
	for mesh in meshes:
		if mesh.mesh == null:
			continue
		var placed: Transform3D = inverse * mesh.global_transform if mesh.is_inside_tree() else Transform3D()
		var one: AABB = placed * mesh.mesh.get_aabb()
		box = one if first else box.merge(one)
		first = false
	_height = 0.0 if first else (part.global_basis * Vector3(0, box.size.y, 0)).length() if part.is_inside_tree() else box.size.y
	return Vector3.ZERO if first else box.get_center()


## What a part is called in the lesson's data: its node's name in
## snake_case, so "RightAtrium" and "right_atrium" are the same part.
func part_key(index: int) -> String:
	return String(_parts[index].name).to_snake_case() if _parts[index] and is_instance_valid(_parts[index]) else ""


## Where a part's middle is now, in the world.
func part_center(index: int) -> Vector3:
	var part := _parts[index]
	return part.global_transform * _centers[index] if part and is_instance_valid(part) else global_position


func _make_label(text_size: int, outline: int) -> Label3D:
	var label := Label3D.new()
	label.font_size = text_size
	label.pixel_size = 0.0009
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_size = outline
	label.modulate = Color("#F4F6FB")
	label.outline_modulate = Color("#141821")
	label.visible = false
	label.top_level = true
	add_child(label)
	return label


func _write_names() -> void:
	for i in _parts.size():
		if _names[i] == null:
			continue
		var key := part_key(i)
		var known: bool = _known.get(key, true)
		var words: Dictionary = _words.get(key, {})
		_names[i].text = str(words.get("name", key)) if known else "?"
		_abouts[i].text = str(words.get("about", "")) if known else _locked_words


func _place_names() -> void:
	var showing := amount > 0.5
	for i in _parts.size():
		if _names[i] == null:
			continue
		var picked := focus != "" and part_key(i) == focus
		# A part the player hasn't named yet shows nothing until pointed at.
		_names[i].visible = showing and (picked or _known.get(part_key(i), true))
		_abouts[i].visible = showing and picked and _abouts[i].text != ""
		if not showing:
			continue
		var at := part_center(i)
		at.y += _heights[i] / 2.0 + 0.05
		_names[i].global_position = at
		# Where names would sit on top of each other, only the first shows
		# (and the one pointed at).
		if _names[i].visible and not picked:
			for other in i:
				if _names[other] and _names[other].visible and _names[other].global_position.distance_to(at) < name_gap:
					_names[i].visible = false
					break
		_names[i].scale = Vector3.ONE * (1.2 if picked else 1.0)
		_abouts[i].global_position = at
		_abouts[i].offset = Vector2(0, -_abouts[i].font_size * 1.8)


## Where the player is pointing: [origin, direction], or [] when nowhere.
func _aim() -> Array:
	if not aim_override.is_empty():
		return aim_override
	if not is_inside_tree():
		return []
	var around := get_node_or_null(room)
	if around and around.get("in_vr"):
		var hand: Node3D = around.pointer.hand if around.get("pointer") else null
		return [hand.global_position, -hand.global_basis.z.normalized()] if hand else []
	var view := get_viewport().get_camera_3d()
	if view == null:
		return []
	var mouse := get_viewport().get_mouse_position()
	return [view.project_ray_origin(mouse), view.project_ray_normal(mouse)]


## Picks the part whose middle the player's aim passes nearest.
func _point() -> void:
	var aim := _aim()
	if aim.is_empty() or amount < 0.5:
		_set_focus("")
		return
	var origin: Vector3 = aim[0]
	var direction: Vector3 = aim[1]
	var best := ""
	var nearest := focus_reach
	for i in _parts.size():
		if _names[i] == null:
			continue
		var to_part := part_center(i) - origin
		var ahead := to_part.dot(direction)
		if ahead <= 0.0:
			continue
		var off := (to_part - direction * ahead).length()
		if off < nearest:
			nearest = off
			best = part_key(i)
	_set_focus(best)


func _set_focus(part: String) -> void:
	if part == focus:
		return
	focus = part
	_place_names()
	focused.emit(part)
