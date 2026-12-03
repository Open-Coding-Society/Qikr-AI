extends "res://tests/suite.gd"
## Questions: the "answer" step type, the quiz panel
## (scripts/ui/quiz_panel.gd), and the heart lesson's quick check.
##
##   godot --headless --script res://tests/run_quiz_tests.gd

const StepChecker := preload("res://scripts/core/step_checker.gd")
const LessonCatalog := preload("res://scripts/core/lesson_catalog.gd")
const LessonRunner := preload("res://scripts/core/lesson_runner.gd")
const LessonCheck := preload("res://tools/lesson_check.gd")
const QuizPanel := preload("res://scripts/ui/quiz_panel.gd")
const GrabbableObject := preload("res://scripts/core/grabbable_object.gd")
const SnapZone := preload("res://scripts/core/snap_zone.gd")
const SaveServiceScript := preload("res://scripts/save/save_service.gd")
const TutorServiceScript := preload("res://scripts/tutor/tutor_service.gd")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")

const HEART := "res://lessons/biology/heart/heart.tscn"
const LESSON := "biology.heart"
const TEST_SAVE := "user://test_quiz_save.json"
const LABELS := ["RightAtrium", "RightVentricle", "LeftAtrium", "LeftVentricle", "Tricuspid", "Mitral"]
const FLOW := ["VenaCava", "RightAtrium", "RightVentricle", "Lungs", "LeftAtrium", "LeftVentricle", "Aorta"]
const STEP := {"id": "a.b.c", "title": "Pick", "type": "answer", "question": "Which?", "choices": ["One", "Two", "Three"], "answer": 1}

var made: Array[Node] = []
var saves: Node
var tutor: Node


func tests() -> Array:
	return [_test_answer_step_data, _test_answer_step_done, _test_panel_asks, _test_panel_marks,
		_test_panel_presses, _test_quiz_waits_for_the_valve, _test_wrong_answer, _test_right_answers_to_the_end,
		_test_questions_are_fair, _test_scene_without_a_quiz_panel]


func before_each() -> void:
	for node in made:
		if is_instance_valid(node):
			node.free()
	made.clear()
	if saves == null:
		saves = service("SaveService", SaveServiceScript)
		tutor = service("TutorService", TutorServiceScript)
	_clear_save()
	saves.use_sync(null)
	saves.use_backend(LocalSaveBackend.new(TEST_SAVE))
	tutor.use_catalog(LessonCatalog.load_from())
	tutor.use_provider("local")


func after_all() -> void:
	before_each()
	_clear_save()


func _clear_save() -> void:
	for suffix in ["", ".tmp", ".bak", ".bad"]:
		if FileAccess.file_exists(TEST_SAVE + suffix):
			DirAccess.remove_absolute(TEST_SAVE + suffix)


func _settle() -> void:
	for i in 3:
		await physics_frame
	await process_frame


func _problems(changes: Dictionary) -> PackedStringArray:
	var step := STEP.duplicate(true)
	for key in changes:
		if changes[key] == null:
			step.erase(key)
		else:
			step[key] = changes[key]
	return StepChecker.problems(step, "a.b.c")


func _has(lines: PackedStringArray, part: String) -> bool:
	for line in lines:
		if line.contains(part):
			return true
	return false


func _test_answer_step_data() -> void:
	check("a well formed question has no problems", _problems({}).is_empty(), _problems({}))
	check("it needs a question", _has(_problems({"question": null}), "a.b.c.question: must be text"))
	check("it needs a list of answers", _has(_problems({"choices": "One"}), "a.b.c.choices: must be a list of two to four answers"))
	check("one answer isn't a choice", _has(_problems({"choices": ["One"], "answer": 0}), "choices: must be a list"))
	check("five answers are too many to read on a panel", _has(_problems({"choices": ["1", "2", "3", "4", "5"]}), "choices: must be a list"))
	check("an answer can't be empty", _has(_problems({"choices": ["One", ""]}), "choices: must be a list"))
	check("the right answer must be one of them", _has(_problems({"answer": 3}), "a.b.c.answer: must be the place of the right choice"))
	check("...and a whole number", _has(_problems({"answer": 0.5}), "a.b.c.answer") and _has(_problems({"answer": "Two"}), "a.b.c.answer") and _has(_problems({"answer": -1}), "a.b.c.answer"))
	check("a question takes no object", not StepChecker.accepts(STEP, {"type": "anything"}) and StepChecker.object_types(STEP).is_empty())
	check("the real lessons, with their questions, load cleanly", LessonCatalog.load_from().errors.is_empty(), LessonCatalog.load_from().errors)


func _test_answer_step_done() -> void:
	check("with nothing picked it isn't done", not StepChecker.is_done(STEP, {}) and not StepChecker.is_done(STEP, {"answers": {}}))
	check("a wrong pick doesn't finish it", not StepChecker.is_done(STEP, {"answers": {"a.b.c": 0}}))
	check("the right pick does", StepChecker.is_done(STEP, {"answers": {"a.b.c": 1}}))
	check("an answer to another question doesn't count", not StepChecker.is_done(STEP, {"answers": {"a.b.other": 1}}))


func _panel() -> Node3D:
	var panel := QuizPanel.new()
	panel.size = Vector2(1.0, 0.7)
	panel.pixels_per_meter = 1000.0
	root.add_child(panel)
	made.append(panel)
	return panel


func _test_panel_asks() -> void:
	var panel := _panel()
	check("it starts hidden", not panel.visible)
	panel.ask("Which?", ["One", "Two", "Three"], "Question 1 of 3")
	await process_frame
	await process_frame
	check("asking shows it", panel.visible)
	check("with the count, the question and each answer", panel.text() == "Question 1 of 3\nWhich?\n( ) One\n( ) Two\n( ) Three\n", panel.text())
	var fits := true
	for button in panel.buttons:
		var rect: Rect2 = button.get_global_rect()
		fits = fits and Rect2(Vector2.ZERO, Vector2(panel.viewport.size)).encloses(rect) and rect.size.y >= 70 and rect.size.x > 600
	check("every answer fits on the panel and is easy to point at", fits)
	panel.ask("Longer?", ["A", "B", "C", "D"])
	await process_frame
	await process_frame
	var last: Rect2 = panel.buttons[3].get_global_rect()
	check("four answers still fit", panel.buttons.size() == 4 and last.end.y < panel.viewport.size.y - 100, last)
	check("a new question clears the old one", not panel.text().contains("One") and panel.progress == "")


func _test_panel_marks() -> void:
	var panel := _panel()
	panel.ask("Which?", ["One", "Two", "Three"], "Question 1 of 3")
	panel.mark_wrong(0, "Not quite.")
	check("a wrong answer is crossed out and can't be pressed again", panel.mark_of(0) == "wrong" and panel.buttons[0].disabled and not panel.buttons[1].disabled)
	check("...with the reason shown as a warning", panel.feedback == "Not quite." and panel.feedback_kind == "warn")
	panel.mark_right(1, "Yes! Because.", "Next question")
	check("the right answer is marked and everything locks", panel.mark_of(1) == "right" and panel.buttons[1].disabled and panel.buttons[2].disabled)
	check("...with why, and a way to move on", panel.feedback == "Yes! Because." and panel.feedback_kind == "good" and panel.next_button.visible and panel.next_button.text == "Next question")
	check("the text shows it all", panel.text() == "Question 1 of 3\nWhich?\n(wrong) One\n(right) Two\n( ) Three\nYes! Because.\n[Next question]", panel.text())
	panel.ask("Last?", ["A", "B"])
	panel.mark_right(0, "Yes!")
	check("the last question has no Next button", not panel.next_button.visible)
	panel.mark_wrong(9, "x")
	panel.mark_right(-1, "x")
	check("marking an answer that isn't there does nothing", panel.feedback == "Yes!")


func _test_panel_presses() -> void:
	var panel := _panel()
	var heard := []
	panel.answered.connect(func(index: int) -> void: heard.append(index))
	panel.next_pressed.connect(func() -> void: heard.append("next"))
	panel.ask("Which?", ["One", "Two", "Three"])
	await process_frame
	await process_frame
	panel.click(panel.buttons[2])
	check("pressing an answer says which", heard == [2], heard)
	panel.mark_wrong(2)
	panel.click(panel.buttons[2])
	check("a crossed out answer can't be pressed", heard == [2], heard)
	panel.mark_right(1, "Yes!", "Next question")
	await process_frame
	await process_frame
	panel.click(panel.next_button)
	check("Next says so", heard == [2, "next"], heard)


func _heart(question_delay := 0.0) -> Node3D:
	var scene: Node3D = load(HEART).instantiate()
	scene.catalog = LessonCatalog.load_from()
	scene.menu_scene = ""
	scene.finish_delay = 0.0
	scene.question_delay = question_delay
	root.add_child(scene)
	made.append(scene)
	return scene


func _put(object: GrabbableObject, zone: SnapZone) -> void:
	object.grab()
	object.global_position = zone.snap_transform().origin
	object.drop(zone)


func _play_to_the_valve(scene: Node3D) -> void:
	for node_name in LABELS:
		_put(scene.get_node("Labels/" + node_name), scene.get_node("Heart/Tags/" + node_name))
	for node_name in FLOW:
		_put(scene.get_node("BloodDrop"), scene.get_node("Heart/Flow/" + node_name))


func _test_quiz_waits_for_the_valve() -> void:
	var scene := _heart()
	await _settle()
	var panel: Node3D = scene.get_node("QuizPanel")
	check("the heart lesson has a quiz panel, hidden at first", panel is QuizPanel and not panel.visible and scene.asking == "")
	scene.answer(0)
	check("answering before a question is asked does nothing", scene.runner.mistakes() == 0 and scene.runner.state == LessonRunner.State.READY)
	_play_to_the_valve(scene)
	await _settle()
	check("no question while there is still a valve to fix", not panel.visible and scene.asking == "")
	_put(scene.get_node("NewValve"), scene.get_node("Heart/Seats/Mitral"))
	await _settle()
	check("fixing the valve brings the first question", panel.visible and scene.asking == "biology.heart.quiz_lungs" and panel.question == "Which side of the heart pumps blood to the lungs?", panel.text())
	check("...counted out of three", panel.progress == "Question 1 of 3", panel.progress)
	check("the tutor says a quick check is coming, without giving an answer away", scene.last_message.contains("Three quick questions") and not scene.last_message.contains("right side"), scene.last_message)
	check("the lesson isn't over yet", scene.runner.state == LessonRunner.State.RUNNING and not scene.success_screen.visible)

	var slow := _heart(0.3)
	await _settle()
	_play_to_the_valve(slow)
	_put(slow.get_node("NewValve"), slow.get_node("Heart/Seats/Mitral"))
	await _settle()
	check("in the lesson the question waits a moment, so the fixed valve is seen first", not slow.get_node("QuizPanel").visible)
	await create_timer(0.4).timeout
	check("then it comes up", slow.get_node("QuizPanel").visible and slow.asking == "biology.heart.quiz_lungs")


func _test_wrong_answer() -> void:
	var scene := _heart()
	await _settle()
	_play_to_the_valve(scene)
	_put(scene.get_node("NewValve"), scene.get_node("Heart/Seats/Mitral"))
	await _settle()
	var panel: Node3D = scene.get_node("QuizPanel")
	var sounds: Node = scene.get_node("Sounds")
	panel.click(panel.buttons[1])
	await _settle()
	check("a wrong answer is a mistake on that question", scene.runner.mistakes() == 1 and scene.runner.result().step_results[14].mistakes[0].kind == "wrong_answer"
		and scene.runner.result().step_results[14].mistakes[0].detail == "The left side", scene.runner.result().step_results[14])
	check("it is crossed out, and the question stays", panel.mark_of(1) == "wrong" and scene.asking == "biology.heart.quiz_lungs" and not scene.runner.is_done("biology.heart.quiz_lungs"))
	check("the tutor nudges without giving the answer", panel.feedback == "Not quite. Think back to the blue drop. Which ventricle did it leave from on its way to the lungs?" and scene.last_message == panel.feedback, panel.feedback)
	check("and the low note plays", Array(sounds.played).filter(func(sound: String) -> bool: return sound != "beat")[-1] == "wrong", sounds.played)
	check("it costs the same as any other mistake", scene.runner.score() == 95, scene.runner.score())
	panel.click(panel.buttons[0])
	await _settle()
	check("the right answer then finishes the question", scene.runner.is_done("biology.heart.quiz_lungs") and panel.mark_of(0) == "right")
	check("and says why it is right", panel.feedback == "Yes! The right side takes blood from the body and sends it to the lungs.", panel.feedback)
	check("the next question waits for the Next button", scene.asking == "biology.heart.quiz_lungs" and panel.next_button.visible and panel.question.begins_with("Which side"))


func _test_right_answers_to_the_end() -> void:
	var scene := _heart()
	await _settle()
	_play_to_the_valve(scene)
	_put(scene.get_node("NewValve"), scene.get_node("Heart/Seats/Mitral"))
	await _settle()
	var panel: Node3D = scene.get_node("QuizPanel")
	var asked := []
	for i in 3:
		asked.append("%s %s" % [panel.progress, scene.asking])
		panel.click(panel.buttons[int(scene.runner.step(scene.asking).answer)])
		await _settle()
		if panel.next_button.visible:
			panel.click(panel.next_button)
			await _settle()
	check("the three questions come in order", asked == ["Question 1 of 3 biology.heart.quiz_lungs", "Question 2 of 3 biology.heart.quiz_color", "Question 3 of 3 biology.heart.quiz_valve"], asked)
	check("the last right answer ends the lesson with full marks", scene.runner.state == LessonRunner.State.DONE and scene.runner.score() == 100 and scene.runner.mistakes() == 0)
	check("the quiz gives way to the success screen", not panel.visible and scene.success_screen.visible)
	var run: Dictionary = saves.results(LESSON)[0]
	check("each question is in the saved result, for a teacher to see", run.completed and run.step_results.size() == 17 and run.step_results[16].step_id == "biology.heart.quiz_valve" and run.step_results[16].done, run.step_results.size())
	scene.answer(0)
	check("answers after the end change nothing", scene.runner.mistakes() == 0)


func _test_questions_are_fair() -> void:
	var lesson: Dictionary = LessonCatalog.load_from().lesson(LESSON)
	var problems := []
	var places := {}
	for step in lesson.steps:
		if step.type != "answer":
			continue
		places[int(step.answer)] = true
		var right: String = step.choices[int(step.answer)]
		if step.hint.to_lower().contains(right.to_lower()):
			problems.append("%s: the hint gives the answer" % step.id)
		if step.why == "" or step.hint == "":
			problems.append("%s: needs a hint and a why" % step.id)
		for choice in step.choices:
			if choice.length() > 44:
				problems.append("%s: \"%s\" is too long for one line" % [step.id, choice])
		for event in ["next", "ask", "wrong_answer", "step_done"]:
			var words: String = await tutor.get_hint(LESSON, step.id, {"event": event, "object": "an answer"})
			if words == "" or words.contains("{") or words.contains("  "):
				problems.append("%s %s: %s" % [step.id, event, words])
	check("the heart has three questions", places.size() > 0 and lesson.steps.filter(func(step) -> bool: return step.type == "answer").size() == 3)
	check("no hint gives its answer away, every answer fits a line, and the tutor has words for each moment", problems.is_empty(), problems)
	check("the right answer isn't always in the same place", places.size() == 3, places.keys())


func _test_scene_without_a_quiz_panel() -> void:
	var scene: Node3D = load(HEART).instantiate()
	scene.catalog = LessonCatalog.load_from()
	scene.menu_scene = ""
	scene.get_node("QuizPanel").free()
	root.add_child(scene)
	made.append(scene)
	check("a lesson with questions and no quiz panel says so", _has(scene.problems, "asks a question, so"), scene.problems)
	check("...once, not once per question", Array(scene.problems).filter(func(line: String) -> bool: return line.contains("asks a question")).size() == 1)
