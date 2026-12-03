extends RefCounted
## Checks the lessons the way a person would before a demo: is the data
## right, does each lesson's scene load, and do the two agree?
##
## The catalog already checks the data field by field, and a lesson scene
## already lists what it can't find when it opens. This puts both in one
## place and adds what neither sees: a scene that isn't there, a scene made
## for another lesson, an effect on a node that doesn't exist, a missing
## cover picture, a step with no hint.
##
## Used by tools/check_lessons.gd (the command) and by the tests.

const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")
const LessonScene := preload("res://scripts/core/lesson_scene.gd")

## Things that stop a lesson from working.
var errors: PackedStringArray = []
## Things that work but look unfinished.
var warnings: PackedStringArray = []
## How many lessons were looked at.
var checked := 0


## Checks every lesson of a catalog. `host` is a node in the tree: each
## lesson's scene is opened under it for a moment, then freed.
func check(catalog, host: Node) -> void:
	for problem in catalog.errors:
		errors.append("data: " + problem)
	for lesson in catalog.lessons:
		checked += 1
		_check_words(lesson)
		_check_picture(lesson.id, lesson.get("image", ""))
		_check_scene(lesson, catalog, host)
	for entry in catalog.coming_soon:
		_check_picture(entry.id, entry.get("image", ""))


## One line for the end of a run.
func summary() -> String:
	if errors.is_empty() and warnings.is_empty():
		return "%d lesson%s checked, no problems" % [checked, "" if checked == 1 else "s"]
	return "%d lesson%s checked: %d error%s, %d warning%s" % [checked, "" if checked == 1 else "s",
		errors.size(), "" if errors.size() == 1 else "s", warnings.size(), "" if warnings.size() == 1 else "s"]


func _check_words(lesson: Dictionary) -> void:
	if lesson.get("description", "") == "":
		warnings.append("%s: no description for the lesson picker" % lesson.id)
	if lesson.get("intro", []).is_empty():
		warnings.append("%s: no intro, so the tutor opens with nothing to say" % lesson.id)
	if lesson.get("learned", []).is_empty():
		warnings.append("%s: no learned lines for the success screen" % lesson.id)
	for step in lesson.steps:
		if step.get("hint", "") == "":
			warnings.append("%s: no hint, so the Hint button has nothing to say" % step.id)
		if step.get("why", "") == "" and not step.get("tutor", {}).has("step_done"):
			warnings.append("%s: no why, so finishing it teaches nothing" % step.id)


func _check_picture(id: String, path: String) -> void:
	if path != "" and not ResourceLoader.exists(path):
		warnings.append("%s: picture %s not found" % [id, path])


func _check_scene(lesson: Dictionary, catalog, host: Node) -> void:
	var path: String = lesson.scene
	if not ResourceLoader.exists(path):
		errors.append("%s: scene %s not found" % [lesson.id, path])
		return
	var packed := load(path) as PackedScene
	if packed == null:
		errors.append("%s: %s isn't a scene" % [lesson.id, path])
		return
	var scene := packed.instantiate()
	if not scene is LessonScene:
		errors.append("%s: the root of %s needs scripts/core/lesson_scene.gd" % [lesson.id, path])
		scene.free()
		return
	if scene.lesson_id != lesson.id:
		errors.append("%s: %s has lesson_id \"%s\"" % [lesson.id, path, scene.lesson_id])
		scene.free()
		return
	scene.catalog = catalog
	scene.menu_scene = ""
	host.add_child(scene)
	for problem in scene.problems:
		errors.append("%s: %s" % [lesson.id, problem])
	for step in lesson.steps:
		for effect in step.get("effects", []):
			if not scene.get_node_or_null(str(effect.node)) is Node3D:
				errors.append("%s: effect node \"%s\" isn't in %s" % [step.id, effect.node, path])
	for part in ["Room", "TutorPanel", "SuccessScreen"]:
		if scene.get_node_or_null(part) == null:
			warnings.append("%s: %s has no %s" % [lesson.id, path, part])
	host.remove_child(scene)
	scene.free()
