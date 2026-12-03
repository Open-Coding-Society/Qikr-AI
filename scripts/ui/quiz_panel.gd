extends "res://scripts/ui/screen_3d.gd"
## A question with a few answers to pick from: the quick check at the end of
## a lesson. It only shows the question and says which answer was pressed;
## the lesson scene decides what is right and tells the panel what to show.
##
## It starts hidden. ask() brings a question up. A wrong answer is crossed
## out and can't be pressed again; the right one turns green, the others
## lock, and a line under them says why it is right.

const UITheme := preload("res://scripts/ui/ui_theme.gd")

## The player pressed an answer (its place in the list, from 0), or the
## button that moves on to the next question.
signal answered(index: int)
signal next_pressed

var buttons: Array[Button] = []
var next_button: Button
## What is on the panel, for tests and logs.
var question := ""
var progress := ""
var feedback := ""
var feedback_kind := "info"

var _progress: PanelContainer
var _progress_text: Label
var _question: Label
var _choices: VBoxContainer
var _feedback: Label
var _marks: Dictionary = {}


func _ready() -> void:
	super._ready()
	var glass := UITheme.glass_panel(44)
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(glass)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	glass.add_child(column)
	_progress = UITheme.chip("", UITheme.ACCENT_SOFT, UITheme.ACCENT_HOVER)
	_progress_text = _progress.get_child(0) as Label
	column.add_child(_progress)
	_question = UITheme.heading("", UITheme.SIZE_HEADING, true)
	column.add_child(_question)
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 14)
	_choices.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_choices)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 20)
	_feedback = UITheme.label("", UITheme.SIZE_SMALL, UITheme.TEXT_SOFT)
	_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feedback.custom_minimum_size = Vector2(0, 96)
	foot.add_child(_feedback)
	next_button = UITheme.primary_button("Next")
	next_button.name = "Next"
	next_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next_button.pressed.connect(func() -> void: next_pressed.emit())
	next_button.visible = false
	foot.add_child(next_button)
	column.add_child(foot)
	visible = false


## Brings a question up. `count` is what the chip says ("Question 1 of 3").
func ask(new_question: String, choices: Array, count := "") -> void:
	question = new_question
	progress = count
	_question.text = new_question
	_progress_text.text = count
	_progress.visible = count != ""
	for old in _choices.get_children():
		_choices.remove_child(old)
		old.queue_free()
	buttons.clear()
	_marks.clear()
	for i in choices.size():
		var button := UITheme.answer_button(str(choices[i]))
		button.name = "Choice%d" % i
		button.pressed.connect(func() -> void: answered.emit(i))
		_choices.add_child(button)
		buttons.append(button)
	next_button.visible = false
	set_feedback("")
	visible = true
	refresh()


## Crosses an answer out and says why it isn't right.
func mark_wrong(index: int, why := "") -> void:
	if index < 0 or index >= buttons.size():
		return
	_marks[index] = "wrong"
	buttons[index].disabled = true
	UITheme.set_button_mark(buttons[index], "wrong")
	set_feedback(why, "warn")


## Turns the right answer green, locks the rest, and says why it is right.
## With a `next_label` a button with those words shows, to move on.
func mark_right(index: int, why := "", next_label := "") -> void:
	if index < 0 or index >= buttons.size():
		return
	_marks[index] = "right"
	for i in buttons.size():
		buttons[i].disabled = true
	UITheme.set_button_mark(buttons[index], "right")
	next_button.text = next_label
	next_button.visible = next_label != ""
	set_feedback(why, "good")


func set_feedback(text: String, kind := "info") -> void:
	feedback = text
	feedback_kind = kind
	_feedback.text = text
	UITheme.set_label_kind(_feedback, kind)
	refresh()


## "right", "wrong" or "" for an answer.
func mark_of(index: int) -> String:
	return _marks.get(index, "")


## Everything on the panel as plain text, for tests and logs.
func text() -> String:
	var lines := PackedStringArray([progress, question])
	for i in buttons.size():
		lines.append("%s %s" % [{"right": "(right)", "wrong": "(wrong)"}.get(mark_of(i), "( )"), buttons[i].text])
	lines.append(feedback)
	if next_button.visible:
		lines.append("[%s]" % next_button.text)
	return "\n".join(lines)
