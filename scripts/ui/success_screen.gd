extends "res://scripts/ui/screen_3d.gd"
## The screen at the end of a lesson: score, time, mistakes, what the lesson
## taught, the tutor's last words, and what to do next.
##
## It starts hidden. The lesson scene calls show_result() with the lesson's
## data and the runner's result, and listens for the two buttons.

const UITheme := preload("res://scripts/ui/ui_theme.gd")

signal replay_pressed
signal menu_pressed

var replay_button: Button
var menu_button: Button

var _title: Label
var _tiles: Dictionary = {}
var _learned: VBoxContainer
var _tutor: Label
var _saved: Label
var _shown := {}


func _ready() -> void:
	super._ready()
	var glass := UITheme.glass_panel(52)
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(glass)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 26)
	glass.add_child(column)

	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head.add_child(UITheme.chip("Lesson complete", UITheme.GOOD_SOFT, UITheme.GOOD))
	_title = UITheme.heading("", UITheme.SIZE_DISPLAY - 8)
	head.add_child(_title)
	column.add_child(head)

	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 22)
	for key in ["Score", "Time", "Mistakes"]:
		tiles.add_child(_tile(key))
	column.add_child(tiles)

	var lower := HBoxContainer.new()
	lower.add_theme_constant_override("separation", 22)
	lower.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var learned_card := UITheme.surface(30)
	learned_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	learned_card.size_flags_stretch_ratio = 1.5
	var learned_column := VBoxContainer.new()
	learned_column.add_theme_constant_override("separation", 12)
	learned_card.add_child(learned_column)
	learned_column.add_child(UITheme.label("What you learned", UITheme.SIZE_SMALL, UITheme.TEXT_MUTED, UITheme.semibold()))
	_learned = VBoxContainer.new()
	_learned.add_theme_constant_override("separation", 10)
	learned_column.add_child(_learned)
	lower.add_child(learned_card)
	var tutor_card := UITheme.surface(30, UITheme.RADIUS_CARD, UITheme.ACCENT_SOFT)
	tutor_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tutor_column := VBoxContainer.new()
	tutor_column.add_theme_constant_override("separation", 12)
	tutor_card.add_child(tutor_column)
	tutor_column.add_child(UITheme.label("Your tutor", UITheme.SIZE_SMALL, UITheme.TEXT_MUTED, UITheme.semibold()))
	_tutor = UITheme.label("", UITheme.SIZE_SMALL + 2, UITheme.TEXT)
	tutor_column.add_child(_tutor)
	lower.add_child(tutor_card)
	column.add_child(lower)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 20)
	menu_button = UITheme.primary_button("All lessons")
	menu_button.name = "Menu"
	menu_button.custom_minimum_size = Vector2(300, 88)
	menu_button.pressed.connect(func() -> void: menu_pressed.emit())
	actions.add_child(menu_button)
	replay_button = UITheme.secondary_button("Play again")
	replay_button.name = "Replay"
	replay_button.custom_minimum_size = Vector2(260, 88)
	replay_button.pressed.connect(func() -> void: replay_pressed.emit())
	actions.add_child(replay_button)
	_saved = UITheme.label("", UITheme.SIZE_SMALL, UITheme.TEXT_MUTED)
	_saved.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_saved.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_saved.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_saved.autowrap_mode = TextServer.AUTOWRAP_OFF
	actions.add_child(_saved)
	column.add_child(actions)
	visible = false


## Fills the screen and shows it.
##   lesson      the lesson's entry from data/lessons.json
##   result      the lesson runner's result()
##   progress    SaveService.progress(lesson_id) after saving ({} if unsaved)
##   tutor_text  the tutor's last words
func show_result(lesson: Dictionary, result: Dictionary, progress: Dictionary = {}, tutor_text := "") -> void:
	_shown = {"lesson": lesson, "result": result}
	_title.text = str(lesson.get("title", ""))
	var top := int(lesson.get("score", {}).get("start", 100))
	_tiles["Score"].text = str(int(result.get("score", 0)))
	_tiles["Score"].get_meta("note").text = "out of %d" % top
	_tiles["Time"].text = UITheme.clock_text(int(result.get("duration_s", 0)))
	var best_time := int(progress.get("best_time_s", 0))
	_tiles["Time"].get_meta("note").text = "best %s" % UITheme.clock_text(best_time) if best_time > 0 else "minutes"
	var mistakes := int(result.get("mistakes", 0))
	_tiles["Mistakes"].text = str(mistakes)
	_tiles["Mistakes"].get_meta("note").text = "a clean run" if mistakes == 0 else "each one explained"
	for old in _learned.get_children():
		_learned.remove_child(old)
		old.queue_free()
	for line in lesson.get("learned", []):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		dot.add_theme_stylebox_override("panel", UITheme.box(UITheme.ACCENT, UITheme.RADIUS_PILL))
		var holder := MarginContainer.new()
		holder.add_theme_constant_override("margin_top", 12)
		holder.add_child(dot)
		row.add_child(holder)
		var words := UITheme.label(str(line), UITheme.SIZE_SMALL, UITheme.TEXT_SOFT)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		_learned.add_child(row)
	_tutor.text = tutor_text
	_saved.text = "Saved to your progress" if not progress.is_empty() else ""
	visible = true
	refresh()


## Shows the tutor's last words when they arrive after the screen is up.
func set_tutor_text(tutor_text: String) -> void:
	_tutor.text = tutor_text
	refresh()


## Everything on the screen as plain text, for tests and logs.
func text() -> String:
	var lines := PackedStringArray([_title.text])
	for key in _tiles:
		lines.append("%s: %s (%s)" % [key, _tiles[key].text, _tiles[key].get_meta("note").text])
	for row in _learned.get_children():
		lines.append("- " + row.get_child(1).text)
	lines.append(_tutor.text)
	lines.append(_saved.text)
	return "\n".join(lines)


## One stat: a small name, a big value and a note under it.
func _tile(key: String) -> Control:
	var card := UITheme.surface(26)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", -4)
	card.add_child(column)
	column.add_child(UITheme.label(key, UITheme.SIZE_SMALL, UITheme.TEXT_MUTED, UITheme.semibold()))
	var value := UITheme.heading("0", UITheme.SIZE_DISPLAY)
	column.add_child(value)
	var note := UITheme.label("", UITheme.SIZE_TINY, UITheme.TEXT_MUTED)
	column.add_child(note)
	value.set_meta("note", note)
	_tiles[key] = value
	return card
