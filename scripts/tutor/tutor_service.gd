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
## from the lesson data. A provider for Qikr's AI tutor, or any HTTP API,
## registers under a name and data/config.json picks it ("tutor_provider").
## Nothing else in the app knows which one is in use.
##
## Always call get_hint with `await`: the local provider answers at once, an
## API provider answers when its request returns. If a provider fails or says
## nothing, the local one answers, so the player always gets a hint.

const AppConfig := preload("res://scripts/core/app_config.gd")
const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")
const LocalTutorProvider := preload("res://scripts/tutor/local_tutor_provider.gd")

## A hint was given (the tutor panel and tests listen).
signal hint_given(lesson_id: String, step_id: String, text: String)

## Providers by name: name -> a script with get_hint(lesson, step, context).
static var providers := {"local": LocalTutorProvider}

var provider = null
var provider_name := ""
## Where lessons come from; tests pass their own catalog.
var catalog = null

var _local := LocalTutorProvider.new()


func _ready() -> void:
	if catalog == null:
		use_catalog(LessonCatalog.shared())
	if provider == null:
		use_provider(str(AppConfig.value("tutor_provider", "local")))


func use_catalog(new_catalog) -> void:
	catalog = new_catalog
	_local.messages = catalog.messages
	if provider and provider.get("messages") != null:
		provider.messages = catalog.messages


## Switches the provider by name. An unknown name falls back to "local".
func use_provider(wanted: String) -> void:
	if not providers.has(wanted):
		push_warning('There is no tutor provider named "%s"; using the local one' % wanted)
		wanted = "local"
	provider_name = wanted
	provider = providers[wanted].new()
	if catalog and provider.get("messages") != null:
		provider.messages = catalog.messages


## The tutor's words for a moment in a lesson. `step_id` can be "" for
## moments that aren't about one step ("intro", "lesson_done").
func get_hint(lesson_id: String, step_id: String, context: Dictionary = {}) -> String:
	var lesson: Dictionary = catalog.lesson(lesson_id) if catalog else {}
	var step: Dictionary = catalog.step(lesson_id, step_id) if catalog else {}
	var text := ""
	if provider:
		var answer = await provider.get_hint(lesson, step, context)
		text = str(answer) if answer != null else ""
	if text.strip_edges() == "":
		text = _local.get_hint(lesson, step, context)
	hint_given.emit(lesson_id, step_id, text)
	return text
