extends Node
## Makes nodes swell and relax in a steady rhythm: a heartbeat, a glow, an
## arrow that nudges forward. A lesson scene adds one and lists what moves.
##
## Each beat, every target grows to `amount` times its size and settles
## back. Targets can beat one after another (`stagger`), and the rest of the
## period is a pause, so two groups with different `delay`s make a two-part
## beat.
##
## With `follow` set to a scripts/core/cycle.gd it keeps no time of its own:
## how far into the beat it is comes from one of the cycle's tracks, so many
## pulses stay in step with each other and with everything else on the cycle.
##
## A target can also turn (`swing`, a valve's flap), and a modeled part that
## has a shape key named `shape_key` is morphed with it and not scaled.
##
## Only the listed nodes are moved, and only by as much as the beat adds, so
## something else (scripts/core/exploded_view.gd) can move them too. Put the
## things that must stay put (snap zones, labels) beside them, not under them.

const Cycle := preload("res://scripts/core/cycle.gd")

## The nodes that beat.
@export var targets: Array[NodePath] = []
## How big a target gets at the top of a beat (1.0 is its own size).
@export var amount := 1.08
## Seconds from one beat to the next.
@export var period := 1.0
## Seconds the swell and the settle take together.
@export var beat_time := 0.35
## Seconds before the first beat, to offset one Pulse from another.
@export var delay := 0.0
## Seconds between one target's beat and the next one's.
@export var stagger := 0.0
## Moves a target this far along its own up axis at the top of a beat (meters).
@export var nudge := 0.0
## Swell about the middle of each target's mesh, not about its origin. For
## parts of an imported model, whose origins are all at the model's center.
@export var about_center := false
## A scripts/core/cycle.gd to keep time with, and which of its tracks says
## how far into the beat this is. Then `period`, `beat_time`, `delay` and
## `stagger` aren't used.
@export var follow: NodePath
@export var track := ""
## Turns a target this many degrees about its own axes at the top of a beat.
@export var swing := Vector3.ZERO
## A shape key to drive from 0 to 1 on targets that have it. They are then
## left their own size: the model does the moving.
@export var shape_key := ""

## Runs the whole rhythm faster (above 1) or slower: 2 beats twice as often,
## with each beat taking half as long. A scripts/core/tempo.gd sets it.
var rate := 1.0
## How far into the beat the targets are right now (0 at rest, 1 at the top).
var strength := 0.0

## Emitted at the start of every beat, for anything that keeps time with it
## (a sound, a counter).
signal beat

var _nodes: Array[Node3D] = []
var _rest_basis: Array[Basis] = []
var _centers: Array[Vector3] = []
var _moved: Array[Vector3] = []
var _keys: PackedInt32Array = []
var _time := 0.0
var _beats := 0
var _cycle: Cycle = null
var _rising := false


func _ready() -> void:
	for path in targets:
		var node := get_node_or_null(path) as Node3D
		if node:
			_nodes.append(node)
			_rest_basis.append(node.basis)
			_moved.append(Vector3.ZERO)
			var center := Vector3.ZERO
			if about_center and node is MeshInstance3D and node.mesh:
				center = node.mesh.get_aabb().get_center()
			_centers.append(center)
			var key := -1
			if shape_key != "" and node is MeshInstance3D:
				key = node.find_blend_shape_by_name(shape_key)
			_keys.append(key)
		else:
			push_warning("Pulse %s: there is no node at %s, so it won't beat" % [name, path])
	if not follow.is_empty():
		_cycle = get_node_or_null(follow) as Cycle
		if _cycle == null:
			push_warning("Pulse %s: there is no cycle at %s, so it keeps its own time" % [name, follow])
	_time = -delay
	set_process(not _nodes.is_empty())


func _process(delta: float) -> void:
	if _cycle:
		strength = _cycle.value(track) * (0.5 if _cycle.gentle else 1.0)
		var rising := _cycle.value(track) > 0.1
		if rising and not _rising:
			beat.emit()
		_rising = rising
		for i in _nodes.size():
			_pose(i, strength)
		return
	_time += delta * rate
	if _time >= 0.0 and period > 0.0 and int(_time / period) + 1 > _beats:
		_beats = int(_time / period) + 1
		beat.emit()
	strength = beat_strength(_time)
	for i in _nodes.size():
		_pose(i, beat_strength(_time - stagger * i))


## Puts one target where it is `how_far` into a beat.
func _pose(i: int, how_far: float) -> void:
	var node := _nodes[i]
	if not is_instance_valid(node):
		return
	if _keys[i] >= 0:
		(node as MeshInstance3D).set_blend_shape_value(_keys[i], how_far)
		return
	var size := lerpf(1.0, amount, how_far)
	var turned := _rest_basis[i]
	if swing != Vector3.ZERO:
		var by := swing * how_far
		turned = turned * Basis.from_euler(Vector3(deg_to_rad(by.x), deg_to_rad(by.y), deg_to_rad(by.z)))
	node.basis = turned * Basis.from_scale(Vector3.ONE * size)
	var move := Vector3.ZERO
	if _centers[i] != Vector3.ZERO:
		# Keep the mesh's middle where it was while the node scales.
		move += _rest_basis[i] * _centers[i] * (1.0 - size)
	if nudge != 0.0:
		move += _rest_basis[i].y.normalized() * nudge * how_far
	# Only the beat's own share is added, so whatever else moves the node
	# (an exploded view) keeps its say.
	node.position += move - _moved[i]
	_moved[i] = move


## How far into a beat a moment is: 0 at rest, 1 at the top of the swell.
func beat_strength(time: float) -> float:
	if time < 0.0 or period <= 0.0 or beat_time <= 0.0:
		return 0.0
	var phase := fmod(time, period) / beat_time
	if phase >= 1.0:
		return 0.0
	return sin(phase * PI)
