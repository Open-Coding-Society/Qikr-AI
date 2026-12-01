extends "res://scripts/ui/screen_3d.gd"
## The tutor's panel in a lesson: what the tutor says, the steps and how far
## along the player is, and the Hint and Leave buttons.
##
## It only displays. The words come from TutorService (so a real AI tutor
## shows up here with no change), and the steps from the lesson runner; the
## lesson scene passes both in.

const UITheme := preload("res://scripts/ui/ui_theme.gd")

## The player asked for a hint, or to leave the lesson.
signal hint_pressed
signal exit_pressed

## How a message is framed: plain, praise or a correction.
const KINDS := {
	"info": [UITheme.SURFACE, UITheme.HAIRLINE],
	"good": [UITheme.GOOD_SOFT, UITheme.GOOD],
	"warn": [UITheme.WARN_SOFT, UITheme.WARN],
}

var hint_button: Button
var exit_button: Button
## What is on the panel now, for tests and logs.
var message := ""
var message_kind := "info"

var _title: Label
var _bubble: PanelContainer
var _message: Label
var _count: Label
var _bar: ProgressBar
var _rows: VBoxContainer
var _scroll: ScrollContainer


func _ready() -> void:
	super._ready()
	var glass := UITheme.glass_panel(36)
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(glass)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	glass.add_child(row)
	row.add_child(_talk_side())
	row.add_child(_steps_side())
	show_message(message, message_kind)


## Names the lesson under the tutor's name.
func set_lesson(title: String) -> void:
	_title.text = title
	refresh()


## Shows what the tutor says. `kind` is "info", "good" or "warn".
func show_message(text: String, kind := "info") -> void:
	message = text
	message_kind = kind if KINDS.has(kind) else "info"
	if _message == null:
		return
	_message.text = text
	var look: Array = KINDS[message_kind]
	_bubble.add_theme_stylebox_override("panel", UITheme.box(look[0], UITheme.RADIUS_CARD, look[1], 2, 30))
	refresh()


## Shows the steps. Each is {title, state}; state is "done", "current",
## "open" (can be done now) or "locked".
func set_steps(steps: Array) -> void:
	for old in _rows.get_children():
		_rows.remove_child(old)
		old.queue_free()
	var done := 0
	var current_row: Control = null
	for step in steps:
		var state: String = step.get("state", "locked")
		if state == "done":
			done += 1
		var line := _step_row(str(step.get("title", "")), state)
		_rows.add_child(line)
		if state == "current":
			current_row = line
	_count.text = "%d of %d done" % [done, steps.size()]
	_bar.value = float(done) / float(maxi(steps.size(), 1))
	if current_row:
		_show_row.call_deferred(current_row)
	refresh()


## Scrolls the list so the current step can be seen.
func _show_row(row: Control) -> void:
	if is_instance_valid(row) and row.is_inside_tree() and _scroll.is_ancestor_of(row):
		_scroll.ensure_control_visible(row)
		refresh()


## Turns the Hint button off once the lesson is over.
func set_buttons_enabled(on: bool) -> void:
	hint_button.disabled = not on
	refresh()


## Everything on the panel as plain text, for tests and logs.
func text() -> String:
	var lines := PackedStringArray([_title.text, message, _count.text])
	for line in _rows.get_children():
		lines.append("%s %s" % [line.get_meta("state"), line.get_meta("title")])
	return "\n".join(lines)


func _talk_side() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = 1.7
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	var face := PanelContainer.new()
	face.custom_minimum_size = Vector2(68, 68)
	face.add_theme_stylebox_override("panel", UITheme.box(UITheme.ACCENT, UITheme.RADIUS_PILL))
	var letter := UITheme.label("Q", UITheme.SIZE_CARD_TITLE, UITheme.ON_ACCENT, UITheme.bold())
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	face.add_child(letter)
	header.add_child(face)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(UITheme.heading("Your tutor", UITheme.SIZE_CARD_TITLE))
	_title = UITheme.label("", UITheme.SIZE_SMALL, UITheme.TEXT_MUTED)
	_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	names.add_child(_title)
	header.add_child(names)
	column.add_child(header)

	_bubble = UITheme.surface(30)
	_bubble.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_message = UITheme.label("", UITheme.SIZE_SPEECH, UITheme.TEXT)
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bubble.add_child(_message)
	column.add_child(_bubble)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 18)
	hint_button = UITheme.primary_button("Give me a hint")
	hint_button.name = "Hint"
	hint_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_button.pressed.connect(func() -> void: hint_pressed.emit())
	buttons.add_child(hint_button)
	exit_button = UITheme.secondary_button("Leave lesson")
	exit_button.name = "Leave"
	exit_button.pressed.connect(func() -> void: exit_pressed.emit())
	buttons.add_child(exit_button)
	column.add_child(buttons)
	return column


func _steps_side() -> Control:
	var card := UITheme.surface(26)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	card.add_child(column)
	_count = UITheme.label("", UITheme.SIZE_SMALL, UITheme.TEXT_SOFT, UITheme.semibold())
	column.add_child(_count)
	_bar = UITheme.progress_bar()
	column.add_child(_bar)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 10)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	return card


func _step_row(title: String, state: String) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	line.set_meta("state", state)
	line.set_meta("title", title)
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(18, 18)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := UITheme.CLEAR
	var ring := UITheme.HAIRLINE_STRONG
	var color := UITheme.TEXT_MUTED
	var font: Font = null
	match state:
		"done":
			fill = UITheme.GOOD
			ring = UITheme.GOOD
			color = UITheme.TEXT_SOFT
		"current":
			fill = UITheme.ACCENT
			ring = UITheme.ACCENT
			color = UITheme.TEXT
			font = UITheme.semibold()
		"open":
			color = UITheme.TEXT_SOFT
	dot.add_theme_stylebox_override("panel", UITheme.box(fill, UITheme.RADIUS_PILL, ring, 2))
	line.add_child(dot)
	var name_label := UITheme.label(title, UITheme.SIZE_STEP, color, font)
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(name_label)
	return line
