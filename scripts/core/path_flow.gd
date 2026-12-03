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
## It only runs while it is visible.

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


func _ready() -> void:
	var points := PackedVector3Array()
	for path in route:
		var place := get_node_or_null(path) as Node3D
		if place == null:
			push_warning("PathFlow %s: there is no place at %s" % [name, path])
			continue
		points.append(to_local(place.global_position) if is_inside_tree() else place.position)
	set_points(points)
	var beater := get_node_or_null(beat_with)
	if beater and beater.has_signal("beat"):
		beater.beat.connect(func() -> void: _push = 1.0)
	elif not beat_with.is_empty():
		push_warning("PathFlow %s: nothing with a beat at %s" % [name, beat_with])
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


## Sets the route from points in this node's own space, and makes the beads.
func set_points(points: PackedVector3Array) -> void:
	_curve = Curve3D.new()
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
	_make_beads()
	_place_beads()


## Where a bead is after travelling `distance` meters along the route, in
## this node's own space. The route repeats, so any distance has a place.
func position_at(distance: float) -> Vector3:
	if length <= 0.0:
		return Vector3.ZERO
	return _curve.sample_baked(fposmod(distance, length))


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
	if beat_with.is_empty() or surge <= 0.0:
		return speed * pace
	# A push starts at six times the speed and fades in a third of a
	# second, so with a beat a second the average stays `speed`. A faster
	# beat moves more, as a faster heart does.
	return speed * pace * ((1.0 - surge) + surge * 6.0 * _push)


func _process(delta: float) -> void:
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
		_beads[i].material_override = _materials[1] if color_at(distance) == color_after and _change_distance >= 0.0 else _materials[0]
