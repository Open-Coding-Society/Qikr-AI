extends RefCounted
## Reads and checks data/lessons.json: every lesson the app has.
##
## Lessons are data, not code. A lesson is one entry here plus one scene; the
## engine never names a lesson. Ids are stable and dotted, and saves and the
## backend use the same ones:
##   lesson  subject.lesson          biology.heart
##   step    subject.lesson.step     biology.heart.fix_valve
##
## A lesson entry:
##   id, title, subject        subject is the first part of the id
##   scene                     res:// path of the lesson's scene
##   description               one line for the lesson picker
##   image                     res:// path of its picture for the lesson picker
##   minutes                   about how long it takes
##   intro                     lines shown when the lesson opens
##   goal                      one sentence: what "done" is
##   learned                   lines for the success screen
##   score                     {start, per_mistake, per_hint, min}
##   objects                   node path -> {type, name, label, fact, spec}:
##                             what can be grabbed. `name` is how a sentence
##                             calls it, `label` the words written on it (else
##                             its name), `fact` one short line shown once it
##                             is in its place (optional), `spec` the lesson's
##                             own facts about it
##   rules                     name -> a fit rule (scripts/core/fit_rules.gd)
##   steps                     the tasks, in teaching order (see below)
##   controls                  things the student can switch that aren't
##                             scored (see below)
##   explore                   {node, locked, parts}: an exploded view
##                             (scripts/core/exploded_view.gd) at `node`, and
##                             for each part of the model, by its node name,
##                             {name, about, after}: what it is called, one
##                             line on what it does, and the step that must
##                             be done before its name is given away
##                             (optional). `locked` is the line shown until
##                             then
##   tutor                     {notes, done, messages}: notes for an AI tutor,
##                             its last words, and this lesson's own wording
##                             for events (it wins over the file's "messages")
##
## A step:
##   id, title, type           type is one of StepChecker.TYPES
##   hint                      what to do
##   why                       what it teaches, shown when the step is done
##   requires                  ids of earlier steps that must be done first
##   optional                  true when the lesson can finish without it
##   rule                      a name in the lesson's rules
##   tutor                     event -> text, to override the shared messages
##   effects                   what changes in the scene when the step is done:
##                             [{node, tint}] colors a node, [{node, show}]
##                             shows or hides one
##   plus the fields its type needs ("place": zone, zone_name, accepts;
##   "answer": question, choices, answer) and
##   its type's options (pass_through, decoys, guide): see step_checker.gd
##
## A control is a row of choices on a panel that sets one number in the
## scene, such as a heart rate:
##   id, title                 title is written on the panel
##   node                      node path of the panel (scripts/ui/choice_bar.gd)
##   target                    node path of what it sets: anything with
##                             set_value(number), such as scripts/core/tempo.gd
##   unit                      words after the number ("beats a minute")
##   options                   two or more of {id, label, value, say}; the
##                             first is the one in use when the lesson opens,
##                             and `say` is what the tutor says when it is picked
##
## The file's "coming_soon" lists lessons that aren't built yet, so the
## picker can show what is next: {id, title, subject, description, image}.
##
## Bad data is reported with the field that's wrong, e.g.
## `biology.heart.fix_valve.zone: must be text`, and a lesson with any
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
## Lessons that are planned but can't be played yet.
var coming_soon: Array[Dictionary] = []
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
	var version = data.get("schema_version", SCHEMA_VERSION)
	if typeof(version) in [TYPE_INT, TYPE_FLOAT] and version > SCHEMA_VERSION:
		catalog.errors.append("%s: schema_version %s is newer than this app understands (%d)" % [path, version, SCHEMA_VERSION])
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
	var soon = data.get("coming_soon", [])
	if typeof(soon) != TYPE_ARRAY:
		errors.append("coming_soon: must be a list")
		return
	for i in soon.size():
		var entry = soon[i]
		var ok := typeof(entry) == TYPE_DICTIONARY
		for key in ["id", "title", "subject"]:
			ok = ok and typeof(entry.get(key)) == TYPE_STRING and entry[key] != ""
		if not ok:
			errors.append("coming_soon[%d]: needs id, title and subject as text" % i)
		elif by_id.has(entry.id):
			errors.append("coming_soon[%d]: %s is already a lesson" % [i, entry.id])
		else:
			coming_soon.append(entry.duplicate(true))


## A lesson by id, or {} when there is none.
func lesson(id: String) -> Dictionary:
	return by_id.get(id, {})


## One step of a lesson, or {}.
func step(lesson_id: String, step_id: String) -> Dictionary:
	for entry in lesson(lesson_id).get("steps", []):
		if entry.id == step_id:
			return entry
	return {}


## Everything known about one object of a lesson, flat, as the fit rules and
## the tutor use it: its own spec fields plus "type", "name" and "path".
## {} when the lesson has no such object.
static func object_spec(lesson_data: Dictionary, path: String) -> Dictionary:
	var object = lesson_data.get("objects", {}).get(path)
	if typeof(object) != TYPE_DICTIONARY:
		return {}
	var spec: Dictionary = (object.get("spec", {}) as Dictionary).duplicate(true)
	spec["type"] = object.get("type", "")
	spec["name"] = object.get("name", "")
	spec["label"] = object.get("label", spec["name"])
	if object.has("fact"):
		spec["fact"] = object.fact
	spec["path"] = path
	return spec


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
	for key in ["description", "image"]:
		if typeof(entry.get(key, "")) != TYPE_STRING:
			errors.append("%s.%s: must be text" % [id, key])
	if not typeof(entry.get("minutes", 0)) in [TYPE_INT, TYPE_FLOAT]:
		errors.append("%s.minutes: must be a number" % id)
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
	_check_controls(entry.get("controls", []), id)
	_check_explore(entry.get("explore", {}), id)
	_check_steps(entry.get("steps"), id, rules)
	if errors.size() == before:
		_check_fits_together(entry, id)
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
	copy.controls = copy.get("controls", [])
	copy.description = copy.get("description", "")
	for entry_step in copy.steps:
		entry_step.requires = entry_step.get("requires", [])
		entry_step.optional = entry_step.get("optional", false)
		entry_step.hint = entry_step.get("hint", "")
		entry_step.why = entry_step.get("why", "")
		entry_step.tutor = entry_step.get("tutor", {})
		entry_step.effects = entry_step.get("effects", [])
	lessons.append(copy)
	by_id[id] = copy


func _check_score(score, id: String) -> void:
	if typeof(score) != TYPE_DICTIONARY:
		errors.append("%s.score: must be an object" % id)
		return
	for key in score:
		if not SCORE_DEFAULTS.has(key):
			errors.append("%s.score.%s: isn't a score rule (use %s)" % [id, key, ", ".join(SCORE_DEFAULTS.keys())])
		elif not typeof(score[key]) in [TYPE_INT, TYPE_FLOAT] or score[key] < 0 or score[key] != floorf(score[key]):
			errors.append("%s.score.%s: must be a whole number, 0 or more" % [id, key])
			return
	var merged := SCORE_DEFAULTS.duplicate()
	merged.merge(score, true)
	if merged.min > merged.start:
		errors.append("%s.score.min: can't be more than start" % id)


func _check_effects(effects, step_id: String) -> void:
	if typeof(effects) != TYPE_ARRAY:
		errors.append("%s.effects: must be a list" % step_id)
		return
	for i in effects.size():
		var effect = effects[i]
		var where := "%s.effects[%d]" % [step_id, i]
		if typeof(effect) != TYPE_DICTIONARY or typeof(effect.get("node")) != TYPE_STRING or effect.node == "":
			errors.append("%s: needs a node path" % where)
		elif effect.has("tint") and (typeof(effect.tint) != TYPE_STRING or not Color.html_is_valid(effect.tint)):
			errors.append("%s.tint: must be a color like #E5484D" % where)
		elif effect.has("show") and typeof(effect.show) != TYPE_BOOL:
			errors.append("%s.show: must be true or false" % where)
		elif not effect.has("tint") and not effect.has("show"):
			errors.append("%s: needs tint or show" % where)


func _check_controls(controls, id: String) -> void:
	if typeof(controls) != TYPE_ARRAY:
		errors.append("%s.controls: must be a list" % id)
		return
	var seen := {}
	for i in controls.size():
		var control = controls[i]
		var where := "%s.controls[%d]" % [id, i]
		if typeof(control) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % where)
			continue
		for key in ["id", "title", "node", "target"]:
			if typeof(control.get(key)) != TYPE_STRING or control[key] == "":
				errors.append("%s.%s: must be text" % [where, key])
		if typeof(control.get("unit", "")) != TYPE_STRING:
			errors.append("%s.unit: must be text" % where)
		if typeof(control.get("id")) == TYPE_STRING:
			if seen.has(control.id):
				errors.append("%s.id: there are two controls called %s" % [where, control.id])
			seen[control.id] = true
		var options = control.get("options")
		if typeof(options) != TYPE_ARRAY or options.size() < 2:
			errors.append("%s.options: must be a list of two or more choices" % where)
			continue
		var option_ids := {}
		for n in options.size():
			var option = options[n]
			var at := "%s.options[%d]" % [where, n]
			if typeof(option) != TYPE_DICTIONARY:
				errors.append("%s: must be an object" % at)
				continue
			for key in ["id", "label"]:
				if typeof(option.get(key)) != TYPE_STRING or option[key] == "":
					errors.append("%s.%s: must be text" % [at, key])
			if not typeof(option.get("value")) in [TYPE_INT, TYPE_FLOAT]:
				errors.append("%s.value: must be a number" % at)
			for key in ["say", "note"]:
				if typeof(option.get(key, "")) != TYPE_STRING:
					errors.append("%s.%s: must be text" % [at, key])
			if option_ids.has(option.get("id")):
				errors.append("%s.id: there are two choices called %s" % [at, option.get("id")])
			option_ids[option.get("id")] = true


func _check_explore(explore, id: String) -> void:
	if typeof(explore) != TYPE_DICTIONARY:
		errors.append("%s.explore: must be an object" % id)
		return
	if explore.is_empty():
		return
	if typeof(explore.get("node")) != TYPE_STRING or explore.node == "":
		errors.append("%s.explore.node: must be a node path" % id)
	if typeof(explore.get("locked", "")) != TYPE_STRING:
		errors.append("%s.explore.locked: must be text" % id)
	var parts = explore.get("parts")
	if typeof(parts) != TYPE_DICTIONARY or parts.is_empty():
		errors.append("%s.explore.parts: must map part names to {name, about}" % id)
		return
	for part in parts:
		var where := "%s.explore.parts.%s" % [id, part]
		if typeof(parts[part]) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % where)
			continue
		if typeof(parts[part].get("name")) != TYPE_STRING or parts[part].name == "":
			errors.append("%s.name: must be text" % where)
		for key in ["about", "after"]:
			if typeof(parts[part].get(key, "")) != TYPE_STRING:
				errors.append("%s.%s: must be text" % [where, key])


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
		for key in ["label", "fact"]:
			if typeof(object.get(key, "")) != TYPE_STRING:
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
		_check_effects(entry.get("effects", []), step_id)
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


## Checks that the lesson's pieces refer to each other correctly: data that
## looks fine field by field but could never work. A step must take a kind of
## object the lesson has; a rule must compare fields that exist; and every
## {slot} in a rule's message must have something to fill it.
func _check_fits_together(entry: Dictionary, id: String) -> void:
	var types := {}
	var fields := {}
	for path in entry.get("objects", {}):
		var spec := object_spec(entry, path)
		types[spec.type] = true
		for key in spec:
			fields[key] = true
			fields["%s/%s" % [spec.type, key]] = true
	for entry_step in entry.steps:
		for type in StepChecker.object_types(entry_step):
			if not types.has(type):
				errors.append("%s.accepts: the lesson has no object of type %s" % [entry_step.id, type])
	var slot := RegEx.new()
	slot.compile("\\{([^{}]*)\\}")
	var rules: Dictionary = entry.get("rules", {})
	for rule_name in rules:
		var rule: Dictionary = rules[rule_name]
		var where := "%s.rules.%s" % [id, rule_name]
		var other_field: String = rule.get("other_field", rule.field)
		if not types.has(rule.with):
			errors.append("%s.with: the lesson has no object of type %s" % [where, rule.with])
		elif not fields.has("%s/%s" % [rule.with, other_field]):
			errors.append("%s: no %s object has the field %s" % [where, rule.with, other_field])
		if not fields.has(rule.field):
			errors.append("%s.field: no object has the field %s" % [where, rule.field])
		for found in slot.search_all(rule.message):
			var parts: PackedStringArray = found.get_string(1).split(".")
			var known := false
			if parts.size() == 2 and parts[0] == "object":
				known = fields.has(parts[1])
			elif parts.size() == 2 and parts[0] == "other":
				known = fields.has("%s/%s" % [rule.with, parts[1]])
			if not known:
				errors.append("%s.message: nothing fills {%s}" % [where, found.get_string(1)])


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
