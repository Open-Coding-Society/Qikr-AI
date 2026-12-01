extends RefCounted
## Stands in for an HTTP tutor: it answers after `frames` frames, like a
## request, or never when `frames` is below zero.

var frames := 1
var host: Node = null
var timeout_from_config := 0.0


func setup(config: Dictionary, service: Node) -> void:
	host = service
	timeout_from_config = float(config.get("tutor_timeout_s", 0))


func get_hint(lesson: Dictionary, step: Dictionary, context: Dictionary) -> String:
	var wait: int = context.get("wait_frames", frames)
	if wait < 0:
		await Engine.get_main_loop().create_timer(3600.0).timeout
	for i in wait:
		await Engine.get_main_loop().process_frame
	if context.get("say_nothing", false):
		return ""
	return "AI says: %s (%s, %s) in %s" % [step.get("title", ""), context.get("event", ""), context.get("object", ""), lesson.get("title", "")]
