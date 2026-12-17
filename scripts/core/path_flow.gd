extends Node3D
## Beads that travel a route again and again: blood through a heart, current
## round a circuit, water down a river. A lesson scene adds one, lists the
## places the route goes through, and shows it when the student has earned
## it (a step's "show" effect).
##
## The beads change color at one place on the route (`change_at`), follow a
## smooth line through the places, shrink in at the start and out at the
## end, and can surge with a beat (`beat_with`, a scripts/core/pulse.gd) the
## way blood moves in pushes, not as a steady stream.
##
## With `follow` set to a scripts/core/cycle.gd the beads move as one of the
## cycle's tracks says: blood through a valve only while the valve is open.
## With `live` the route is read again whenever its places move (a model
## pulled apart by scripts/core/exploded_view.gd).
##
## It only runs while it is visible.

const Cycle := preload("res://scripts/core/cycle.gd")

## The places the route goes through, in order. Their positions are read
## once, when the scene opens.
@export var route: Array[NodePath] = []
## How many beads are on the route at once.
@export var count := 9
## Meters a bead travels each second, on average.
@export var speed := 0.3
## A bead's radius, in meters.
@export var size := 0.024
## The beads' color from the start of the route...
@export var color := Color("#3B82F6")
## ...and from the place numbered `change_at` on (0 is the first place).
## Below zero, they never change.
@export var color_after := Color("#E5484D")
@export var change_at := -1
## A node with a `beat` signal. Each beat pushes the beads forward.
@export var beat_with: NodePath
## How much of the movement comes in pushes (0 is steady, 1 is all pushes).
@export_range(0.0, 1.0) var surge := 0.7
## A scripts/core/cycle.gd to keep time with, and the track that says how
## fast the beads move at each moment (1 is fastest, 0 is still). Over a
## whole cycle they still average `speed`.
@export var follow: NodePath
@export var track := ""
## Follow the route's places when they move.
@export var live := false
## Multiplies the speed; a lesson changes it to speed the flow up or down.
var pace := 1.0

## How long the route is, in meters.
var length := 0.0

var _curve := Curve3D.new()
var _beads: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _change_distance := -1.0
var _travelled := 0.0
var _push := 0.0
var _places: Array[Node3D] = []
var _points := PackedVector3Array()
var _cycle: Cycle = null
var _moving := false


func _ready() -> void:
	var points := PackedVector3Array()
	for path in route:
		var place := get_node_or_null(path) as Node3D
		if place == null:
			push_warning("PathFlow %s: there is no place at %s" % [name, path])
			continue
		_places.append(place)
	set_points(_read_places())
	if not follow.is_empty():
		_cycle = get_node_or_null(follow) as Cycle
		if _cycle == null:
			push_warning("PathFlow %s: there is no cycle at %s" % [name, follow])
	var beater := get_node_or_null(beat_with)
	if beater and beater.has_signal("beat"):
		beater.beat.connect(func() -> void: _push = 1.0)
	elif not beat_with.is_empty():
		push_warning("PathFlow %s: nothing with a beat at %s" % [name, beat_with])
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


## Sets the route from points in this node's own space, and makes the beads.
func set_points(points: PackedVector3Array) -> void:
	_points = points
	_curve = Curve3D.new()
	# The beads are round, so the curve needn't know which way is up.
	_curve.up_vector_enabled = false
	_curve.bake_interval = 0.02
	for i in points.size():
		# Leaning each corner toward its neighbors rounds the route off.
		var before := points[maxi(i - 1, 0)]
		var after := points[mini(i + 1, points.size() - 1)]
		var lean := (after - before) / 6.0
		_curve.add_point(points[i], -lean, lean)
	length = _curve.get_baked_length() if points.size() > 1 else 0.0
	_change_distance = -1.0
	if change_at >= 0 and change_at < points.size() and length > 0.0:
		_change_distance = _curve.get_closest_offset(points[change_at])
	if _beads.size() != (count if length > 0.0 else 0):
		_make_beads()
	_place_beads()


## Where the route's places are now, in this node's own space.
func _read_places() -> PackedVector3Array:
	var points := PackedVector3Array()
	for place in _places:
		if is_instance_valid(place):
			points.append(to_local(place.global_position) if is_inside_tree() else place.position)
	return points


## Where a bead is after travelling `distance` meters along the route, in
## this node's own space. The route repeats, so any distance has a place.
func position_at(distance: float) -> Vector3:
	if length <= 0.0:
		return Vector3.ZERO
	if _moving:
		return _along_lines(fposmod(distance, length) / length)
	return _curve.sample_baked(fposmod(distance, length))


## Where a bead is a share of the way (0 to 1) along straight lines through
## the route's places. Used while the places are moving: it costs almost
## nothing, where rounding the route off again every frame does not.
func _along_lines(share: float) -> Vector3:
	if _points.size() < 2:
		return _points[0] if _points.size() == 1 else Vector3.ZERO
	var total := 0.0
	for i in range(1, _points.size()):
		total += _points[i - 1].distance_to(_points[i])
	var left := share * total
	for i in range(1, _points.size()):
		var span := _points[i - 1].distance_to(_points[i])
		if left <= span or i == _points.size() - 1:
			return _points[i - 1].lerp(_points[i], clampf(left / span, 0.0, 1.0) if span > 0.0 else 0.0)
		left -= span
	return _points[_points.size() - 1]


## The color a bead has at that distance.
func color_at(distance: float) -> Color:
	if _change_distance < 0.0 or length <= 0.0:
		return color
	return color_after if fposmod(distance, length) >= _change_distance else color


## How big a bead is at that distance: 0 at the two ends, 1 in between.
func size_at(distance: float) -> float:
	if length <= 0.0:
		return 0.0
	var along := fposmod(distance, length) / length
	return clampf(minf(along, 1.0 - along) / 0.06, 0.0, 1.0)


## How fast the beads move right now, in meters a second: steady when
## nothing beats, in pushes when something does.
func speed_now() -> float:
	if _cycle:
		var usual := _cycle.mean(track)
		var share := _cycle.value(track) / usual if usual > 0.0 else 1.0
		# The gentle show moves the same way, slower.
		return speed * pace * share * (0.6 if _cycle.gentle else 1.0)
	if beat_with.is_empty() or surge <= 0.0:
		return speed * pace
	# A push starts at six times the speed and fades in a third of a
	# second, so with a beat a second the average stays `speed`. A faster
	# beat moves more, as a faster heart does.
	return speed * pace * ((1.0 - surge) + surge * 6.0 * _push)


func _process(delta: float) -> void:
	if live:
		# While the places move the beads follow straight lines between
		# them; the smooth route is made again once, when they come to rest.
		var now := _read_places()
		if now != _points:
			_points = now
			_moving = true
		elif _moving:
			_moving = false
			set_points(now)
	_travelled += speed_now() * delta
	_push = maxf(_push - delta * 3.0, 0.0)
	_place_beads()


func _on_visibility_changed() -> void:
	set_process(is_visible_in_tree() and length > 0.0)


func _make_beads() -> void:
	for bead in _beads:
		bead.free()
	_beads.clear()
	if length <= 0.0:
		return
	if _materials.is_empty():
		for shade in [color, color_after]:
			var material := StandardMaterial3D.new()
			material.albedo_color = shade
			material.roughness = 0.35
			material.emission_enabled = true
			material.emission = shade
			material.emission_energy_multiplier = 0.35
			_materials.append(material)
	var ball := SphereMesh.new()
	ball.radius = size
	ball.height = size * 2.0
	ball.radial_segments = 12
	ball.rings = 6
	for i in count:
		var bead := MeshInstance3D.new()
		bead.mesh = ball
		bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bead)
		_beads.append(bead)


func _place_beads() -> void:
	for i in _beads.size():
		var distance := _travelled + length * float(i) / float(_beads.size())
		_beads[i].position = position_at(distance)
		_beads[i].scale = Vector3.ONE * maxf(size_at(distance), 0.001)
		var material := _materials[1] if _change_distance >= 0.0 and color_at(distance) == color_after else _materials[0]
		if _beads[i].material_override != material:
			_beads[i].material_override = material
