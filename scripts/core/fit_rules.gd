extends RefCounted
## Whether an object fits where it's being put, decided by rules written in
## the lesson's data. Pure functions: no scene and no state.
##
## A rule compares one field of the object with a field of another object
## that's already placed:
##
##   "cpu_socket": {
##     "field": "socket",          the object's field
##     "with": "motherboard",      the type of the other object
##     "other_field": "socket",    its field (same name when left out)
##     "op": "equals",             "equals" (default) or "in" (other's list has it)
##     "message": "This CPU's socket ({object.socket}) doesn't match the board ({other.socket})."
##   }
##
## check() returns "" when the object fits, or the rule's message, filled in,
## when it doesn't. That sentence is what the tutor shows the student.

const OPS := ["equals", "in"]


## What's wrong with a rule's data ([] when it's fine). `where` names it in
## each message, e.g. "computers.assembly.rules.cpu_socket".
static func problems(rule, where: String) -> PackedStringArray:
	var found := PackedStringArray()
	if typeof(rule) != TYPE_DICTIONARY:
		found.append("%s: must be an object" % where)
		return found
	for key in ["field", "with", "message"]:
		if typeof(rule.get(key)) != TYPE_STRING or rule[key] == "":
			found.append("%s.%s: must be text" % [where, key])
	if rule.has("other_field") and typeof(rule.other_field) != TYPE_STRING:
		found.append("%s.other_field: must be text" % where)
	if not rule.get("op", "equals") in OPS:
		found.append("%s.op: must be one of %s" % [where, ", ".join(OPS)])
	return found


## Checks `object` against the objects already placed (`others`). Each is a
## spec: a Dictionary with "type", "name" and the lesson's own fields.
## With no other object of the rule's type there is nothing to compare, so
## the object fits.
static func check(rule: Dictionary, object: Dictionary, others: Array) -> String:
	var other := of_type(others, str(rule.get("with", "")))
	if other.is_empty():
		return ""
	var field := str(rule.get("field", ""))
	var other_field := str(rule.get("other_field", field))
	if not object.has(field) or not other.has(other_field):
		return ""
	var mine = object[field]
	var theirs = other[other_field]
	var fits := false
	match rule.get("op", "equals"):
		"in":
			fits = typeof(theirs) == TYPE_ARRAY and theirs.has(mine)
		_:
			fits = mine == theirs
	return "" if fits else fill(str(rule.get("message", "")), object, other)


## Puts values into a message: {object.socket}, {other.name}...
static func fill(message: String, object: Dictionary, other: Dictionary) -> String:
	var out := message
	for key in object:
		out = out.replace("{object.%s}" % key, _text(object[key]))
	for key in other:
		out = out.replace("{other.%s}" % key, _text(other[key]))
	return out


## The first of `specs` that is of `type`, or {}.
static func of_type(specs: Array, type: String) -> Dictionary:
	for spec in specs:
		if typeof(spec) == TYPE_DICTIONARY and spec.get("type", "") == type:
			return spec
	return {}


## Whole numbers from JSON arrive as floats: show 850, not 850.0.
static func _text(value) -> String:
	if typeof(value) == TYPE_FLOAT and value == floorf(value):
		return str(int(value))
	return str(value)
