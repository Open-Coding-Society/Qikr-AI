extends "res://scripts/ui/screen_3d.gd"
## The panel a player opens in the middle of a lesson: the lesson's name, how
## far along they are, and four buttons. It only shows the buttons and says
## which one was pressed; what each one does is up to the lesson scene.
##
## It starts hidden. The lesson scene calls open() and close(), and listens
## for the four signals.
##
## "Restart lesson" throws away the player's progress, so one press is not
## enough: the first press asks "Press again to restart", the second one
## sends restart_pressed.

const UITheme := preload("res://scripts/ui/ui_theme.gd")

## The player pressed one of the four buttons.
signal resume_pressed
signal repeat_pressed
signal restart_pressed
signal menu_pressed

const RESTART_TEXT := "Restart lesson"
const RESTART_SURE_TEXT := "Press again to restart"

var resume_button: Button
var repeat_button: Button
var restart_button: Button
var menu_button: Button

var _title: Label
var _progress: Label
var _chip_label: Label
var _title_text := ""
var _progress_text := ""


## Made for a panel of 0.8 m by 0.8 m at 1000 pixels per meter (800 by 800).
func _init() -> void:
	size = Vector2(0.8, 0.8)
	pixels_per_meter = 1000.0


func _ready() -> void:
	super._ready()
	var glass := UITheme.glass_panel(48)
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(glass)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	glass.add_child(column)

	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	var chip := UITheme.chip("Paused", UITheme.ACCENT_SOFT, UITheme.ACCENT_HOVER)
	_chip_label = chip.get_child(0)
	head.add_child(chip)
	_title = UITheme.heading(_title_text, UITheme.SIZE_HEADING)
	head.add_child(_title)
	_progress = UITheme.label(_progress_text, UITheme.SIZE_BODY, UITheme.TEXT_MUTED)
	_progress.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(_progress)
	column.add_child(head)

	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 18)
	buttons.size_flags_vertical = Control.SIZE_EXPAND_FILL
	resume_button = _add_button(buttons, UITheme.primary_button("Resume"), "Resume")
	repeat_button = _add_button(buttons, UITheme.secondary_button("What do I do next?"), "Repeat")
	restart_button = _add_button(buttons, UITheme.secondary_button(RESTART_TEXT), "Restart")
	menu_button = _add_button(buttons, UITheme.secondary_button("All lessons"), "Menu")
	column.add_child(buttons)

	resume_button.pressed.connect(func() -> void:
		_reset_restart()
		resume_pressed.emit())
	repeat_button.pressed.connect(func() -> void:
		_reset_restart()
		repeat_pressed.emit())
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(func() -> void:
		_reset_restart()
		menu_pressed.emit())
	visible = false


## Names the lesson. It can be called before the panel is in the tree.
func set_lesson(title: String) -> void:
	_title_text = title
	if _title:
		_title.text = title
	refresh()


## The line under the title, such as "5 of 14 steps done".
func set_progress(text: String) -> void:
	_progress_text = text
	if _progress:
		_progress.text = text
	refresh()


## Shows the panel. "Restart lesson" starts out unarmed.
func open() -> void:
	_reset_restart()
	visible = true
	refresh()


## Hides the panel.
func close() -> void:
	_reset_restart()
	visible = false
	refresh()


func is_open() -> bool:
	return visible


## Everything on the panel as plain text, for tests and logs.
func text() -> String:
	var lines := PackedStringArray([_chip_label.text, _title.text, _progress.text])
	for button in [resume_button, repeat_button, restart_button, menu_button]:
		lines.append(button.text)
	return "\n".join(lines)


func _add_button(column: VBoxContainer, button: Button, node_name: String) -> Button:
	button.name = node_name
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(button)
	return button


## The first press asks to be sure; the second one is the real press.
func _on_restart_pressed() -> void:
	if restart_button.text == RESTART_TEXT:
		restart_button.text = RESTART_SURE_TEXT
		refresh()
		return
	_reset_restart()
	restart_pressed.emit()


func _reset_restart() -> void:
	if restart_button and restart_button.text != RESTART_TEXT:
		restart_button.text = RESTART_TEXT
		refresh()
