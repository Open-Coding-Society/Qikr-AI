extends "res://tests/suite.gd"
## The sounds (scripts/core/sounds.gd), the beat they keep time with
## (scripts/core/pulse.gd), and the heart lesson's use of both.
##
##   godot --headless --script res://tests/run_sound_tests.gd

const Sounds := preload("res://scripts/core/sounds.gd")
const Pulse := preload("res://scripts/core/pulse.gd")
const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")
const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")
const SnapZone := preload("res://scripts/core/snap_zone.gd")

const HEART := "res://lessons/biology/heart/heart.tscn"

var made: Array[Node] = []


func tests() -> Array:
	return [_test_every_sound_is_built, _test_sounds_are_short_and_clean, _test_play, _test_volume,
		_test_a_lesson_adds_its_own, _test_pulse_announces_each_beat, _test_beat_sound_follows_the_pulse,
		_test_heart_has_a_heartbeat, _test_heart_sounds_follow_the_lesson]


func before_each() -> void:
	for node in made:
		if is_instance_valid(node):
			node.free()
	made.clear()


func after_all() -> void:
	before_each()


func _sounds(setup := Callable()) -> Node:
	var node := Sounds.new()
	if setup.is_valid():
		setup.call(node)
	root.add_child(node)
	made.append(node)
	return node


func _pulse(period: float, delay := 0.0) -> Node:
	var node := Pulse.new()
	node.period = period
	node.delay = delay
	root.add_child(node)
	made.append(node)
	return node


func _test_every_sound_is_built() -> void:
	var sounds := _sounds()
	var silent := []
	for sound in sounds.names():
		var stream: AudioStreamWAV = sounds.stream_for(sound)
		if stream == null or stream.data.size() < 200:
			silent.append(sound)
	check("the lesson moments all have a sound", Array(sounds.names()).has("grab") and Array(sounds.names()).has("right")
		and Array(sounds.names()).has("wrong") and Array(sounds.names()).has("done") and Array(sounds.names()).has("beat"), sounds.names())
	check("every sound builds into audio", silent.is_empty(), silent)
	check("a sound is built once and kept", sounds.stream_for("right") == sounds.stream_for("right"))


func _test_sounds_are_short_and_clean() -> void:
	var sounds := _sounds()
	var problems := []
	for sound in sounds.names():
		var stream: AudioStreamWAV = sounds.stream_for(sound)
		var peak := 0
		for i in range(0, stream.data.size(), 2):
			peak = maxi(peak, absi(stream.data.decode_s16(i)))
		var last := absi(stream.data.decode_s16(stream.data.size() - 2))
		if peak >= 32767:
			problems.append("%s clips" % sound)
		if peak < 3000:
			problems.append("%s is too quiet to hear (%d)" % [sound, peak])
		if last > 600:
			problems.append("%s ends with a click (%d)" % [sound, last])
		# "apart" and "together" cover the exploded view's 1.4 s animation.
		var longest := 2.0 if sound in ["apart", "together"] else 1.2
		if sounds.length_of(sound) > longest:
			problems.append("%s is long (%.2f s)" % [sound, sounds.length_of(sound)])
	check("no sound clips, clicks, drags on or is too quiet", problems.is_empty(), problems)
	check("the beat is two thumps that fit inside a fast heartbeat", sounds.length_of("beat") < 0.4, sounds.length_of("beat"))
	check("the wrong sound is lower than the right one", Sounds.RECIPES.wrong[0][1] < Sounds.RECIPES.right[0][1])


func _test_play() -> void:
	var sounds := _sounds()
	check("a known sound plays", sounds.play("right"))
	check("an unknown sound is quietly skipped", not sounds.play("kazoo"))
	sounds.play("wrong")
	check("what was played is kept in order", sounds.played == PackedStringArray(["right", "wrong"]), sounds.played)
	for i in 12:
		sounds.play("tap")
	check("many sounds at once don't pile up players", sounds.get_child_count() == 4, sounds.get_child_count())


func _test_volume() -> void:
	var sounds := _sounds()
	sounds.volume = 0.0
	check("at volume 0 nothing plays", not sounds.play("right") and sounds.played.is_empty())
	sounds.volume = 0.5
	var player := sounds.get_child(0) as AudioStreamPlayer3D
	check("the volume reaches the players", is_equal_approx(player.volume_db, linear_to_db(0.5)), player.volume_db)
	sounds.volume = 7.0
	check("the volume stays between 0 and 1", sounds.volume == 1.0, sounds.volume)


func _test_a_lesson_adds_its_own() -> void:
	var sounds := _sounds(func(node) -> void: node.extra = {"splash": [[0.0, 300.0, 900.0, 0.1, 0.5]], "right": [[0.0, 440.0, 440.0, 0.5, 0.5]]})
	check("a lesson's own sound plays", sounds.play("splash"))
	check("...and can replace a built-in one", is_equal_approx(sounds.length_of("right"), 0.5), sounds.length_of("right"))
	check("...while the others stay", sounds.play("done"))


func _test_pulse_announces_each_beat() -> void:
	var pulse := _pulse(0.1, 0.05)
	var count := [0]
	pulse.beat.connect(func() -> void: count[0] += 1)
	pulse.set_process(false)
	pulse._process(0.04)
	check("no beat before the pulse's delay is over", count[0] == 0, count[0])
	pulse._process(0.02)
	check("the first beat comes as the delay ends", count[0] == 1, count[0])
	pulse._process(0.05)
	check("no second beat inside the same period", count[0] == 1, count[0])
	pulse._process(0.06)
	check("the next period brings the next beat", count[0] == 2, count[0])
	for i in 30:
		pulse._process(0.01)
	check("one beat per period after that", count[0] == 5, count[0])


func _test_beat_sound_follows_the_pulse() -> void:
	var pulse := _pulse(0.1)
	pulse.name = "Beater"
	pulse.set_process(false)
	var sounds := _sounds(func(node) -> void: node.beat_with = NodePath("../Beater"))
	for i in 3:
		pulse._process(0.1)
	check("each beat of the pulse plays the beat sound", sounds.played == PackedStringArray(["beat", "beat", "beat"]), sounds.played)
	pulse.period = 0.05
	pulse._process(0.05)
	check("a faster pulse is heard faster", sounds.played.size() >= 4, sounds.played.size())


func _heart() -> Node3D:
	var scene: Node3D = load(HEART).instantiate()
	scene.catalog = LessonCatalog.load_from()
	scene.menu_scene = ""
	scene.finish_delay = 0.0
	root.add_child(scene)
	made.append(scene)
	return scene


func _test_heart_has_a_heartbeat() -> void:
	var scene := _heart()
	var sounds := scene.get_node_or_null("Sounds")
	check("the heart lesson has sounds", sounds is Sounds)
	if sounds == null:
		return
	var cycle := scene.get_node("Heart/Cycle")
	var squeeze_starts := 0.0
	var squeeze_ends := 0.0
	var lowest := INF
	var highest := -INF
	for i in 100:
		var at := i / 100.0
		var squeezed: float = cycle.value("ventricles", at)
		if squeezed < lowest:
			lowest = squeezed
			squeeze_starts = at
		if squeezed > highest:
			highest = squeezed
			squeeze_ends = at
	check("the beat is heard when the ventricles squeeze", sounds.get_node_or_null(sounds.beat_with) == cycle and absf(cycle.beat_at - squeeze_starts) < 0.02, [sounds.beat_with, cycle.beat_at, squeeze_starts])
	check("the sound comes from the heart", sounds.global_position.distance_to(scene.get_node("Heart").global_position) < 0.05)
	check("lub and dub both fit inside one heartbeat", sounds.length_of("beat") < cycle.period)
	var dub: float = Sounds.RECIPES.beat[1][0]
	var squeeze_time: float = (squeeze_ends - cycle.beat_at) * cycle.period
	check("the dub lands as the squeeze ends", absf(dub - squeeze_time) < 0.08, [dub, squeeze_time])
	sounds.played.clear()
	cycle.set_process(false)
	cycle.phase = 0.5
	for i in 100:
		cycle.advance(cycle.period / 50.0)
	check("the heartbeat is heard, once a beat", Array(sounds.played).count("beat") == 2, sounds.played)


func _test_heart_sounds_follow_the_lesson() -> void:
	var scene := _heart()
	var sounds := scene.get_node("Sounds")
	scene.get_node("Heart/Cycle").set_process(false)
	sounds.played.clear()
	var lesson: Dictionary = scene.lesson
	var first: Dictionary = lesson.steps[0]
	var right: GrabbableObject = null
	var other: GrabbableObject = null
	for object in scene.objects:
		if String(object.object_type) == first.accepts:
			right = object
		elif other == null and scene._is_choice_for(scene.zones[first.zone], object):
			other = object
	scene._on_grabbed(right)
	check("picking something up ticks", sounds.played == PackedStringArray(["grab"]), sounds.played)
	var zone: SnapZone = scene.zones[first.zone]
	zone.judge(other)
	check("a wrong place gets the low note", sounds.played[-1] == "wrong", sounds.played)
	zone.judge(right)
	check("the right place gets the chime", sounds.played[-1] == "right", sounds.played)
	sounds.played.clear()
	scene._on_finished(scene.runner.result())
	check("the end of the lesson gets its tune", Array(sounds.played).has("done"), sounds.played)
