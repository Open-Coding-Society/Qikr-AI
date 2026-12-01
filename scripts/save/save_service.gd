extends Node
## The SaveService autoload: the one place the app saves and loads.
##
## Lessons and menus only call this:
##   record_result(lesson_id, step_results, score, duration_s)
##   progress(lesson_id)
##   setting(key) / set_setting(key, value)
##
## It keeps the profile (the save) in memory and writes it through a backend.
## The local file ships now (local_save_backend.gd). Later an API backend
## sends the same data to a server; data/config.json picks which one
## ("api_enabled"), and nothing that calls this changes.
##
## The save's shape (schema_version 1):
##   learner    {id, name}: who this is. id is null until they sign in.
##   lessons    lesson id -> {best_score, last_score, attempts, completions,
##              best_time_s, completed_at}
##   results    every finished run, newest last (the newest MAX_RESULTS):
##              {lesson_id, learner_id, at, score, duration_s, mistakes,
##               step_results}. A teacher view reads these.
##   settings   {comfort, pointer_hand}
##
## Ids are the ones in data/lessons.json, so the save, the lesson data and a
## backend all name lessons and steps the same way.

const AppConfig := preload("res://scripts/core/app_config.gd")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")

const SCHEMA_VERSION := 1
## How many finished runs the local save keeps.
const MAX_RESULTS := 100

## The profile changed (a result was recorded, a setting changed, a save loaded).
signal profile_changed

## Backends by name: name -> a script with load_data() and save_data().
## An API backend registers itself here as "api".
static var backends := {"local": LocalSaveBackend}

var backend = null
var profile: Dictionary = {}


func _ready() -> void:
	if backend == null:
		use_backend(make_backend())


## The backend data/config.json asks for. "api_enabled" needs a backend
## registered as "api" and a "backend_url"; without both, saves stay local.
static func make_backend(config: Dictionary = {}):
	var settings := config if not config.is_empty() else AppConfig.shared()
	if settings.get("api_enabled", false):
		if backends.has("api") and str(settings.get("backend_url", "")) != "":
			return backends["api"].new(settings.backend_url)
		push_warning("api_enabled is on, but there is no API save backend or no backend_url; saving locally")
	return backends["local"].new()


## Switches the backend (tests use their own file) and loads its save.
func use_backend(new_backend) -> void:
	backend = new_backend
	load_profile()


## A fresh, empty profile in the current shape.
static func new_profile() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"learner": {"id": null, "name": ""},
		"updated_at": "",
		"lessons": {},
		"results": [],
		"settings": {"comfort": "standing", "pointer_hand": "right"},
	}


## Brings an older or partly missing save up to the current shape, keeping
## what it has. Unknown keys are kept too, so a newer app's save isn't damaged.
static func upgrade(data: Dictionary) -> Dictionary:
	var fresh := new_profile()
	var out := data.duplicate(true)
	for key in fresh:
		if not out.has(key) or typeof(out[key]) != typeof(fresh[key]):
			out[key] = fresh[key]
		elif typeof(fresh[key]) == TYPE_DICTIONARY:
			for sub in fresh[key]:
				if not out[key].has(sub):
					out[key][sub] = fresh[key][sub]
	out.schema_version = maxi(int(data.get("schema_version", SCHEMA_VERSION)), SCHEMA_VERSION) \
			if typeof(data.get("schema_version", 0)) in [TYPE_INT, TYPE_FLOAT] else SCHEMA_VERSION
	return out


func load_profile() -> void:
	profile = upgrade(backend.load_data() if backend else {})
	profile_changed.emit()


func save_profile() -> bool:
	profile.updated_at = _now()
	return backend.save_data(profile) if backend else false


## Records one finished run of a lesson and saves straight away. Keeps the
## best score and fastest time, the last score, and the run itself with every
## step and mistake. True when it reached the backend.
func record_result(lesson_id: String, step_results: Array, score: int, duration_s: int) -> bool:
	var mistakes := 0
	for step in step_results:
		mistakes += (step.get("mistakes", []) as Array).size()
	# An entry from an older save may lack fields: fill them in, keep the rest.
	var entry: Dictionary = {"best_score": 0, "last_score": 0, "attempts": 0, "completions": 0, "best_time_s": 0, "completed_at": ""}
	var saved_entry = profile.lessons.get(lesson_id, {})
	if typeof(saved_entry) == TYPE_DICTIONARY:
		entry.merge(saved_entry, true)
	entry.best_score = maxi(int(entry.best_score), score)
	entry.last_score = score
	entry.attempts = int(entry.attempts) + 1
	entry.completions = int(entry.completions) + 1
	entry.best_time_s = duration_s if int(entry.best_time_s) == 0 else mini(int(entry.best_time_s), duration_s)
	entry.completed_at = _now()
	profile.lessons[lesson_id] = entry
	profile.results.append({
		"lesson_id": lesson_id,
		"learner_id": profile.learner.get("id"),
		"at": entry.completed_at,
		"score": score,
		"duration_s": duration_s,
		"mistakes": mistakes,
		"step_results": step_results.duplicate(true),
	})
	while profile.results.size() > MAX_RESULTS:
		profile.results.pop_front()
	var saved := save_profile()
	profile_changed.emit()
	return saved


## A lesson's saved progress, or {} if it was never finished.
func progress(lesson_id: String) -> Dictionary:
	return profile.lessons.get(lesson_id, {}).duplicate(true)


func is_lesson_done(lesson_id: String) -> bool:
	return profile.lessons.has(lesson_id)


## Every saved run of a lesson, oldest first (all lessons when "" is passed).
func results(lesson_id := "") -> Array:
	return profile.results.filter(func(entry) -> bool: return lesson_id == "" or entry.lesson_id == lesson_id)


func setting(key: String, default = null):
	return profile.settings.get(key, default)


func set_setting(key: String, value) -> void:
	profile.settings[key] = value
	save_profile()
	profile_changed.emit()


## Says who is learning. `id` comes from a sign-in later; null means local play.
func set_learner(id, learner_name: String) -> void:
	profile.learner = {"id": id, "name": learner_name}
	save_profile()
	profile_changed.emit()


func _now() -> String:
	return Time.get_datetime_string_from_system(true) + "Z"
