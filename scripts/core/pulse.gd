extends Node
## Makes nodes swell and relax in a steady rhythm: a heartbeat, a glow, an
## arrow that nudges forward. A lesson scene adds one and lists what moves.
##
## Each beat, every target grows to `amount` times its size and settles
## back. Targets can beat one after another (`stagger`), and the rest of the
## period is a pause, so two groups with different `delay`s make a two-part
## beat.
##
## Only the listed nodes are scaled. Put the things that must stay put
## (snap zones, labels) beside them, not under them.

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

## Runs the whole rhythm faster (above 1) or slower: 2 beats twice as often,
## with each beat taking half as long. A scripts/core/tempo.gd sets it.
var rate := 1.0

## Emitted at the start of every beat, for anything that keeps time with it
## (a sound, a counter).
signal beat

var _nodes: Array[Node3D] = []
var _rest_scale: Array[Vector3] = []
var _rest_position: Array[Vector3] = []
var _centers: Array[Vector3] = []
var _time := 0.0
var _beats := 0


func _ready() -> void:
	for path in targets:
		var node := get_node_or_null(path) as Node3D
		if node:
			_nodes.append(node)
			_rest_scale.append(node.scale)
			_rest_position.append(node.position)
			var center := Vector3.ZERO
			if about_center and node is MeshInstance3D and node.mesh:
				center = node.mesh.get_aabb().get_center()
			_centers.append(center)
		else:
			push_warning("Pulse %s: there is no node at %s, so it won't beat" % [name, path])
	_time = -delay
	set_process(not _nodes.is_empty())


func _process(delta: float) -> void:
	_time += delta * rate
	if _time >= 0.0 and period > 0.0 and int(_time / period) + 1 > _beats:
		_beats = int(_time / period) + 1
		beat.emit()
	for i in _nodes.size():
		if not is_instance_valid(_nodes[i]):
			continue
		var strength := beat_strength(_time - stagger * i)
		var size := lerpf(1.0, amount, strength)
		_nodes[i].scale = _rest_scale[i] * size
		var place := _rest_position[i]
		if _centers[i] != Vector3.ZERO:
			# Keep the mesh's middle where it was while the node scales.
			place += _nodes[i].basis.orthonormalized() * (_centers[i] * _rest_scale[i]) * (1.0 - size)
		if nudge != 0.0:
			place += _nodes[i].basis.y.normalized() * nudge * strength
		if _centers[i] != Vector3.ZERO or nudge != 0.0:
			_nodes[i].position = place


## How far into a beat a moment is: 0 at rest, 1 at the top of the swell.
func beat_strength(time: float) -> float:
	if time < 0.0 or period <= 0.0 or beat_time <= 0.0:
		return 0.0
	var phase := fmod(time, period) / beat_time
	if phase >= 1.0:
		return 0.0
	return sin(phase * PI)
