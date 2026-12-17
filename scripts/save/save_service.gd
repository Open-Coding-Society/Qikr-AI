extends Node
## The SaveService autoload: the one place the app saves and loads.
##
## Lessons and menus only call this:
##   record_result(lesson_id, step_results, score, duration_s)
##   progress(lesson_id)
##   setting(key) / set_setting(key, value)
##
## Saving has two layers, and nothing that calls this knows about either:
##
## 1. The local file, always. Every change is written straight away through
##    a backend with two calls, load_data() and save_data()
##    (local_save_backend.gd). So the app works with no network.
## 2. A sync, when data/config.json turns it on ("api_enabled", "backend_url"
##    and "save_sync", the path of a script). After a result is saved locally
##    it is handed to the sync, which may take as long as it needs (an HTTP
##    request, a sign-in). Results it hasn't confirmed stay marked
##    `synced: false` and are offered again by pending_results().
##
## The save's shape (schema_version 1):
##   device_id        made once per install
##   active_learner   the id of whoever is learning now ("guest" until sign-in)
##   learners         id -> {name, settings, lessons}; lessons is
##                    lesson id -> {best_score, last_score, attempts,
##                    completions, best_time_s, completed_at}
##   results          every run, newest last: {id, lesson_id, learner_id,
##                    learner_name, at, completed, score, duration_s,
##                    mistakes, hints, step_results, synced}
##
## Progress and settings belong to a learner, so two students on one headset
## never see each other's scores. Ids are the ones in data/lessons.json, so
## the save, the lesson data and a backend all name things the same way.

const AppConfig := preload("res://scripts/core/app_config.gd")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")

const SCHEMA_VERSION := 1
const GUEST := "guest"
## How many runs the local save keeps. Runs a sync hasn't confirmed are
## never dropped to make room.
const MAX_RESULTS := 200
const DEFAULT_SETTINGS := {"comfort": "standing", "pointer_hand": "right", "snap_turn": true, "volume": 1.0, "height": "usual", "reach": "full", "room": "real", "far_grab": true, "motion": "full"}
const EMPTY_PROGRESS := {"best_score": 0, "last_score": 0, "attempts": 0, "completions": 0, "best_time_s": 0, "completed_at": ""}

## The profile changed (a result was recorded, a setting changed, a save loaded).
signal profile_changed
## A sync confirmed a result.
signal result_synced(result_id: String)

var backend = null
## The sync in use, or null when saves are local only.
var sync = null
var profile: Dictionary = {}


func _ready() -> void:
	if backend == null:
		use_backend(make_backend())
	if sync == null:
		use_sync(make_sync())


## The local file. QIKR_SAVE_PATH (an environment variable) moves it, so test
## runs never touch the real save.
static func make_backend():
	var path := OS.get_environment("QIKR_SAVE_PATH")
	return LocalSaveBackend.new(path) if path != "" else LocalSaveBackend.new()


## The sync data/config.json asks for, or null. It needs "api_enabled", a
## "backend_url" and "save_sync": the res:// path of a script with
## push_result(result) -> bool (it may await) and, if it wants the config
## and a node to hang requests on, setup(config, host).
func make_sync(config: Dictionary = {}):
	var settings := config if not config.is_empty() else AppConfig.shared()
	if not settings.get("api_enabled", false):
		return null
	var path := str(settings.get("save_sync", ""))
	if str(settings.get("backend_url", "")) == "" or path == "" or not ResourceLoader.exists(path):
		push_warning("api_enabled is on, but backend_url or save_sync is missing; saving locally only")
		return null
	var made = load(path).new()
	if made.has_method("setup"):
		made.setup(settings, self)
	if made is Node:
		add_child(made)
	return made


## Switches the local backend (tests use their own file) and loads its save.
func use_backend(new_backend) -> void:
	backend = new_backend
	load_profile()


func use_sync(new_sync) -> void:
	sync = new_sync


## A fresh, empty profile in the current shape.
static func new_profile() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"device_id": _new_id(),
		"active_learner": GUEST,
		"learners": {GUEST: _new_learner("Guest")},
		"results": [],
		"updated_at": "",
	}


## Brings an older, partly missing or hand-edited save up to the current
## shape, keeping everything that is usable and dropping only what would
## crash a reader. Unknown keys are kept, so a newer app's save isn't damaged.
static func upgrade(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	var fresh := new_profile()
	if typeof(out.get("device_id")) != TYPE_STRING or out.device_id == "":
		out.device_id = fresh.device_id
	var learners := {}
	if typeof(out.get("learners")) == TYPE_DICTIONARY:
		for id in out.learners:
			if typeof(out.learners[id]) == TYPE_DICTIONARY:
				learners[str(id)] = _clean_learner(out.learners[id])
	if not learners.has(GUEST):
		learners[GUEST] = _new_learner("Guest")
	out.learners = learners
	if typeof(out.get("active_learner")) != TYPE_STRING or not learners.has(out.active_learner):
		out.active_learner = GUEST
	var runs := []
	if typeof(out.get("results")) == TYPE_ARRAY:
		for run in out.results:
			if typeof(run) == TYPE_DICTIONARY and typeof(run.get("lesson_id")) == TYPE_STRING:
				runs.append(run)
	out.results = runs
	if typeof(out.get("updated_at")) != TYPE_STRING:
		out.updated_at = ""
	var version = out.get("schema_version", 0)
	out.schema_version = maxi(int(version), SCHEMA_VERSION) if typeof(version) in [TYPE_INT, TYPE_FLOAT] else SCHEMA_VERSION
	return out


func load_profile() -> void:
	profile = upgrade(backend.load_data() if backend else {})
	profile_changed.emit()


func save_profile() -> bool:
	profile.updated_at = _now()
	return backend.save_data(profile) if backend else false


## Records one run of a lesson for the current learner and saves straight
## away. Keeps the best score and fastest time, and the run itself with every
## step and mistake. `details` may carry "completed" (default true), "hints"
## and "started_at". True when it reached the local save.
func record_result(lesson_id: String, step_results: Array, score: int, duration_s: int, details: Dictionary = {}) -> bool:
	var completed: bool = details.get("completed", true)
	var mistakes := 0
	for step in step_results:
		if typeof(step) == TYPE_DICTIONARY and typeof(step.get("mistakes")) == TYPE_ARRAY:
			mistakes += step.mistakes.size()
	var who := learner()
	var lessons: Dictionary = profile.learners[who.id].lessons
	var entry: Dictionary = EMPTY_PROGRESS.duplicate()
	entry.merge(lessons.get(lesson_id, {}), true)
	entry.attempts = int(entry.attempts) + 1
	entry.last_score = score
	if completed:
		entry.best_score = maxi(int(entry.best_score), score)
		entry.completions = int(entry.completions) + 1
		entry.best_time_s = duration_s if int(entry.best_time_s) == 0 else mini(int(entry.best_time_s), duration_s)
		entry.completed_at = _now()
	lessons[lesson_id] = entry
	var run := {
		"id": _new_id(),
		"lesson_id": lesson_id,
		"learner_id": who.id,
		"learner_name": who.name,
		"started_at": str(details.get("started_at", "")),
		"at": _now(),
		"completed": completed,
		"score": score,
		"duration_s": duration_s,
		"mistakes": mistakes,
		"hints": int(details.get("hints", 0)),
		"step_results": step_results.duplicate(true),
		"synced": false,
	}
	profile.results.append(run)
	_trim_results()
	var saved := save_profile()
	profile_changed.emit()
	if sync:
		_push(run.duplicate(true))
	return saved


## The current learner's progress in a lesson, or {} if they never played it.
func progress(lesson_id: String) -> Dictionary:
	return (profile.learners[learner().id].lessons.get(lesson_id, {}) as Dictionary).duplicate(true)


## True once the current learner has finished the lesson at least once.
func is_lesson_done(lesson_id: String) -> bool:
	return int(progress(lesson_id).get("completions", 0)) > 0


## Saved runs, oldest first: of one lesson or all (""), for the current
## learner or, with `everyone`, for every learner on this device.
func results(lesson_id := "", everyone := false) -> Array:
	var who: String = learner().id
	return profile.results.filter(func(run) -> bool:
		return (lesson_id == "" or run.get("lesson_id") == lesson_id) and (everyone or run.get("learner_id") == who))


## Runs no sync has confirmed yet. A sync sends these when it comes online.
func pending_results() -> Array:
	return profile.results.filter(func(run) -> bool: return not run.get("synced", false))


func mark_synced(result_id: String) -> void:
	for run in profile.results:
		if run.get("id") == result_id and not run.get("synced", false):
			run.synced = true
			save_profile()
			result_synced.emit(result_id)
			return


func setting(key: String, default = null):
	return profile.learners[learner().id].settings.get(key, default)


func set_setting(key: String, value) -> void:
	profile.learners[learner().id].settings[key] = value
	save_profile()
	profile_changed.emit()


## Who is learning now: {id, name}.
func learner() -> Dictionary:
	var id: String = profile.get("active_learner", GUEST)
	return {"id": id, "name": profile.learners[id].name}


## Switches to a learner, making their record the first time. `id` comes
## from a sign-in later. Each learner has their own progress and settings.
func set_learner(id: String, learner_name: String) -> void:
	if id == "":
		id = GUEST
	if not profile.learners.has(id):
		profile.learners[id] = _new_learner(learner_name)
	profile.learners[id].name = learner_name
	profile.active_learner = id
	save_profile()
	profile_changed.emit()


## Hands a run to the sync. It is not awaited by the caller, so a slow or
## dead network never holds up the lesson.
func _push(run: Dictionary) -> void:
	var accepted = await sync.push_result(run)
	if accepted == true:
		mark_synced(run.id)


## Drops the oldest runs over MAX_RESULTS. With a sync in use only runs it
## has confirmed may go; local-only saves just keep the newest.
func _trim_results() -> void:
	var extra: int = profile.results.size() - MAX_RESULTS
	var i := 0
	while extra > 0 and i < profile.results.size():
		if sync == null or profile.results[i].get("synced", false):
			profile.results.remove_at(i)
			extra -= 1
		else:
			i += 1


static func _new_learner(learner_name: String) -> Dictionary:
	return {"name": learner_name, "settings": DEFAULT_SETTINGS.duplicate(), "lessons": {}}


static func _clean_learner(record: Dictionary) -> Dictionary:
	var out := record.duplicate(true)
	if typeof(out.get("name")) != TYPE_STRING:
		out.name = ""
	var settings := DEFAULT_SETTINGS.duplicate()
	if typeof(out.get("settings")) == TYPE_DICTIONARY:
		settings.merge(out.settings, true)
	out.settings = settings
	var lessons := {}
	if typeof(out.get("lessons")) == TYPE_DICTIONARY:
		for lesson_id in out.lessons:
			if typeof(out.lessons[lesson_id]) == TYPE_DICTIONARY:
				lessons[str(lesson_id)] = out.lessons[lesson_id]
	out.lessons = lessons
	return out


## A random id (UUID version 4 layout), for the device and for each run, so
## a server can tell a run it has already stored from a new one.
static func _new_id() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	bytes[6] = (bytes[6] & 0x0f) | 0x40
	bytes[8] = (bytes[8] & 0x3f) | 0x80
	var hex := bytes.hex_encode()
	return "%s-%s-%s-%s-%s" % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20, 12)]


func _now() -> String:
	return Time.get_datetime_string_from_system(true) + "Z"
