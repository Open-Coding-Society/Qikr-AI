extends RefCounted
## The tutor that ships now: hints come straight from the lesson's data, so it
## works offline and never makes anything up.
##
## A provider has one call, get_hint(lesson, step, context), and returns text.
## A provider for Qikr's AI or any HTTP API has the same call and can await a
## request inside it; TutorService awaits either kind the same way.
##
## `context` says what just happened:
##   event     "intro", "next", "ask", "step_done", "wrong_object",
##             "wrong_place", "wrong_fit", "wrong_answer", "too_early" or
##             "lesson_done"
##   object    the name of the object the player used, or the answer they
##             picked
##   zone      the name of the place they put it
##   problem   why it doesn't fit (from the lesson's fit rules)
##   missing   titles of the steps that must come first
##   score, time, mistakes   for "lesson_done"
##
## The words come from four places, most specific first:
##   1. the step's own "tutor" text for the event
##   2. the lesson's "tutor.messages" for the event
##   3. the file's shared "messages" for the event
##   4. FALLBACKS below

const FALLBACKS := {
	"intro": "{intro}",
	"next": "{hint}",
	"ask": "{hint}",
	"step_done": "Yes! {why}",
	"wrong_object": "The {object} doesn't go in the {zone}. {hint}",
	"wrong_place": "Not the {zone}. {hint}",
	"wrong_fit": "{problem} {hint}",
	"wrong_answer": "Not quite. {hint}",
	"too_early": "Not yet. First: {missing}. {hint}",
	"lesson_done": "You finished {title}.",
}

## Shared text from data/lessons.json ("messages"); TutorService sets it.
var messages: Dictionary = {}


func get_hint(lesson: Dictionary, step: Dictionary, context: Dictionary) -> String:
	var event := str(context.get("event", "next"))
	var template := _template(lesson, step, event)
	var missing = context.get("missing", [])
	var values := {
		"title": lesson.get("title", ""),
		"goal": lesson.get("goal", ""),
		"intro": " ".join(PackedStringArray(lesson.get("intro", []))) if not lesson.get("intro", []).is_empty() else lesson.get("goal", ""),
		"step": step.get("title", ""),
		"hint": step.get("hint", ""),
		"why": step.get("why", ""),
		"zone": context.get("zone", step.get("zone_name", "that spot")),
		"object": context.get("object", "part"),
		"problem": context.get("problem", ""),
		"missing": ", ".join(PackedStringArray(missing)) if typeof(missing) in [TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY] else str(missing),
		"score": context.get("score", ""),
		"time": context.get("time", ""),
		"mistakes": context.get("mistakes", ""),
	}
	var text := template
	for key in values:
		text = text.replace("{%s}" % key, str(values[key]))
	return _tidy(text)


func _template(lesson: Dictionary, step: Dictionary, event: String) -> String:
	var own: Dictionary = step.get("tutor", {})
	if own.has(event):
		return str(own[event])
	var lesson_tutor: Dictionary = lesson.get("tutor", {})
	if event == "lesson_done" and lesson_tutor.has("done"):
		return str(lesson_tutor.done)
	if typeof(lesson_tutor.get("messages")) == TYPE_DICTIONARY and lesson_tutor.messages.has(event):
		return str(lesson_tutor.messages[event])
	if messages.has(event):
		return str(messages[event])
	return FALLBACKS.get(event, FALLBACKS["next"])


## An empty slot leaves a double space or a stray one at the end.
static func _tidy(text: String) -> String:
	var out := text.strip_edges()
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out
