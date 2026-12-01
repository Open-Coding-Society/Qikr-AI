extends SceneTree
## Opens a scene, waits for it to draw, and saves what the laptop camera sees
## as a PNG. For checking how panels and lessons look, and for making a
## lesson's cover picture. It needs a real window, so it can't run headless.
##
##   godot --script res://tools/shoot.gd -- res://scenes/main.tscn out.png [frames]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("usage: godot --script res://tools/shoot.gd -- <scene> <out.png> [frames]")
		quit(2)
		return
	_shoot.call_deferred(args[0], args[1], int(args[2]) if args.size() > 2 else 40)


func _shoot(scene_path: String, out_path: String, frames: int) -> void:
	var packed := load(scene_path) as PackedScene
	if packed == null:
		print("can't load %s" % scene_path)
		quit(1)
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in frames:
		await process_frame
	if scene.has_method("pose_for_picture"):
		scene.pose_for_picture()
		for i in 10:
			await process_frame
	var image := root.get_texture().get_image()
	var error := image.save_png(out_path)
	print("saved %s (%dx%d): %s" % [out_path, image.get_width(), image.get_height(), error_string(error)])
	quit(0 if error == OK else 1)
