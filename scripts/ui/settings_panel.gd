extends "res://scripts/ui/screen_3d.gd"
## The settings screen: how the player plays (standing or seated), whether
## the real room or a black one is behind the lesson, how high
## and how big the lesson is, which hand points, whether things can be
## grabbed from afar, snap turning and how loud the sound is. Each row is a title and a
## row of choices with the saved one picked, and Done closes it.
##
## Pressing a choice saves it straight away through SaveService, so the
## choice belongs to whoever is learning now. With no save service the panel
## still works and keeps the values in memory.
##
## The rows come from ROWS, so a new setting is one more line there.

const UITheme := preload("res://scripts/ui/ui_theme.gd")

## The player pressed Done.
signal closed
## The player picked a value for a setting (it is already saved).
signal setting_changed(key: String, value)

## Every row on the panel, top to bottom. Each is {key, title, default,
## options}; each option is {label, value}. `key` is the SaveService setting.
const ROWS := [
	{"key": "comfort", "title": "Play", "default": "standing",
		"options": [{"label": "Standing", "value": "standing"}, {"label": "Seated", "value": "seated"}]},
	{"key": "room", "title": "Room", "default": "real",
		"options": [{"label": "Real room", "value": "real"}, {"label": "Black room", "value": "black"}]},
	{"key": "height", "title": "Lesson height", "default": "usual",
		"options": [{"label": "Lower", "value": "low"}, {"label": "Usual", "value": "usual"}, {"label": "Higher", "value": "high"}]},
	{"key": "reach", "title": "Lesson size", "default": "full",
		"options": [{"label": "Smaller", "value": "small"}, {"label": "Full size", "value": "full"}]},
	{"key": "pointer_hand", "title": "Pointer hand", "default": "right",
		"options": [{"label": "Left", "value": "left"}, {"label": "Right", "value": "right"}]},
	{"key": "far_grab", "title": "Snap from afar", "default": true,
		"options": [{"label": "On", "value": true}, {"label": "Off", "value": false}]},
	{"key": "snap_turn", "title": "Turning", "default": true,
		"options": [{"label": "Snap turn", "value": true}, {"label": "Off", "value": false}]},
	{"key": "motion", "title": "Motion", "default": "full",
		"options": [{"label": "Full", "value": "full"}, {"label": "Gentle", "value": "gentle"}]},
	{"key": "volume", "title": "Sound", "default": 1.0,
		"options": [{"label": "Off", "value": 0.0}, {"label": "Quiet", "value": 0.5}, {"label": "Full", "value": 1.0}]},
]
## The smallest a choice may be, so it is easy to hit with a pointer.
const BUTTON_SIZE := Vector2(140, 64)
## How wide the column of row titles is.
const TITLE_WIDTH := 300

## The save service, or null to keep values in memory. Set it before the
## panel enters the tree, or leave it to find the SaveService autoload.
var saves: Node
## Setting key to its Buttons, in the same order as its options.
var buttons: Dictionary = {}
var done_button: Button

## Setting key to the value shown as picked.
var _values: Dictionary = {}


func _ready() -> void:
	super._ready()
	if saves == null:
		saves = get_node_or_null("/root/SaveService")
	var glass := UITheme.glass_panel(40)
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(glass)
	var column := VBoxContainer.new()
	glass.add_child(column)
	column.add_child(UITheme.heading("Settings", UITheme.SIZE_HEADING))
	column.add_child(UITheme.spacer(0, 18))
	for row in ROWS:
		column.add_child(_row(row))
		column.add_child(UITheme.spacer(0, 16))
	var gap := UITheme.spacer()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(gap)
	done_button = UITheme.primary_button("Done")
	done_button.custom_minimum_size = Vector2(240, 84)
	done_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	done_button.pressed.connect(_on_done)
	column.add_child(done_button)
	if saves and saves.has_signal("profile_changed"):
		saves.profile_changed.connect(_on_profile_changed)
	_read_values()
	visible = false


## Shows the panel with every value read fresh from the save.
func open() -> void:
	_read_values()
	visible = true
	refresh()


func close() -> void:
	visible = false


## The value shown as picked for a setting, or null for an unknown key.
func value_of(key: String):
	return _values.get(key)


## Picks a value for a setting, just as pressing its button does: saves it,
## marks the button and says so. False for an unknown key or value.
func choose(key: String, value) -> bool:
	var row := _row_for(key)
	if row.is_empty():
		return false
	var index := _index_of(row, value)
	if index < 0:
		return false
	var picked = row.options[index].value
	_values[key] = picked
	if saves:
		saves.set_setting(key, picked)
	_mark(key)
	setting_changed.emit(key, picked)
	refresh()
	return true


## Everything on the panel as plain lines, for tests and logs:
## "Play: [Standing] Seated".
func text() -> String:
	var lines := PackedStringArray(["Settings"])
	for row in ROWS:
		var words := PackedStringArray()
		var options: Array = row.options
		for i in options.size():
			var picked: bool = _same(options[i].value, _values.get(row.key))
			words.append(("[%s]" if picked else "%s") % options[i].label)
		lines.append("%s: %s" % [row.title, " ".join(words)])
	lines.append(done_button.text)
	return "\n".join(lines)


## One row: the title on the left and its choices on the right.
func _row(row: Dictionary) -> HBoxContainer:
	var line := HBoxContainer.new()
	var title := UITheme.label(row.title, UITheme.SIZE_BODY)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.custom_minimum_size = Vector2(TITLE_WIDTH, 0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(title)
	var choices := HBoxContainer.new()
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(choices)
	var key: String = row.key
	var list: Array[Button] = []
	for option in row.options:
		var button := UITheme.choice_button(str(option.label))
		button.custom_minimum_size = BUTTON_SIZE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value = option.value
		button.pressed.connect(func() -> void: choose(key, value))
		choices.add_child(button)
		list.append(button)
	buttons[key] = list
	return line


## Reads every value from the save, or keeps the ones in memory when there
## is no save. A saved value that isn't one of the options shows the default.
func _read_values() -> void:
	for row in ROWS:
		var key: String = row.key
		var value = _values.get(key, row.default)
		if saves:
			value = saves.setting(key, row.default)
		var index := _index_of(row, value)
		if index < 0:
			index = _index_of(row, row.default)
		_values[key] = row.options[index].value
		_mark(key)
	refresh()


## Shows the picked button of a row filled and the others plain.
func _mark(key: String) -> void:
	var row := _row_for(key)
	var list: Array = buttons.get(key, [])
	for i in list.size():
		UITheme.set_button_picked(list[i], _same(row.options[i].value, _values.get(key)))


func _row_for(key: String) -> Dictionary:
	for row in ROWS:
		if row.key == key:
			return row
	return {}


## Where a value sits in a row's options, or -1 when it isn't one of them.
func _index_of(row: Dictionary, value) -> int:
	var options: Array = row.options
	for i in options.size():
		if _same(options[i].value, value):
			return i
	return -1


## True when two values are the same setting. Numbers match whole or not
## (a save file may give 1 back for 1.0), but a number never matches a word
## or a true or false.
static func _same(a, b) -> bool:
	var numbers := [TYPE_INT, TYPE_FLOAT]
	if typeof(a) in numbers and typeof(b) in numbers:
		return is_equal_approx(float(a), float(b))
	return typeof(a) == typeof(b) and a == b


func _on_done() -> void:
	close()
	closed.emit()


## Someone else changed the save (a new learner signed in, say): show it.
func _on_profile_changed() -> void:
	if visible:
		_read_values()
