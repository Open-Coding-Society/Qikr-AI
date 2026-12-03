extends "res://scripts/ui/screen_3d.gd"
## A small panel with a title and a row of choices, one of them picked:
## "Heart rate: Resting | Exercising". It only shows the choices and says
## which one was pressed; what a choice does is up to whoever listens.
##
## The lesson scene fills it from the lesson's "controls" in
## data/lessons.json, so a lesson adds one by placing this panel and writing
## the choices as data.

const UITheme := preload("res://scripts/ui/ui_theme.gd")

## The player pressed a choice.
signal chosen(id: String)

## What is on the panel, for tests and logs.
var title := ""
var note := ""
var selected := ""
var buttons: Dictionary = {}

var _title: Label
var _note: Label
var _row: HBoxContainer


func _ready() -> void:
	super._ready()
	var glass := UITheme.glass_panel(26)
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(glass)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	glass.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	_title = UITheme.heading(title, UITheme.SIZE_SMALL)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_note = UITheme.label(note, UITheme.SIZE_SMALL, UITheme.TEXT_SOFT)
	_note.autowrap_mode = TextServer.AUTOWRAP_OFF
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(_note)
	column.add_child(header)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 14)
	_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_row)


## Sets the title and the choices. Each choice is {id, label}.
func set_choices(new_title: String, options: Array) -> void:
	title = new_title
	_title.text = new_title
	for old in _row.get_children():
		_row.remove_child(old)
		old.queue_free()
	buttons.clear()
	for option in options:
		var id := str(option.get("id", ""))
		var button := UITheme.choice_button(str(option.get("label", id)))
		button.name = id
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void: chosen.emit(id))
		_row.add_child(button)
		buttons[id] = button
	select(selected)


## Marks one choice as the one in use.
func select(id: String) -> void:
	selected = id
	for key in buttons:
		UITheme.set_button_picked(buttons[key], key == id)
	refresh()


## A short line beside the title: what the choice means right now.
func set_note(text: String) -> void:
	note = text
	_note.text = text
	refresh()


## Everything on the panel as plain text, for tests and logs.
func text() -> String:
	var words := PackedStringArray()
	for id in buttons:
		words.append(("[%s]" if id == selected else "%s") % buttons[id].text)
	return "%s (%s): %s" % [title, note, " ".join(words)]
