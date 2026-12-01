extends SceneTree
## Opens a scene, waits for it to draw, and saves what the laptop camera sees
## as a PNG. For checking how panels and lessons look, and for making a
## lesson's cover picture. It needs a real window, so it can't run headless.
##
##   godot --script res://tools/shoot.gd -- res://scenes/main.tscn out.png [frames] [hide=Node,Other/Node]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("usage: godot --script res://tools/shoot.gd -- <scene> <out.png> [frames]")
		quit(2)
		return
	var hide := PackedStringArray()
	var look := {}
	for arg in args.slice(2):
		if arg.begins_with("hide="):
			hide = arg.trim_prefix("hide=").split(",", false)
		elif arg.contains("="):
			look[arg.get_slice("=", 0)] = float(arg.get_slice("=", 1))
	_shoot.call_deferred(args[0], args[1], int(args[2]) if args.size() > 2 and args[2].is_valid_int() else 40, hide, look)


## `hide` lists node paths to hide first. `look` can set the room's laptop
## camera: yaw, pitch, distance, and x / y to shift what it looks at.
func _shoot(scene_path: String, out_path: String, frames: int, hide: PackedStringArray, look: Dictionary) -> void:
	var packed := load(scene_path) as PackedScene
	if packed == null:
		print("can't load %s" % scene_path)
		quit(1)
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	for path in hide:
		var node := scene.get_node_or_null(path) as Node3D
		if node:
			node.visible = false
	var room := scene.get_node_or_null("Room")
	if room and not look.is_empty():
		room.focus += Vector3(look.get("x", 0.0), look.get("y", 0.0), 0.0)
		room.yaw_degrees = look.get("yaw", room.yaw_degrees)
		room.pitch_degrees = look.get("pitch", room.pitch_degrees)
		room.distance = look.get("distance", room.distance)
		room.orbit(0.0, 0.0)
	for i in frames:
		await process_frame
	var image := root.get_texture().get_image()
	var error := image.save_png(out_path)
	print("saved %s (%dx%d): %s" % [out_path, image.get_width(), image.get_height(), error_string(error)])
	quit(0 if error == OK else 1)
