extends Node3D
## The app's first scene: the room with the lesson picker in it. Choosing a
## lesson opens that lesson's scene.

const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")

@onready var menu: Node = $LessonMenu

## The scene that was opened last (for tests).
var opened := ""


func _ready() -> void:
	menu.lesson_chosen.connect(open_lesson)


func open_lesson(lesson_id: String) -> void:
	var lesson: Dictionary = menu.catalog.lesson(lesson_id)
	var scene: String = lesson.get("scene", "")
	if scene == "" or not ResourceLoader.exists(scene):
		push_error("Lesson %s: its scene %s doesn't exist" % [lesson_id, scene])
		return
	opened = scene
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(scene)
