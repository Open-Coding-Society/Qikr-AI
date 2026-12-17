extends Node3D
## The sounds of a lesson: a soft tick on a grab, a chime for a right move, a
## low note for a wrong one, a little tune at the end, and a beat that keeps
## time with something in the scene.
##
## Every sound is made here from a few notes, so the app carries no audio
## files and a lesson can add its own sounds as data. A lesson scene adds one
## node with this script, named `Sounds`, where the sound should come from;
## scripts/core/lesson_scene.gd plays "grab", "right", "wrong" and "done" on
## it when those things happen, and "apart" and "together" when the lesson's
## exploded view opens and closes.
##
## A sound is a list of notes. A note is
##   [start_s, from_hz, to_hz, length_s, loudness]
## and slides from one pitch to the other while it fades out.

## The sounds every lesson has. `extra` adds to these or replaces them.
const RECIPES := {
	"grab": [[0.0, 520.0, 420.0, 0.04, 0.25]],
	"right": [[0.0, 659.0, 659.0, 0.16, 0.45], [0.09, 988.0, 988.0, 0.28, 0.45]],
	"wrong": [[0.0, 196.0, 147.0, 0.22, 0.5]],
	"done": [[0.0, 523.0, 523.0, 0.2, 0.4], [0.12, 659.0, 659.0, 0.2, 0.4], [0.24, 784.0, 784.0, 0.2, 0.4], [0.36, 1047.0, 1047.0, 0.55, 0.45]],
	"beat": [[0.0, 78.0, 46.0, 0.11, 0.9], [0.27, 96.0, 58.0, 0.08, 0.7]],
	"tap": [[0.0, 880.0, 880.0, 0.05, 0.25]],
	# Something coming apart: a low thump, a rising sweep, then its parts
	# settling one after another. And going back together: the same, backward.
	"apart": [[0.0, 120.0, 52.0, 0.4, 0.75], [0.3, 180.0, 760.0, 0.6, 0.32], [0.34, 270.0, 1140.0, 0.55, 0.16], [0.95, 1175.0, 1175.0, 0.09, 0.2], [1.07, 1397.0, 1397.0, 0.09, 0.2], [1.19, 1568.0, 1568.0, 0.1, 0.2], [1.33, 1760.0, 1760.0, 0.5, 0.24], [1.33, 880.0, 880.0, 0.6, 0.14]],
	"together": [[0.0, 1760.0, 1760.0, 0.09, 0.2], [0.1, 1568.0, 1568.0, 0.09, 0.2], [0.2, 1397.0, 1397.0, 0.09, 0.2], [0.25, 760.0, 180.0, 0.6, 0.32], [0.29, 1140.0, 270.0, 0.55, 0.16], [0.95, 70.0, 48.0, 0.35, 0.8], [1.0, 523.0, 523.0, 0.45, 0.16]],
}
const MIX_RATE := 22050

## A lesson's own sounds: name -> notes, in the same form as RECIPES.
@export var extra: Dictionary = {}
## A node with a `beat` signal (scripts/core/pulse.gd). The beat sound plays
## each time it fires, so the ear and the eye get the same rhythm.
@export var beat_with: NodePath
## The sound played on each beat.
@export var beat_sound := "beat"
## The sound played on a beater's `second_beat`, when it has one.
@export var second_beat_sound := "beat2"
## 0 is silent, 1 is full.
@export_range(0.0, 1.0) var volume := 1.0: set = set_volume
## How far the sounds carry (meters at which they are clearly heard).
@export var reach := 3.0

## Every sound played so far, oldest first, for tests and for debugging.
var played: PackedStringArray = []

var _streams := {}
var _players: Array[AudioStreamPlayer3D] = []
var _next := 0


func _ready() -> void:
	for i in 4:
		var player := AudioStreamPlayer3D.new()
		player.unit_size = reach
		player.max_distance = reach * 6.0
		add_child(player)
		_players.append(player)
	set_volume(volume)
	var saves := get_node_or_null("/root/SaveService")
	if saves and saves.has_method("setting"):
		set_volume(float(saves.setting("volume", volume)))
		# The learner can change the volume in the settings while this plays.
		if saves.has_signal("profile_changed"):
			saves.profile_changed.connect(func() -> void: set_volume(float(saves.setting("volume", volume))))
	var beater := get_node_or_null(beat_with)
	if beater and beater.has_signal("beat"):
		beater.beat.connect(func() -> void: play(beat_sound))
		# A beater with a second moment in its beat gets a second sound.
		if beater.has_signal("second_beat"):
			beater.second_beat.connect(func() -> void: play(second_beat_sound))
	elif not beat_with.is_empty():
		push_warning("Sounds %s: nothing with a beat at %s" % [name, beat_with])


func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	for player in _players:
		player.volume_db = linear_to_db(maxf(volume, 0.0001))


## Every sound this node can play.
func names() -> PackedStringArray:
	var all := RECIPES.duplicate()
	all.merge(extra, true)
	return PackedStringArray(all.keys())


## Plays a sound by name. False when there is no such sound or the volume is
## off; a missing sound is never an error, so a lesson can run without one.
func play(sound: String) -> bool:
	var stream := stream_for(sound)
	if stream == null or volume <= 0.0:
		return false
	played.append(sound)
	if _players.is_empty():
		return true
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.play()
	return true


## The audio for a sound, built the first time it is asked for.
func stream_for(sound: String) -> AudioStreamWAV:
	if not _streams.has(sound):
		var notes = extra.get(sound, RECIPES.get(sound))
		_streams[sound] = build(notes) if typeof(notes) == TYPE_ARRAY and not notes.is_empty() else null
	return _streams[sound]


## How long a sound lasts, in seconds (0 when there is none).
func length_of(sound: String) -> float:
	var stream := stream_for(sound)
	return stream.get_length() if stream else 0.0


## Turns notes into audio: 16-bit mono. Notes that overlap are added, and the
## whole thing is kept under full scale so it never crackles.
static func build(notes: Array) -> AudioStreamWAV:
	var seconds := 0.0
	for note in notes:
		seconds = maxf(seconds, float(note[0]) + float(note[3]))
	var count := int(ceil(seconds * MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	for note in notes:
		var first := int(float(note[0]) * MIX_RATE)
		var length := int(float(note[3]) * MIX_RATE)
		var phase := 0.0
		for i in length:
			if first + i >= count:
				break
			var along := float(i) / float(length)
			phase += TAU * lerpf(float(note[1]), float(note[2]), along) / MIX_RATE
			# A quick rise so it doesn't click, then a fade to nothing.
			var shape := minf(along / 0.04, 1.0) * pow(1.0 - along, 2.0)
			samples[first + i] += sin(phase) * shape * float(note[4])
	var peak := 0.0
	for value in samples:
		peak = maxf(peak, absf(value))
	var scale := 0.95 / peak if peak > 0.95 else 1.0
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		bytes.encode_s16(i * 2, int(clampf(samples[i] * scale, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = bytes
	return stream
