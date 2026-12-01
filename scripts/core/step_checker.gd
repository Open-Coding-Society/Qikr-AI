extends RefCounted
## Knows the kinds of step a lesson can have and when each one is done.
##
## A step's "type" picks the check. Adding a kind of task (say "sequence" or
## "answer") means adding it here; the lesson runner and the lesson data
## format don't change.
##
## Step types now:
##   "place"  put an object of type `accepts` into the zone at node path
##            `zone` (called `zone_name` in hints). Done once that zone is full.
##
## is_done() reads the world as plain data, so it can be tested with no scene:
##   {"zones": {"<node path>": {"filled": true, "objects": ["cpu"]}}}

const TYPES := ["place"]


## What's wrong with a step's data for its type ([] when it's fine).
static func problems(step: Dictionary, where: String) -> PackedStringArray:
	var found := PackedStringArray()
	match step.get("type"):
		"place":
			for key in ["zone", "zone_name", "accepts"]:
				if typeof(step.get(key)) != TYPE_STRING or step[key] == "":
					found.append("%s.%s: must be text" % [where, key])
		_:
			found.append("%s.type: must be one of %s" % [where, ", ".join(TYPES)])
	return found


## True when the step takes this kind of object (a spec with a "type").
static func accepts(step: Dictionary, object: Dictionary) -> bool:
	match step.get("type"):
		"place":
			return step.has("accepts") and str(object.get("type", "")) == str(step.accepts)
	return false


## The object types a step can be done with, for checking the lesson's data.
static func object_types(step: Dictionary) -> PackedStringArray:
	match step.get("type"):
		"place":
			return PackedStringArray([str(step.get("accepts", ""))])
	return PackedStringArray()


## True when the world shows the step is done.
static func is_done(step: Dictionary, world: Dictionary) -> bool:
	match step.get("type"):
		"place":
			var zone: Dictionary = world.get("zones", {}).get(step.get("zone", ""), {})
			return zone.get("filled", false)
	return false
