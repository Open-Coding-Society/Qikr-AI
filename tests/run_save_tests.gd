extends "res://tests/suite.gd"
## SaveService and the local save file. Uses a throwaway file under user://,
## never the real save.
##
##   godot --headless --script res://tests/run_save_tests.gd

const SaveServiceScript := preload("res://scripts/save/save_service.gd")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")

const TEST_PATH := "user://test_qikr_save.json"
const LESSON := "shapes.sorting"

var saves: Node


func tests() -> Array:
	return [_test_fresh_profile, _test_record_keeps_best, _test_result_kept_for_a_teacher,
		_test_saved_and_reloaded, _test_bad_file_kept_and_fresh, _test_backup_used,
		_test_old_save_upgraded, _test_newer_save_kept, _test_settings_and_learner,
		_test_results_capped, _test_backend_from_config, _test_no_secrets_in_save]


func before_each() -> void:
	_clear()
	if saves == null:
		saves = service("SaveService", SaveServiceScript)
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))


func after_all() -> void:
	_clear()


func _clear() -> void:
	for suffix in ["", ".tmp", ".bak", ".bad", ".bak.bad"]:
		if FileAccess.file_exists(TEST_PATH + suffix):
			DirAccess.remove_absolute(TEST_PATH + suffix)


func _steps(mistakes := 0) -> Array:
	var list := []
	for i in mistakes:
		list.append({"kind": "wrong_object", "detail": "ball in the square hole", "at_s": 3 + i})
	return [
		{"step_id": LESSON + ".place_tray", "done": true, "time_s": 4, "hints": 0, "mistakes": []},
		{"step_id": LESSON + ".place_cube", "done": true, "time_s": 9, "hints": 1, "mistakes": list},
	]


func _test_fresh_profile() -> void:
	check("a new profile has the current schema version", saves.profile.schema_version == SaveServiceScript.SCHEMA_VERSION)
	check("a new profile has no lessons and no results", saves.profile.lessons.is_empty() and saves.profile.results.is_empty())
	check("a lesson never played has no progress", saves.progress(LESSON).is_empty() and not saves.is_lesson_done(LESSON))
	check("the learner is nobody yet", saves.profile.learner.id == null)


func _test_record_keeps_best() -> void:
	check("recording a result saves it", saves.record_result(LESSON, _steps(1), 90, 60))
	saves.record_result(LESSON, _steps(3), 70, 45)
	var progress: Dictionary = saves.progress(LESSON)
	check("the best score is kept", progress.best_score == 90, progress)
	check("the last score is the newest", progress.last_score == 70, progress)
	check("the fastest time is kept", progress.best_time_s == 45, progress)
	check("attempts and completions add up", progress.attempts == 2 and progress.completions == 2, progress)
	check("the lesson counts as done", saves.is_lesson_done(LESSON))
	progress.best_score = 0
	check("progress() hands out a copy", saves.progress(LESSON).best_score == 90)


func _test_result_kept_for_a_teacher() -> void:
	saves.set_learner("s123", "Sam")
	saves.record_result(LESSON, _steps(2), 80, 50)
	var runs: Array = saves.results(LESSON)
	check("each run is kept", runs.size() == 1)
	var run: Dictionary = runs[0]
	check("a run says who, which lesson and when", run.learner_id == "s123" and run.lesson_id == LESSON and run.at != "", run)
	check("a run has the score, the time and the mistake count", run.score == 80 and run.duration_s == 50 and run.mistakes == 2, run)
	check("a run has every step with its mistakes", run.step_results.size() == 2 and run.step_results[1].mistakes[0].kind == "wrong_object")
	check("results can be asked for by lesson", saves.results("other.lesson").is_empty() and saves.results().size() == 1)


func _test_saved_and_reloaded() -> void:
	saves.record_result(LESSON, _steps(), 100, 30)
	check("the save file exists", FileAccess.file_exists(TEST_PATH))
	check("no temp file is left behind", not FileAccess.file_exists(TEST_PATH + ".tmp"))
	saves.record_result(LESSON, _steps(), 100, 28)
	check("the save before the last one is kept as a backup", FileAccess.file_exists(TEST_PATH + ".bak"))
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("a reload brings the progress back", saves.progress(LESSON).get("best_time_s") == 28, saves.progress(LESSON))
	check("a reload brings the runs back", saves.results(LESSON).size() == 2)
	check("the save says when it was written", saves.profile.updated_at.ends_with("Z"))


func _test_bad_file_kept_and_fresh() -> void:
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("a broken save starts fresh", saves.profile.lessons.is_empty())
	check("the broken save is kept as .bad", FileAccess.file_exists(TEST_PATH + ".bad"))


func _test_backup_used() -> void:
	saves.record_result(LESSON, _steps(), 100, 30)
	saves.record_result(LESSON, _steps(), 60, 40)
	DirAccess.remove_absolute(TEST_PATH)
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("with the save gone, the backup is loaded", saves.results(LESSON).size() == 1, saves.results(LESSON).size())


func _test_old_save_upgraded() -> void:
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema_version": 0, "lessons": {LESSON: {"best_score": 55}}, "settings": {"comfort": "seated"}, "results": "oops"}))
	file.close()
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("an older save keeps what it had", saves.profile.lessons[LESSON].best_score == 55 and saves.setting("comfort") == "seated")
	check("missing parts are added", saves.profile.has("learner") and saves.setting("pointer_hand") == "right")
	check("a part of the wrong type is replaced", saves.profile.results == [])
	check("it is brought up to the current version", saves.profile.schema_version == SaveServiceScript.SCHEMA_VERSION)
	check("recording on top of an old entry works", saves.record_result(LESSON, _steps(), 80, 20) and saves.progress(LESSON).best_score == 80)


func _test_newer_save_kept() -> void:
	var newer: Dictionary = SaveServiceScript.upgrade({"schema_version": 7, "badges": ["first"], "lessons": {}})
	check("a newer app's extra data is kept", newer.get("badges") == ["first"])
	check("a newer app's version isn't lowered", newer.schema_version == 7)


func _test_settings_and_learner() -> void:
	saves.set_setting("comfort", "seated")
	saves.set_learner("s9", "Rae")
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("a setting is saved", saves.setting("comfort") == "seated")
	check("an unknown setting gives the default", saves.setting("nope", 3) == 3)
	check("the learner is saved", saves.profile.learner.id == "s9" and saves.profile.learner.name == "Rae")
	var changes := [0]
	var count := func() -> void: changes[0] += 1
	saves.profile_changed.connect(count)
	saves.set_setting("comfort", "standing")
	saves.profile_changed.disconnect(count)
	check("a change is announced", changes[0] == 1)


func _test_results_capped() -> void:
	for i in SaveServiceScript.MAX_RESULTS + 3:
		saves.profile.results.append({"lesson_id": "old.one", "score": i})
	saves.record_result(LESSON, _steps(), 100, 30)
	check("only the newest runs are kept", saves.profile.results.size() == SaveServiceScript.MAX_RESULTS)
	check("the newest run is the last one", saves.profile.results.back().lesson_id == LESSON)


func _test_backend_from_config() -> void:
	var local = SaveServiceScript.make_backend({"api_enabled": false, "backend_url": ""})
	check("with the API off, saves are local", local is LocalSaveBackend)
	var fallback = SaveServiceScript.make_backend({"api_enabled": true, "backend_url": "http://localhost:8587"})
	check("with the API on but no API backend yet, saves stay local", fallback is LocalSaveBackend)
	SaveServiceScript.backends["api"] = FakeApiBackend
	var api = SaveServiceScript.make_backend({"api_enabled": true, "backend_url": "http://localhost:8587"})
	check("a registered API backend is picked by config alone", api is FakeApiBackend and api.url == "http://localhost:8587")
	var no_url = SaveServiceScript.make_backend({"api_enabled": true, "backend_url": ""})
	check("the API with no URL stays local", no_url is LocalSaveBackend)
	SaveServiceScript.backends.erase("api")
	saves.use_backend(api)
	saves.record_result(LESSON, _steps(1), 90, 12)
	check("SaveService works the same through another backend", api.saved.lessons[LESSON].best_score == 90 and api.saved.results.size() == 1)


func _test_no_secrets_in_save() -> void:
	saves.set_learner("s1", "Sam")
	saves.record_result(LESSON, _steps(1), 90, 12)
	var text := FileAccess.get_file_as_string(TEST_PATH).to_lower()
	var found := ["password", "token", "secret", "api_key"].filter(func(word) -> bool: return text.contains(word))
	check("the save file holds no passwords, tokens or keys", found.is_empty(), found)


## Stands in for the API backend that comes later: same two calls.
class FakeApiBackend:
	extends RefCounted
	var url := ""
	var saved := {}

	func _init(backend_url := "") -> void:
		url = backend_url

	func load_data() -> Dictionary:
		return saved

	func save_data(data: Dictionary) -> bool:
		saved = data.duplicate(true)
		return true
