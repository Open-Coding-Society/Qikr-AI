extends RefCounted
## Runs one lesson: which steps are done, what went wrong, the score and the
## time. It only knows the lesson's data (an entry of data/lessons.json), so it
## works for any lesson and can be tested with no scene.
##
## The lesson's scene tells the runner what happened (a step was finished, a
## mistake was made, a hint was asked for). The runner keeps count and, once
## every step that isn't optional is done, emits `finished` with the result.
##
## The result is what gets saved and, later, sent to a backend, so a teacher
## can see who did which lesson, how each step went, the score and the time:
##   {lesson_id, completed, score, duration_s, mistakes, hints,
##    step_results: [{step_id, done, time_s, hints, mistakes: [{kind, detail, at_s}]}]}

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


func _init(lesson_data: Dictionary = {}, clock_fn := Callable()) -> void:
	lesson = lesson_data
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
	started.emit()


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
			return int(round(_finished_at - _started_at))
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
		"score": score(),
		"duration_s": duration_s(),
		"mistakes": mistakes(),
		"hints": hints(),
		"step_results": step_results,
	}


func _elapsed() -> int:
	return int(round(clock.call() - _started_at)) if state != State.READY else 0


func _target(step_id: String) -> String:
	if state == State.DONE:
		return ""
	return step_id if _steps.has(step_id) else current_step_id()


func _all_required_done() -> bool:
	for step_id in _order:
		if not _steps[step_id].done and not _steps[step_id].definition.get("optional", false):
			return false
	return true
