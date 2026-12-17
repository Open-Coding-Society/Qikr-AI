extends Node
## One repeating cycle that many things keep time with: a heartbeat, an
## engine's four strokes, a day and a night. It is only a clock. It holds
## where the cycle is (`phase`, 0 to 1) and a set of named `tracks`, each a
## number from 0 to 1 that rises and falls over the cycle: how squeezed a
## chamber is, how open a valve is, how fast blood moves through a vessel.
##
## Things that move ask it: a scripts/core/pulse.gd or path_flow.gd with
## `follow` set to this node reads one track every frame. So every moving
## part of a scene stays in step, and the timing is written once.
##
## A scripts/core/tempo.gd can set `rate` to run the whole cycle faster or
## slower.

## Emitted once a cycle, when it passes `beat_at`. For a sound or a counter.
signal beat

## Emitted once a cycle when it passes `second_beat_at`, for a cycle with
## two moments worth hearing (a heart's "lub" and "dub").
signal second_beat

## Seconds one cycle takes at rate 1.
@export var period := 1.0
## The tracks: name -> points (x is the time in the cycle from 0 to 1, y the
## value there), in time order. Between points the value eases.
@export var tracks: Dictionary = {}
## Where in the cycle `beat` is emitted (0 to 1).
@export_range(0.0, 1.0) var beat_at := 0.0

## Where `second_beat` is emitted. Below zero, never.
@export var second_beat_at := -1.0

## Runs the cycle faster (above 1) or slower.
var rate := 1.0
## Where the cycle is now, from 0 to 1.
var phase := 0.0
## A gentler show for people who are bothered by motion: followers move
## less. Set from the learner's "motion" setting.
var gentle := false

var _means: Dictionary = {}
var _started := false


func _ready() -> void:
	add_to_group(&"motion")
	var saves := get_node_or_null("/root/SaveService")
	if saves:
		set_gentle(str(saves.setting("motion", "full")) == "gentle")


func set_gentle(on: bool) -> void:
	gentle = on


func _process(delta: float) -> void:
	advance(delta)


## Moves the cycle on by some seconds.
func advance(seconds: float) -> void:
	if period <= 0.0:
		return
	var passed := seconds * rate / period
	if passed <= 0.0:
		return
	# How far ahead the beat mark is. Standing on it means a whole cycle
	# away, except at the very start.
	var ahead := fposmod(beat_at - phase, 1.0)
	if ahead == 0.0 and _started:
		ahead = 1.0
	_started = true
	var second_ahead := fposmod(second_beat_at - phase, 1.0) if second_beat_at >= 0.0 else INF
	if second_ahead == 0.0:
		second_ahead = 1.0
	phase = fposmod(phase + passed, 1.0)
	if ahead <= passed:
		beat.emit()
	if second_ahead <= passed:
		second_beat.emit()


## A track's value now, or at another moment of the cycle. 0 for a track
## that isn't there.
func value(track: String, at := -1.0) -> float:
	var points: PackedVector2Array = tracks.get(track, PackedVector2Array())
	if points.is_empty():
		return 0.0
	var when := fposmod(phase if at < 0.0 else at, 1.0)
	if when <= points[0].x:
		return points[0].y
	for i in range(1, points.size()):
		if when <= points[i].x:
			var span := points[i].x - points[i - 1].x
			var along := (when - points[i - 1].x) / span if span > 0.0 else 1.0
			return lerpf(points[i - 1].y, points[i].y, along * along * (3.0 - 2.0 * along))
	return points[points.size() - 1].y


## A track's average over the whole cycle.
func mean(track: String) -> float:
	if not _means.has(track):
		var total := 0.0
		for i in 100:
			total += value(track, (i + 0.5) / 100.0)
		_means[track] = total / 100.0
	return _means[track]


## True when the cycle has a track of that name.
func has_track(track: String) -> bool:
	return tracks.has(track)
