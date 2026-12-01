extends Node
## The TutorService autoload: the one place the app asks for a hint.
##
##   var text: String = await TutorService.get_hint(lesson_id, step_id, context)
##
## `context` is what the player did and any mistake (see
## local_tutor_provider.gd for its fields). The answer is plain text; the
## tutor panel only displays it.
##
## Behind the call is a provider. LocalTutorProvider ships now: canned hints
## from the lesson data. To plug in Qikr's AI tutor, or any HTTP API, write a
## script with the same call and name it in data/config.json:
##   "tutor_provider": "res://path/to/your_provider.gd"
## Nothing else in the app changes or knows which one is in use.
##
## A provider is a script with:
##   get_hint(lesson, step, context) -> String    it may await a request
##   setup(config, host)                          optional: the config, and
##                                                this node to hang requests on
##
## Always call get_hint with `await`. The local provider answers at once. A
## slow one gets "tutor_timeout_s" seconds; after that, or if it fails or
## says nothing, the local hint is used, so the player always gets an answer.
## If a newer question is asked while an older one is still out, the older
## answer is returned to its caller but not announced, so the panel never
## shows stale words.

const AppConfig := preload("res://scripts/core/app_config.gd")
const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")
const LocalTutorProvider := preload("res://scripts/tutor/local_tutor_provider.gd")

## The newest hint (the tutor panel and tests listen).
signal hint_given(lesson_id: String, step_id: String, text: String)

## Providers that ship with the app, by name.
const BUILT_IN := {"local": "res://scripts/tutor/local_tutor_provider.gd"}

var provider = null
var provider_name := ""
## Seconds a provider gets before the local hint is used instead.
var timeout_s := 4.0
## Where lessons come from; tests pass their own catalog.
var catalog = null

var _local := LocalTutorProvider.new()
var _asked := 0


func _ready() -> void:
	timeout_s = float(AppConfig.value("tutor_timeout_s", timeout_s))
	if catalog == null:
		use_catalog(LessonCatalog.shared())
	if provider == null:
		use_provider(str(AppConfig.value("tutor_provider", "local")))


func use_catalog(new_catalog) -> void:
	catalog = new_catalog
	_local.messages = catalog.messages
	_share_messages()


## Switches the provider: a built-in name ("local") or the res:// path of a
## provider script. Anything that can't be loaded falls back to "local".
func use_provider(wanted: String, config: Dictionary = {}) -> void:
	var path: String = BUILT_IN.get(wanted, wanted)
	if not path.begins_with("res://") or not ResourceLoader.exists(path):
		push_warning('There is no tutor provider "%s"; using the local one' % wanted)
		wanted = "local"
		path = BUILT_IN["local"]
	if provider is Node:
		provider.queue_free()
	provider_name = wanted
	provider = load(path).new()
	if provider.has_method("setup"):
		provider.setup(config if not config.is_empty() else AppConfig.shared(), self)
	if provider is Node:
		add_child(provider)
	_share_messages()


## The tutor's words for a moment in a lesson. `step_id` can be "" for
## moments that aren't about one step ("intro", "lesson_done").
func get_hint(lesson_id: String, step_id: String, context: Dictionary = {}) -> String:
	_asked += 1
	var mine := _asked
	var lesson: Dictionary = catalog.lesson(lesson_id) if catalog else {}
	var step: Dictionary = catalog.step(lesson_id, step_id) if catalog else {}
	var text := _local.get_hint(lesson, step, context)
	if provider and not provider is LocalTutorProvider:
		var answer := {"done": false, "text": ""}
		_ask(lesson, step, context, answer)
		var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
		while not answer.done and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		if answer.done and answer.text.strip_edges() != "":
			text = answer.text
		elif not answer.done:
			push_warning("The tutor provider took over %s s; using the lesson's own hint" % timeout_s)
	if mine == _asked:
		hint_given.emit(lesson_id, step_id, text)
	return text


## Runs the provider on its own, so get_hint can stop waiting for it.
func _ask(lesson: Dictionary, step: Dictionary, context: Dictionary, answer: Dictionary) -> void:
	var said = await provider.get_hint(lesson, step, context)
	answer.text = str(said) if said != null else ""
	answer.done = true


func _share_messages() -> void:
	if provider and catalog and provider.get("messages") != null:
		provider.messages = catalog.messages
