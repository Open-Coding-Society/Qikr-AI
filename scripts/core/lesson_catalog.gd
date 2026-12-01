extends RefCounted
## Reads and checks data/lessons.json: every lesson the app has.
##
## Lessons are data, not code. A lesson is one entry here plus one scene; the
## engine never names a lesson. Ids are stable and dotted, and saves and the
## backend use the same ones:
##   lesson  subject.lesson          computers.assembly
##   step    subject.lesson.step     computers.assembly.install_cpu
##
## A lesson entry:
##   id, title, subject        subject is the first part of the id
##   scene                     res:// path of the lesson's scene
##   description               one line for the lesson picker
##   intro                     lines shown when the lesson opens
##   goal                      one sentence: what "done" is
##   learned                   lines for the success screen
##   score                     {start, per_mistake, per_hint, min}
##   objects                   node path -> {type, name, spec}: what can be grabbed
##   rules                     name -> a fit rule (scripts/core/fit_rules.gd)
##   steps                     the tasks, in teaching order (see below)
##   tutor                     {notes, done}: notes for a tutor, its last words
##
## A step:
##   id, title, type           type is one of StepChecker.TYPES
##   hint                      what to do
##   why                       what it teaches, shown when the step is done
##   requires                  ids of earlier steps that must be done first
##   optional                  true when the lesson can finish without it
##   rule                      a name in the lesson's rules
##   tutor                     event -> text, to override the shared messages
##   plus the fields its type needs ("place": zone, accepts, zone_name)
##
## Bad data is reported with the field that's wrong, e.g.
## `computers.assembly.install_cpu.zone: must be text`, and a lesson with any
## problem is left out, so one bad entry never breaks the others.

const StepChecker := preload("res://scripts/core/step_checker.gd")
const FitRules := preload("res://scripts/core/fit_rules.gd")

const DEFAULT_PATH := "res://data/lessons.json"
const SCHEMA_VERSION := 1
const SCORE_DEFAULTS := {"start": 100, "per_mistake": 10, "per_hint": 0, "min": 0}

## Every good lesson, in file order, and the same ones by id.
var lessons: Array[Dictionary] = []
var by_id: Dictionary = {}
## Shared tutor text (the file's "messages"): event -> a sentence with {slots}.
var messages: Dictionary = {}
## What's wrong with the file. Empty means it loaded cleanly.
var errors: PackedStringArray = []

static var _shared
static var _id_pattern: RegEx


## The app's lessons, read once.
static func shared():
	if _shared == null:
		_shared = load_from()
		for problem in _shared.errors:
			push_error("lessons.json: " + problem)
	return _shared


## Tests swap the catalog; pass null to read the file again next time.
static func use(catalog) -> void:
	_shared = catalog


static func load_from(path := DEFAULT_PATH):
	var catalog = new()
	if not FileAccess.file_exists(path):
		catalog.errors.append("%s: file not found" % path)
		return catalog
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		catalog.errors.append("%s: not a JSON object" % path)
		return catalog
	catalog.read(data)
	return catalog


## Fills the catalog from parsed JSON, collecting every problem.
func read(data: Dictionary) -> void:
	if typeof(data.get("messages", {})) == TYPE_DICTIONARY:
		messages = data.get("messages", {})
	else:
		errors.append("messages: must map events to text")
	var list = data.get("lessons")
	if typeof(list) != TYPE_ARRAY:
		errors.append("lessons: must be a list")
		return
	for i in list.size():
		_read_lesson(list[i], "lessons[%d]" % i)


## A lesson by id, or {} when there is none.
func lesson(id: String) -> Dictionary:
	return by_id.get(id, {})


## One step of a lesson, or {}.
func step(lesson_id: String, step_id: String) -> Dictionary:
	for entry in lesson(lesson_id).get("steps", []):
		if entry.id == step_id:
			return entry
	return {}


func ids() -> PackedStringArray:
	return PackedStringArray(by_id.keys())


func _read_lesson(entry, where: String) -> void:
	if typeof(entry) != TYPE_DICTIONARY:
		errors.append("%s: must be an object" % where)
		return
	var before := errors.size()
	var id = entry.get("id")
	if typeof(id) != TYPE_STRING or not _is_id(id, 2):
		errors.append("%s.id: must look like subject.lesson (lowercase letters, digits, _)" % where)
		return
	if by_id.has(id):
		errors.append("%s: there are two lessons with this id" % id)
		return
	for key in ["title", "subject", "scene", "goal"]:
		if typeof(entry.get(key)) != TYPE_STRING or entry[key] == "":
			errors.append("%s.%s: must be text" % [id, key])
	if typeof(entry.get("subject")) == TYPE_STRING and entry.subject != id.get_slice(".", 0):
		errors.append("%s.subject: must be the first part of the id (%s)" % [id, id.get_slice(".", 0)])
	if typeof(entry.get("scene")) == TYPE_STRING and not entry.scene.begins_with("res://"):
		errors.append("%s.scene: must be a res:// path" % id)
	if typeof(entry.get("description", "")) != TYPE_STRING:
		errors.append("%s.description: must be text" % id)
	for key in ["intro", "learned"]:
		if not _is_text_list(entry.get(key, [])):
			errors.append("%s.%s: must be a list of text" % [id, key])
	_check_score(entry.get("score", {}), id)
	_check_objects(entry.get("objects", {}), id)
	var rules = entry.get("rules", {})
	if typeof(rules) != TYPE_DICTIONARY:
		errors.append("%s.rules: must map rule names to rules" % id)
		rules = {}
	for rule_name in rules:
		errors.append_array(FitRules.problems(rules[rule_name], "%s.rules.%s" % [id, rule_name]))
	if typeof(entry.get("tutor", {})) != TYPE_DICTIONARY:
		errors.append("%s.tutor: must be an object" % id)
	_check_steps(entry.get("steps"), id, rules)
	if errors.size() > before:
		return
	var copy: Dictionary = entry.duplicate(true)
	var score: Dictionary = SCORE_DEFAULTS.duplicate()
	score.merge(copy.get("score", {}), true)
	copy.score = score
	for key in ["intro", "learned"]:
		copy[key] = copy.get(key, [])
	for key in ["objects", "rules", "tutor"]:
		copy[key] = copy.get(key, {})
	copy.description = copy.get("description", "")
	for entry_step in copy.steps:
		entry_step.requires = entry_step.get("requires", [])
		entry_step.optional = entry_step.get("optional", false)
		entry_step.hint = entry_step.get("hint", "")
		entry_step.why = entry_step.get("why", "")
		entry_step.tutor = entry_step.get("tutor", {})
	lessons.append(copy)
	by_id[id] = copy


func _check_score(score, id: String) -> void:
	if typeof(score) != TYPE_DICTIONARY:
		errors.append("%s.score: must be an object" % id)
		return
	for key in score:
		if not SCORE_DEFAULTS.has(key):
			errors.append("%s.score.%s: isn't a score rule (use %s)" % [id, key, ", ".join(SCORE_DEFAULTS.keys())])
		elif not typeof(score[key]) in [TYPE_INT, TYPE_FLOAT] or score[key] < 0:
			errors.append("%s.score.%s: must be a number, 0 or more" % [id, key])


func _check_objects(objects, id: String) -> void:
	if typeof(objects) != TYPE_DICTIONARY:
		errors.append("%s.objects: must map node paths to objects" % id)
		return
	for path in objects:
		var object = objects[path]
		var where := "%s.objects.%s" % [id, path]
		if typeof(object) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % where)
			continue
		for key in ["type", "name"]:
			if typeof(object.get(key)) != TYPE_STRING or object[key] == "":
				errors.append("%s.%s: must be text" % [where, key])
		if typeof(object.get("spec", {})) != TYPE_DICTIONARY:
			errors.append("%s.spec: must be an object" % where)


func _check_steps(steps, id: String, rules: Dictionary) -> void:
	if typeof(steps) != TYPE_ARRAY or steps.is_empty():
		errors.append("%s.steps: must be a list with at least one step" % id)
		return
	var seen: Array[String] = []
	var required := 0
	for i in steps.size():
		var entry = steps[i]
		if typeof(entry) != TYPE_DICTIONARY:
			errors.append("%s.steps[%d]: must be an object" % [id, i])
			continue
		var step_id = entry.get("id")
		if typeof(step_id) != TYPE_STRING or not _is_id(step_id, 3) or not step_id.begins_with(id + "."):
			errors.append("%s.steps[%d].id: must look like %s.step_name" % [id, i, id])
			continue
		if seen.has(step_id):
			errors.append("%s: there are two steps with this id" % step_id)
			continue
		if typeof(entry.get("title")) != TYPE_STRING or entry.title == "":
			errors.append("%s.title: must be text" % step_id)
		for key in ["hint", "why"]:
			if typeof(entry.get(key, "")) != TYPE_STRING:
				errors.append("%s.%s: must be text" % [step_id, key])
		if typeof(entry.get("optional", false)) != TYPE_BOOL:
			errors.append("%s.optional: must be true or false" % step_id)
		elif not entry.get("optional", false):
			required += 1
		if typeof(entry.get("tutor", {})) != TYPE_DICTIONARY:
			errors.append("%s.tutor: must map events to text" % step_id)
		errors.append_array(StepChecker.problems(entry, step_id))
		# A step may only wait for steps above it, so there can be no loops.
		var needs = entry.get("requires", [])
		if not _is_text_list(needs):
			errors.append("%s.requires: must be a list of step ids" % step_id)
		else:
			for need in needs:
				if not seen.has(need):
					errors.append("%s.requires: %s isn't an earlier step of this lesson" % [step_id, need])
		if entry.has("rule") and not rules.has(entry.rule):
			errors.append("%s.rule: %s isn't in the lesson's rules" % [step_id, entry.rule])
		seen.append(step_id)
	if required == 0:
		errors.append("%s.steps: at least one step must not be optional" % id)


## True for dotted ids of `parts` parts: lowercase letters, digits and _.
static func _is_id(text: String, parts: int) -> bool:
	if _id_pattern == null:
		_id_pattern = RegEx.new()
		_id_pattern.compile("^[a-z][a-z0-9_]*(\\.[a-z0-9_]+)+$")
	return _id_pattern.search(text) != null and text.split(".").size() == parts


static func _is_text_list(value) -> bool:
	if typeof(value) != TYPE_ARRAY:
		return false
	for item in value:
		if typeof(item) != TYPE_STRING:
			return false
	return true
