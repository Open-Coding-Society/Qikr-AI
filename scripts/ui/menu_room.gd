extends Node3D
## The app's first scene: the room with the lesson picker in it. Choosing a
## lesson opens that lesson's scene. The picker's Settings button swaps it
## for the settings panel until Done is pressed.

const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")

@onready var menu: Node3D = $LessonMenu
@onready var settings: Node3D = get_node_or_null("SettingsPanel")

## The scene that was opened last (for tests).
var opened := ""


func _ready() -> void:
	menu.lesson_chosen.connect(open_lesson)
	if settings:
		menu.settings_pressed.connect(show_settings.bind(true))
		settings.closed.connect(show_settings.bind(false))


## Swaps the lesson picker for the settings panel, or back.
func show_settings(on: bool) -> void:
	if settings == null:
		return
	menu.visible = not on
	if on:
		settings.open()
	else:
		settings.close()
		menu.refresh()


func open_lesson(lesson_id: String) -> void:
	var lesson: Dictionary = menu.catalog.lesson(lesson_id)
	var scene: String = lesson.get("scene", "")
	if scene == "" or not ResourceLoader.exists(scene):
		push_error("Lesson %s: its scene %s doesn't exist" % [lesson_id, scene])
		return
	opened = scene
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(scene)
