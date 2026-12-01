extends RefCounted
## Runs one lesson: which steps are done, what went wrong, the score and the
## time. It only knows the lesson's data (an entry of data/lessons.json), so it
## works for any lesson and can be tested with no scene.
##
## The lesson's scene tells the runner what happened (a step was finished, a
## mistake was made, a hint was asked for). The runner keeps count and, once
## every step that isn't optional is done, emits `finished` with the result.
## An optional step is a bonus: it can be done any time before the last
## required step, and the lesson never waits for it.
##
## A step result's `time_s` is when the step was finished, in seconds since
## the lesson started; the gaps between steps show where time was spent.
##
## The result is what gets saved and, later, sent to a backend, so a teacher
## can see who did which lesson, how each step went, the score and the time:
##   {lesson_id, completed, started_at, score, duration_s, mistakes, hints,
##    step_results: [{step_id, done, time_s, hints, mistakes: [{kind, detail, at_s}]}]}

const StepChecker := preload("res://scripts/core/step_checker.gd")
const FitRules := preload("res://scripts/core/fit_rules.gd")

signal started
signal step_completed(step_id: String)
signal mistake_made(step_id: String, kind: String)
signal finished(result: Dictionary)

enum State { READY, RUNNING, DONE }

var lesson: Dictionary = {}
var state := State.READY
## Returns the time in seconds. Tests pass their own clock.
var clock: Callable

var _order: PackedStringArray = []
var _steps: Dictionary = {}
var _started_at := 0.0
var _finished_at := 0.0
## When the lesson started, as a UTC date and time, for the saved result.
var _started_wall := ""
## Seconds spent paused so far, and when the current pause began (-1: not paused).
var _paused_total := 0.0
var _paused_at := -1.0


func _init(lesson_data: Dictionary = {}, clock_fn := Callable()) -> void:
	# A copy, so nothing the runner does can change the catalog's lesson.
	lesson = lesson_data.duplicate(true)
	clock = clock_fn if clock_fn.is_valid() else func() -> float: return Time.get_ticks_msec() / 1000.0
	for entry in lesson.get("steps", []):
		_order.append(entry.id)
		_steps[entry.id] = {"definition": entry, "done": false, "time_s": -1, "hints": 0, "mistakes": []}


## Starts the clock. Called on the player's first move, so reading the intro
## doesn't count against the time. Safe to call again.
func start() -> void:
	if state != State.READY:
		return
	state = State.RUNNING
	_started_at = clock.call()
	_started_wall = Time.get_datetime_string_from_system(true) + "Z"
	started.emit()


## Stops the clock while the player is away (the headset came off, the app
## lost focus). Time paused doesn't count. Safe to call twice.
func pause() -> void:
	if state == State.RUNNING and _paused_at < 0.0:
		_paused_at = clock.call()


func resume() -> void:
	if _paused_at >= 0.0:
		_paused_total += clock.call() - _paused_at
		_paused_at = -1.0


func is_paused() -> bool:
	return _paused_at >= 0.0


func lesson_id() -> String:
	return lesson.get("id", "")


func step_ids() -> PackedStringArray:
	return _order


## A step's entry in the lesson data, or {}.
func step(step_id: String) -> Dictionary:
	return _steps[step_id].definition if _steps.has(step_id) else {}


func is_done(step_id: String) -> bool:
	return _steps.has(step_id) and _steps[step_id].done


## True when the step can be done now: not done yet, and every step it
## requires is.
func is_available(step_id: String) -> bool:
	return _steps.has(step_id) and not is_done(step_id) and missing_requirements(step_id).is_empty()


## The steps that must be done before this one and aren't yet.
func missing_requirements(step_id: String) -> PackedStringArray:
	var missing := PackedStringArray()
	for need in step(step_id).get("requires", []):
		if not is_done(need):
			missing.append(need)
	return missing


## The step to guide the player to: the first one, in teaching order, that
## can be done now. Steps that must be done come before optional ones.
## "" once nothing is left.
func current_step_id() -> String:
	var optional_pick := ""
	for step_id in _order:
		if not is_available(step_id):
			continue
		if not step(step_id).get("optional", false):
			return step_id
		if optional_pick == "":
			optional_pick = step_id
	return optional_pick if state != State.DONE else ""


## The step that is about a place in the scene (a zone's node path), or "".
func step_for_zone(zone_path: String) -> String:
	for step_id in _order:
		if str(step(step_id).get("zone", "")) == zone_path:
			return step_id
	return ""


## Decides about an object being used on a step, before anything is changed.
## `object` is its spec (LessonCatalog.object_spec) and `placed` the specs of
## the objects already in place. Returns {outcome, ...}:
##   "ok"            it belongs: place it, then check the step
##   "wrong_object"  the step doesn't take this kind of object
##   "too_early"     a step it requires isn't done; "missing" has their titles
##   "wrong_fit"     right kind, but a rule of the lesson fails; "problem" says why
##   "ignored"       nothing to decide (unknown or finished step, lesson over)
## The three in the middle are mistakes; the scene records them and asks the
## tutor to explain.
func judge(step_id: String, object: Dictionary, placed: Array = []) -> Dictionary:
	var definition := step(step_id)
	if definition.is_empty() or state == State.DONE or is_done(step_id):
		return {"outcome": "ignored"}
	if not StepChecker.accepts(definition, object):
		return {"outcome": "wrong_object"}
	var waiting := missing_requirements(step_id)
	if not waiting.is_empty():
		var titles := PackedStringArray()
		for need in waiting:
			titles.append(str(step(need).get("title", need)))
		return {"outcome": "too_early", "missing": titles}
	var rule: Dictionary = lesson.get("rules", {}).get(definition.get("rule", ""), {})
	if not rule.is_empty():
		var problem := FitRules.check(rule, object, placed)
		if problem != "":
			return {"outcome": "wrong_fit", "problem": problem}
	return {"outcome": "ok"}


## Marks a step done. False when it can't be (unknown, done already, a
## requirement is missing, or the lesson is over).
func complete_step(step_id: String) -> bool:
	if state == State.DONE or not is_available(step_id):
		return false
	start()
	_steps[step_id].done = true
	_steps[step_id].time_s = _elapsed()
	step_completed.emit(step_id)
	if _all_required_done():
		resume()
		state = State.DONE
		_finished_at = clock.call()
		finished.emit(result())
	return true


## Takes a step back to "not done" (its object was pulled out again). Steps
## that needed it stay as they are; the lesson only finishes once all are done.
func reopen_step(step_id: String) -> bool:
	if state == State.DONE or not is_done(step_id):
		return false
	_steps[step_id].done = false
	_steps[step_id].time_s = -1
	return true


## Counts a mistake against a step. `kind` is a short word a teacher view can
## group by ("wrong_object", "wrong_fit", "too_early"); `detail` says what
## happened. With an unknown step it goes to the current one.
func record_mistake(step_id: String, kind: String, detail := "") -> bool:
	var target := _target(step_id)
	if target == "":
		return false
	start()
	_steps[target].mistakes.append({"kind": kind, "detail": detail, "at_s": _elapsed()})
	mistake_made.emit(target, kind)
	return true


## Counts a hint the player asked for.
func record_hint(step_id: String) -> bool:
	var target := _target(step_id)
	if target == "":
		return false
	_steps[target].hints += 1
	return true


func done_count() -> int:
	var count := 0
	for step_id in _order:
		if _steps[step_id].done:
			count += 1
	return count


func total() -> int:
	return _order.size()


func mistakes() -> int:
	var count := 0
	for step_id in _order:
		count += _steps[step_id].mistakes.size()
	return count


func hints() -> int:
	var count := 0
	for step_id in _order:
		count += _steps[step_id].hints
	return count


## The lesson's score rules: start high, lose points per mistake and per hint,
## never below `min`.
func score() -> int:
	var rules: Dictionary = lesson.get("score", {})
	var start_points := int(rules.get("start", 100))
	var points := start_points - int(rules.get("per_mistake", 10)) * mistakes() - int(rules.get("per_hint", 0)) * hints()
	return clampi(points, mini(int(rules.get("min", 0)), start_points), start_points)


## Whole seconds from the first move to the end (or to now, while running).
func duration_s() -> int:
	match state:
		State.READY:
			return 0
		State.DONE:
			return int(round(_finished_at - _started_at - _paused_total))
	return _elapsed()


func result() -> Dictionary:
	var step_results := []
	for step_id in _order:
		var entry: Dictionary = _steps[step_id]
		step_results.append({
			"step_id": step_id,
			"done": entry.done,
			"time_s": entry.time_s,
			"hints": entry.hints,
			"mistakes": entry.mistakes.duplicate(true),
		})
	return {
		"lesson_id": lesson_id(),
		"completed": state == State.DONE,
		"started_at": _started_wall,
		"score": score(),
		"duration_s": duration_s(),
		"mistakes": mistakes(),
		"hints": hints(),
		"step_results": step_results,
	}


## Whole seconds of lesson time so far, not counting pauses.
func _elapsed() -> int:
	if state == State.READY:
		return 0
	var now: float = _paused_at if _paused_at >= 0.0 else clock.call()
	return int(round(now - _started_at - _paused_total))


func _target(step_id: String) -> String:
	if state == State.DONE:
		return ""
	return step_id if _steps.has(step_id) else current_step_id()


func _all_required_done() -> bool:
	for step_id in _order:
		if not _steps[step_id].done and not _steps[step_id].definition.get("optional", false):
			return false
	return true
