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
##            Options:
##              pass_through  the object only passes through: the step is
##                            done and the object stays free to move on
##                            (a drop of blood going chamber to chamber)
##              decoys        node path -> name: other zones that look like
##                            an answer. Dropping the object there is a
##                            "wrong_place" mistake.
##              guide         false to not light up the zone when the step
##                            is next: finding the place is the task
##
##   "answer" pick the right one of a few written answers to `question`.
##            `choices` is the list of answers and `answer` the place of the
##            right one in it, counting from 0. Done once that one is picked.
##            The scene needs a scripts/ui/quiz_panel.gd named QuizPanel.
##
## is_done() reads the world as plain data, so it can be tested with no scene:
##   {"zones": {"<node path>": {"filled": true, "objects": ["label"]}},
##    "answers": {"<step id>": 1}}

const TYPES := ["place", "answer"]


## What's wrong with a step's data for its type ([] when it's fine).
static func problems(step: Dictionary, where: String) -> PackedStringArray:
	var found := PackedStringArray()
	match step.get("type"):
		"place":
			for key in ["zone", "zone_name", "accepts"]:
				if typeof(step.get(key)) != TYPE_STRING or step[key] == "":
					found.append("%s.%s: must be text" % [where, key])
			for flag in ["pass_through", "guide"]:
				if typeof(step.get(flag, false)) != TYPE_BOOL:
					found.append("%s.%s: must be true or false" % [where, flag])
			var decoys = step.get("decoys", {})
			if typeof(decoys) != TYPE_DICTIONARY:
				found.append("%s.decoys: must map node paths to names" % where)
			else:
				for path in decoys:
					if typeof(decoys[path]) != TYPE_STRING or decoys[path] == "":
						found.append("%s.decoys.%s: must be text" % [where, path])
					if path == step.get("zone"):
						found.append("%s.decoys.%s: is the step's own zone" % [where, path])
		"answer":
			if typeof(step.get("question")) != TYPE_STRING or step.question == "":
				found.append("%s.question: must be text" % where)
			var choices = step.get("choices")
			var listed: bool = typeof(choices) == TYPE_ARRAY and choices.size() >= 2 and choices.size() <= 4
			if listed:
				for choice in choices:
					listed = listed and typeof(choice) == TYPE_STRING and choice != ""
			if not listed:
				found.append("%s.choices: must be a list of two to four answers" % where)
			var right = step.get("answer")
			if not typeof(right) in [TYPE_INT, TYPE_FLOAT] or right != floorf(right) or right < 0 or (listed and right >= choices.size()):
				found.append("%s.answer: must be the place of the right choice, counting from 0" % where)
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
		"answer":
			var picked = world.get("answers", {}).get(step.get("id", ""))
			return typeof(picked) in [TYPE_INT, TYPE_FLOAT] and int(picked) == int(step.get("answer", -1))
	return false
