extends Node
## One dial for how fast things in a scene run: a heart rate, a motor's
## speed, a river's flow. It holds a number (`value`) and sets the `rate` of
## every node it lists, so they speed up and slow down together and stay in
## step with each other.
##
## `base` is the value at which the listed nodes run as they were built
## (rate 1). A scripts/core/pulse.gd built to beat once a second has a base
## of 60 beats a minute; a value of 120 then runs it at rate 2.
##
## A change eases in over `ease_time` seconds: a heart doesn't jump from
## rest to a sprint.

## Emitted while the dial moves, with where it is now.
signal changed(current: float)

## The nodes to drive. Each needs a `rate` property.
@export var targets: Array[NodePath] = []
## The value at which the targets run at rate 1.
@export var base := 60.0
## Where the dial is set.
@export var value := 60.0
## Seconds a change takes to arrive.
@export var ease_time := 1.5

## Where the dial is right now, on its way to `value`.
var current := 0.0

var _nodes: Array[Node] = []
var _from := 0.0
var _eased := 0.0


func _ready() -> void:
	for path in targets:
		var node := get_node_or_null(path)
		if node and "rate" in node:
			_nodes.append(node)
		else:
			push_warning("Tempo %s: nothing with a rate at %s" % [name, path])
	set_value(value, true)


## Turns the dial. With `now` it arrives at once.
func set_value(new_value: float, now := false) -> void:
	value = maxf(new_value, 0.0)
	_from = current
	_eased = 0.0
	if now or ease_time <= 0.0:
		_arrive()
	else:
		set_process(true)


## The rate the targets run at for a value.
func rate_for(some_value: float) -> float:
	return some_value / base if base > 0.0 else 1.0


func _process(delta: float) -> void:
	_eased += delta
	if _eased >= ease_time:
		_arrive()
		return
	var along := _eased / ease_time
	_apply(lerpf(_from, value, along * along * (3.0 - 2.0 * along)))


func _arrive() -> void:
	_apply(value)
	set_process(false)


func _apply(now: float) -> void:
	current = now
	var rate := rate_for(now)
	for node in _nodes:
		if is_instance_valid(node):
			node.rate = rate
	changed.emit(current)
