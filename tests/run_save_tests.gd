extends "res://tests/suite.gd"
## SaveService and the local save file. Uses a throwaway file under user://,
## never the real save (tests/run_all.sh also points the autoload at one).
##
##   godot --headless --script res://tests/run_save_tests.gd

const SaveServiceScript := preload("res://scripts/save/save_service.gd")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")

const TEST_PATH := "user://test_qikr_save.json"
const LESSON := "shapes.sorting"

var saves: Node


func tests() -> Array:
	return [_test_fresh_profile, _test_record_keeps_best, _test_unfinished_run, _test_result_kept_for_a_teacher,
		_test_learners_kept_apart, _test_saved_and_reloaded, _test_bad_file_kept_and_fresh, _test_backup_used,
		_test_bad_main_good_backup, _test_interrupted_save_recovered, _test_failed_save_reported,
		_test_old_save_upgraded, _test_damaged_save_survives, _test_newer_save_kept, _test_settings,
		_test_results_capped, _test_sync_off_by_default, _test_sync_gets_results, _test_sync_offline_keeps_results]


func before_each() -> void:
	_clear()
	if saves == null:
		saves = service("SaveService", SaveServiceScript)
	saves.use_sync(null)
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


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _test_fresh_profile() -> void:
	check("a new profile has the current schema version", saves.profile.schema_version == SaveServiceScript.SCHEMA_VERSION)
	check("a new profile has no results", saves.profile.results.is_empty())
	check("a lesson never played has no progress", saves.progress(LESSON).is_empty() and not saves.is_lesson_done(LESSON))
	check("the learner is a guest until someone signs in", saves.learner() == {"id": "guest", "name": "Guest"}, saves.learner())
	check("the device has an id", saves.profile.device_id.length() == 36, saves.profile.device_id)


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


func _test_unfinished_run() -> void:
	saves.record_result(LESSON, _steps(1), 40, 20, {"completed": false})
	var progress: Dictionary = saves.progress(LESSON)
	check("a run that was left early is an attempt, not a completion", progress.attempts == 1 and progress.completions == 0, progress)
	check("...and doesn't mark the lesson done or set a best", not saves.is_lesson_done(LESSON) and progress.best_score == 0 and progress.best_time_s == 0, progress)
	check("...but the run itself is kept, marked not completed", saves.results(LESSON).size() == 1 and saves.results(LESSON)[0].completed == false)


func _test_result_kept_for_a_teacher() -> void:
	saves.set_learner("s123", "Sam")
	saves.record_result(LESSON, _steps(2), 80, 50, {"hints": 1, "started_at": "2026-12-01T10:00:00Z"})
	var runs: Array = saves.results(LESSON)
	check("each run is kept", runs.size() == 1)
	var run: Dictionary = runs[0]
	check("a run says who, by id and name", run.learner_id == "s123" and run.learner_name == "Sam", run)
	check("a run says which lesson and when", run.lesson_id == LESSON and run.at != "" and run.started_at == "2026-12-01T10:00:00Z", run)
	check("a run has the score, time, mistakes and hints", run.score == 80 and run.duration_s == 50 and run.mistakes == 2 and run.hints == 1, run)
	check("a run has every step with its mistakes", run.step_results.size() == 2 and run.step_results[1].mistakes[0].kind == "wrong_object")
	check("a run has its own id and starts unsynced", run.id.length() == 36 and run.synced == false, run.id)
	check("results can be asked for by lesson", saves.results("other.lesson").is_empty() and saves.results().size() == 1)
	saves.record_result(LESSON, [5, "junk", {"mistakes": "nope"}], 10, 5)
	check("odd step data is stored without a crash", saves.results(LESSON).size() == 2 and saves.results(LESSON)[1].mistakes == 0)


func _test_learners_kept_apart() -> void:
	saves.set_learner("a", "Ada")
	saves.set_setting("comfort", "seated")
	saves.record_result(LESSON, _steps(), 100, 30)
	saves.set_learner("b", "Ben")
	check("a new learner starts with no progress", saves.progress(LESSON).is_empty() and not saves.is_lesson_done(LESSON))
	check("...and their own settings", saves.setting("comfort") == "standing")
	check("...and sees none of the other's runs", saves.results().is_empty() and saves.results("", true).size() == 1)
	saves.record_result(LESSON, _steps(2), 60, 50)
	saves.set_learner("a", "Ada")
	check("switching back brings the first learner's progress", saves.progress(LESSON).best_score == 100 and saves.setting("comfort") == "seated")
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("who was learning is remembered", saves.learner() == {"id": "a", "name": "Ada"}, saves.learner())
	check("every learner's runs are there for a teacher", saves.results("", true).size() == 2)


func _test_saved_and_reloaded() -> void:
	saves.record_result(LESSON, _steps(), 100, 30)
	check("the save file exists", FileAccess.file_exists(TEST_PATH))
	check("no temp file is left behind", not FileAccess.file_exists(TEST_PATH + ".tmp"))
	saves.record_result(LESSON, _steps(), 100, 28)
	check("the save before the last one is kept as a backup", FileAccess.file_exists(TEST_PATH + ".bak"))
	var device: String = saves.profile.device_id
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("a reload brings the progress back", saves.progress(LESSON).get("best_time_s") == 28, saves.progress(LESSON))
	check("a reload brings the runs back", saves.results(LESSON).size() == 2)
	check("the device id stays the same", saves.profile.device_id == device)
	check("the save says when it was written", saves.profile.updated_at.ends_with("Z"))


func _test_bad_file_kept_and_fresh() -> void:
	_write(TEST_PATH, "{not json")
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("a broken save starts fresh", saves.results("", true).is_empty())
	check("the broken save is kept as .bad", FileAccess.file_exists(TEST_PATH + ".bad"))


func _test_backup_used() -> void:
	saves.record_result(LESSON, _steps(), 100, 30)
	saves.record_result(LESSON, _steps(), 60, 40)
	DirAccess.remove_absolute(TEST_PATH)
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("with the save gone, the backup is loaded", saves.results(LESSON).size() == 1, saves.results(LESSON).size())


func _test_bad_main_good_backup() -> void:
	saves.record_result(LESSON, _steps(), 100, 30)
	saves.record_result(LESSON, _steps(), 60, 40)
	_write(TEST_PATH, "garbage")
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("with the save broken, the backup is loaded", saves.results(LESSON).size() == 1, saves.results(LESSON).size())
	check("...and the broken one is kept as .bad", FileAccess.file_exists(TEST_PATH + ".bad"))


func _test_interrupted_save_recovered() -> void:
	saves.record_result(LESSON, _steps(), 100, 30)
	saves.record_result(LESSON, _steps(), 60, 40)
	# A crash after the old save was moved aside and before the new one was
	# moved in leaves only .bak (older) and .tmp (the complete new save).
	DirAccess.rename_absolute(TEST_PATH, TEST_PATH + ".tmp")
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("a complete .tmp is used before the older backup", saves.results(LESSON).size() == 2, saves.results(LESSON).size())


func _test_failed_save_reported() -> void:
	saves.use_backend(LocalSaveBackend.new("user://no_such_folder/deeper/save.json"))
	check("a save that can't be written says so", saves.record_result(LESSON, _steps(), 100, 30) == false)
	check("...and the run is still in memory", saves.results(LESSON).size() == 1)


func _test_old_save_upgraded() -> void:
	_write(TEST_PATH, JSON.stringify({"schema_version": 0, "results": "oops",
		"learners": {"guest": {"name": "Guest", "lessons": {LESSON: {"best_score": 55}}, "settings": {"comfort": "seated"}}}}))
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("an older save keeps what it had", saves.progress(LESSON).best_score == 55 and saves.setting("comfort") == "seated")
	check("missing parts are added", saves.profile.has("device_id") and saves.setting("pointer_hand") == "right")
	check("a part of the wrong type is replaced", saves.profile.results == [])
	check("it is brought up to the current version", saves.profile.schema_version == SaveServiceScript.SCHEMA_VERSION)
	check("recording on top of a partial entry works", saves.record_result(LESSON, _steps(), 80, 20) and saves.progress(LESSON).best_score == 80)


func _test_damaged_save_survives() -> void:
	_write(TEST_PATH, JSON.stringify({"schema_version": 1, "active_learner": "ghost",
		"learners": {"guest": {"name": 7, "lessons": {LESSON: 5, "ok.one": {"best_score": 3, "completions": 1}}, "settings": []}, "x": "junk"},
		"results": [4, {"no": "lesson"}, {"lesson_id": "ok.one", "learner_id": "guest"}]}))
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("a lesson entry that isn't an object is dropped, not read", saves.progress(LESSON).is_empty())
	check("...and the good one beside it stays", saves.progress("ok.one").best_score == 3 and saves.is_lesson_done("ok.one"))
	check("results that aren't usable are dropped", saves.results("", true).size() == 1)
	check("an unknown active learner falls back to the guest", saves.learner().id == "guest" and saves.learner().name == "")
	check("broken settings get the defaults", saves.setting("comfort") == "standing")
	check("it can still record", saves.record_result(LESSON, _steps(), 70, 10) and saves.progress(LESSON).best_score == 70)


func _test_newer_save_kept() -> void:
	var newer: Dictionary = SaveServiceScript.upgrade({"schema_version": 7, "badges": ["first"]})
	check("a newer app's extra data is kept", newer.get("badges") == ["first"])
	check("a newer app's version isn't lowered", newer.schema_version == 7)


func _test_settings() -> void:
	saves.set_setting("comfort", "seated")
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("a setting is saved", saves.setting("comfort") == "seated")
	check("an unknown setting gives the default", saves.setting("nope", 3) == 3)
	var changes := [0]
	var count := func() -> void: changes[0] += 1
	saves.profile_changed.connect(count)
	saves.set_setting("comfort", "standing")
	saves.profile_changed.disconnect(count)
	check("a change is announced", changes[0] == 1)


func _test_results_capped() -> void:
	for i in SaveServiceScript.MAX_RESULTS + 3:
		saves.profile.results.append({"lesson_id": "old.one", "learner_id": "guest", "score": i})
	saves.record_result(LESSON, _steps(), 100, 30)
	check("with no sync, only the newest runs are kept", saves.profile.results.size() == SaveServiceScript.MAX_RESULTS)
	check("the newest run is the last one", saves.profile.results.back().lesson_id == LESSON)


func _test_sync_off_by_default() -> void:
	check("with the API off there is no sync", saves.make_sync({"api_enabled": false}) == null)
	check("the API on with no URL or script stays local", saves.make_sync({"api_enabled": true, "backend_url": "", "save_sync": ""}) == null)
	check("the API on with a missing script stays local",
		saves.make_sync({"api_enabled": true, "backend_url": "http://localhost:8587", "save_sync": "res://nope.gd"}) == null)
	var made = saves.make_sync({"api_enabled": true, "backend_url": "http://localhost:8587", "save_sync": "res://tests/fixtures/fake_sync.gd"})
	check("a sync script is picked by config alone", made != null and made.url == "http://localhost:8587")
	check("...and is handed the service to hang requests on", made.host == saves)


func _test_sync_gets_results() -> void:
	var fake = load("res://tests/fixtures/fake_sync.gd").new()
	saves.use_sync(fake)
	var synced := []
	var listen := func(id) -> void: synced.append(id)
	saves.result_synced.connect(listen)
	check("recording returns at once, before the server answers", saves.record_result(LESSON, _steps(1), 90, 12) and fake.received.is_empty())
	check("...and the run waits as pending", saves.pending_results().size() == 1)
	await process_frame
	await process_frame
	saves.result_synced.disconnect(listen)
	check("the sync then gets the whole run", fake.received.size() == 1 and fake.received[0].lesson_id == LESSON and fake.received[0].step_results.size() == 2)
	check("a confirmed run is marked synced", saves.pending_results().is_empty() and synced == [fake.received[0].id], synced)
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("...and that is saved", saves.pending_results().is_empty() and saves.results(LESSON).size() == 1)


func _test_sync_offline_keeps_results() -> void:
	var fake = load("res://tests/fixtures/fake_sync.gd").new()
	fake.online = false
	saves.use_sync(fake)
	for i in SaveServiceScript.MAX_RESULTS + 2:
		saves.profile.results.append({"id": "old%d" % i, "lesson_id": "old.one", "learner_id": "guest", "synced": i >= 5})
	saves.record_result(LESSON, _steps(), 100, 30)
	await process_frame
	await process_frame
	check("a run the server refused stays pending", saves.pending_results().size() == 6, saves.pending_results().size())
	check("runs the server never got are not dropped to make room",
		saves.profile.results.filter(func(run) -> bool: return not run.get("synced", false)).size() == 6)
	check("...confirmed ones are dropped instead", saves.profile.results.size() == SaveServiceScript.MAX_RESULTS, saves.profile.results.size())
