extends "res://scripts/ui/screen_3d.gd"
## The lesson picker: one large panel with a full-image hero for the chosen
## lesson and a column of picture cards for the rest.
##
## Everything on it comes from data/lessons.json (and the save, for scores),
## so a new lesson shows up here with no change to this file. Lessons listed
## under "coming_soon" get a card too, with the start button off.
##
## The scene only places this node and listens for `lesson_chosen`.

const UITheme := preload("res://scripts/ui/ui_theme.gd")
const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")

## The player pressed Start on a lesson that can be played.
signal lesson_chosen(lesson_id: String)
## The player pressed Settings.
signal settings_pressed

## Where lessons come from; tests pass their own catalog before _ready.
var catalog = null
## What the menu shows, in order: lessons first, then the ones coming soon.
## Each is {id, title, subject, description, image, playable, steps, minutes}.
var entries: Array[Dictionary] = []
var selected_id := ""
## Card buttons by entry id, and the hero's main button.
var cards: Dictionary = {}
var start_button: Button
var settings_button: Button

var _hero_picture: TextureRect
var _hero_chips: HBoxContainer
var _hero_title: Label
var _hero_text: Label
var _hero_note: Label
var _summary: Label
var _rings: Dictionary = {}


func _ready() -> void:
	super._ready()
	if catalog == null:
		catalog = LessonCatalog.shared()
	_read_entries()
	_build()
	var saves := _saves()
	if saves:
		saves.profile_changed.connect(_show_selected)
	if not entries.is_empty():
		select(entries[0].id)


## Shows a lesson in the hero and marks its card.
func select(id: String) -> void:
	if _entry(id).is_empty():
		return
	selected_id = id
	_show_selected()


func _read_entries() -> void:
	entries.clear()
	for lesson in catalog.lessons:
		entries.append({
			"id": lesson.id, "title": lesson.title, "subject": lesson.subject,
			"description": lesson.get("description", ""), "image": lesson.get("image", ""),
			"playable": true, "steps": lesson.steps.size(), "minutes": int(lesson.get("minutes", 0)),
		})
	for soon in catalog.coming_soon:
		entries.append({
			"id": soon.id, "title": soon.title, "subject": soon.subject,
			"description": soon.get("description", ""), "image": soon.get("image", ""),
			"playable": false, "steps": 0, "minutes": 0,
		})


func _build() -> void:
	var glass := UITheme.glass_panel(44)
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(glass)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 30)
	glass.add_child(column)
	column.add_child(_top_bar())

	var body_row := HBoxContainer.new()
	body_row.add_theme_constant_override("separation", 32)
	body_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body_row)
	body_row.add_child(_hero())
	body_row.add_child(_card_column())


func _top_bar() -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 20)
	var mark := PanelContainer.new()
	mark.custom_minimum_size = Vector2(64, 64)
	mark.add_theme_stylebox_override("panel", UITheme.box(UITheme.ACCENT, UITheme.RADIUS_SMALL))
	var letter := UITheme.label("Q", UITheme.SIZE_HEADING, UITheme.ON_ACCENT, UITheme.bold())
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.add_child(letter)
	bar.add_child(mark)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(UITheme.heading("VR Lessons", UITheme.SIZE_HEADING))
	names.add_child(UITheme.label("Step inside the lesson. Your tutor is with you.", UITheme.SIZE_SMALL, UITheme.TEXT_MUTED))
	bar.add_child(names)
	_summary = UITheme.label("", UITheme.SIZE_SMALL, UITheme.TEXT_SOFT, UITheme.semibold())
	_summary.autowrap_mode = TextServer.AUTOWRAP_OFF
	_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(_summary)
	return bar


## The big picture card for the selected lesson.
func _hero() -> Control:
	var frame := UITheme.image_frame("", "", UITheme.RADIUS_CARD + 6)
	frame.name = "Hero"
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_stretch_ratio = 1.8
	_hero_picture = frame.get_node("Picture")
	frame.add_child(UITheme.scrim(0.92))
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(margin)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override("separation", 14)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	_hero_chips = HBoxContainer.new()
	_hero_chips.add_theme_constant_override("separation", 12)
	_hero_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_hero_chips)
	_hero_title = UITheme.heading("", UITheme.SIZE_DISPLAY, true)
	column.add_child(_hero_title)
	_hero_text = UITheme.label("", UITheme.SIZE_BODY, UITheme.TEXT_SOFT)
	_hero_text.custom_minimum_size = Vector2(0, 0)
	column.add_child(_hero_text)
	column.add_child(UITheme.spacer(0, 10))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 24)
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(actions)
	start_button = UITheme.primary_button("Start lesson")
	start_button.name = "Start"
	start_button.custom_minimum_size = Vector2(320, 92)
	start_button.pressed.connect(_on_start_pressed)
	actions.add_child(start_button)
	_hero_note = UITheme.label("", UITheme.SIZE_SMALL, UITheme.TEXT_SOFT, UITheme.semibold())
	_hero_note.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hero_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hero_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_hero_note)
	settings_button = UITheme.secondary_button("Settings")
	settings_button.name = "Settings"
	settings_button.custom_minimum_size = Vector2(0, 92)
	settings_button.pressed.connect(func() -> void: settings_pressed.emit())
	actions.add_child(settings_button)
	return frame


## The column of picture cards, one per lesson.
func _card_column() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := UITheme.label("All lessons", UITheme.SIZE_SMALL, UITheme.TEXT_MUTED, UITheme.semibold())
	column.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 18)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for entry in entries:
		list.add_child(_card(entry))
	return column


func _card(entry: Dictionary) -> Button:
	var card := Button.new()
	card.name = "Card_" + str(entry.id).replace(".", "_")
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(0, 172)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	card.pressed.connect(select.bind(entry.id))
	var frame := UITheme.image_frame(entry.image, entry.id)
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	if not entry.playable:
		frame.get_node("Picture").modulate = UITheme.DIMMED
	card.add_child(frame)
	frame.add_child(UITheme.scrim(0.9))
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(margin)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	if not entry.playable:
		column.add_child(UITheme.chip("Coming soon", UITheme.SHADE, UITheme.TEXT_SOFT))
		column.add_child(UITheme.spacer(0, 8))
	column.add_child(UITheme.heading(entry.title, UITheme.SIZE_CARD_TITLE))
	column.add_child(UITheme.label(entry.subject.capitalize(), UITheme.SIZE_TINY, UITheme.TEXT_SOFT, UITheme.semibold()))
	# The ring that marks the selected card (and a faint one on hover).
	var ring := Panel.new()
	ring.name = "Ring"
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(ring)
	_rings[entry.id] = ring
	card.mouse_entered.connect(_paint_ring.bind(entry.id, true))
	card.mouse_exited.connect(_paint_ring.bind(entry.id, false))
	cards[entry.id] = card
	return card


func _paint_ring(id: String, hovered: bool) -> void:
	var color := UITheme.CLEAR
	if id == selected_id:
		color = UITheme.ACCENT
	elif hovered:
		color = UITheme.HAIRLINE_STRONG
	_rings[id].add_theme_stylebox_override("panel", UITheme.box(UITheme.CLEAR, UITheme.RADIUS_CARD, color, 5))
	refresh()


func _show_selected() -> void:
	var entry := _entry(selected_id)
	if entry.is_empty() or _hero_title == null:
		return
	_hero_picture.texture = UITheme.picture_for(entry.image, entry.id)
	_hero_picture.modulate = UITheme.UNDIMMED if entry.playable else UITheme.DIMMED
	_hero_title.text = entry.title
	_hero_text.text = entry.description
	for old in _hero_chips.get_children():
		_hero_chips.remove_child(old)
		old.queue_free()
	_hero_chips.add_child(UITheme.chip(entry.subject.capitalize(), UITheme.ACCENT, UITheme.ON_ACCENT))
	if entry.steps > 0:
		_hero_chips.add_child(UITheme.chip("%d steps" % entry.steps, UITheme.SHADE))
	if entry.minutes > 0:
		_hero_chips.add_child(UITheme.chip("About %d min" % entry.minutes, UITheme.SHADE))
	start_button.disabled = not entry.playable
	var saves := _saves()
	var progress: Dictionary = saves.progress(entry.id) if saves and entry.playable else {}
	if not entry.playable:
		start_button.text = "Coming soon"
		_hero_note.text = ""
	elif int(progress.get("completions", 0)) > 0:
		start_button.text = "Play again"
		_hero_note.text = "Best score %d   ·   Best time %s" % [int(progress.best_score), UITheme.clock_text(int(progress.best_time_s))]
	else:
		start_button.text = "Start lesson"
		_hero_note.text = ""
	if saves:
		var done := 0
		var playable := 0
		for item in entries:
			if item.playable:
				playable += 1
				if saves.is_lesson_done(item.id):
					done += 1
		_summary.text = "%s   ·   %d of %d done" % [saves.learner().name, done, playable]
	for id in _rings:
		_paint_ring(id, false)
	refresh()


func _on_start_pressed() -> void:
	var entry := _entry(selected_id)
	if not entry.is_empty() and entry.playable:
		lesson_chosen.emit(selected_id)


func _entry(id: String) -> Dictionary:
	for entry in entries:
		if entry.id == id:
			return entry
	return {}


func _saves() -> Node:
	return get_node_or_null("/root/SaveService") if is_inside_tree() else null
