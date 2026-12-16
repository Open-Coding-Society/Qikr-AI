extends Node3D
## The one pointer for every panel: the mouse on a laptop, a ray from a
## controller in the headset. It aims at Screen3D panels and passes moves,
## clicks and scrolls to their UI. Nothing else knows which is in use.
##
## Headset: point with the controller, pull the trigger to click, push the
## thumbstick up or down to scroll. A thin ray and a dot show where it points.
##
## A ray that lands just beside a button snaps onto it, so buttons are easy
## to press from across the room; the dot shows where the click will land.
##
## A hand that is carrying an object doesn't click: `grabber` is asked first.

## The camera the mouse looks through (laptop).
@export var camera: Camera3D
## The controller that points (headset). Left empty on a laptop.
@export var hand: XRController3D
## How far the pointer reaches (meters).
@export var reach := 6.0
## Controller actions that click.
@export var click_actions: PackedStringArray = ["trigger_click", "select_button"]
@export var ray_color := Color(1, 1, 1, 0.55)
## Pointing just beside a button on a panel snaps onto it (the "Snap from
## afar" setting), within this far of it (meters on the panel).
@export var snap_to_buttons := true
@export var snap_distance := 0.04

## The grab layer, so a hand that just picked something up doesn't also click.
var grabber: Node = null
var in_vr := false

var _screen = null
var _pixel := Vector2(-1, -1)
var _ray: MeshInstance3D
var _dot: MeshInstance3D
var _scroll_cooldown := 0.0
var _vr_wanted := false
var _pressed_on = null


func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = ray_color
	material.no_depth_test = true
	material.render_priority = 10
	var beam := CylinderMesh.new()
	beam.top_radius = 0.0015
	beam.bottom_radius = 0.0015
	beam.height = 1.0
	beam.radial_segments = 6
	beam.rings = 1
	beam.material = material
	_ray = MeshInstance3D.new()
	_ray.name = "Ray"
	_ray.mesh = beam
	_ray.visible = false
	_ray.top_level = true
	add_child(_ray)
	var ball := SphereMesh.new()
	ball.radius = 0.006
	ball.height = 0.012
	ball.radial_segments = 12
	ball.rings = 6
	var dot_material: StandardMaterial3D = material.duplicate()
	dot_material.albedo_color = Color(ray_color, 1.0)
	ball.material = dot_material
	_dot = MeshInstance3D.new()
	_dot.name = "Dot"
	_dot.mesh = ball
	_dot.visible = false
	_dot.top_level = true
	add_child(_dot)


## Switches to the controller (headset) or the mouse (laptop).
func use_vr(on: bool) -> void:
	_vr_wanted = on
	in_vr = on and hand != null
	_ray.visible = in_vr
	_dot.visible = false
	if in_vr and not hand.button_pressed.is_connected(_on_hand_pressed):
		hand.button_pressed.connect(_on_hand_pressed)
		hand.button_released.connect(_on_hand_released)


## Points with another controller. The old one stops clicking.
func set_hand(new_hand: XRController3D) -> void:
	if new_hand == hand:
		return
	if hand and hand.button_pressed.is_connected(_on_hand_pressed):
		hand.button_pressed.disconnect(_on_hand_pressed)
		hand.button_released.disconnect(_on_hand_released)
	hand = new_hand
	use_vr(_vr_wanted)


## The screen being pointed at, or null.
func screen_under():
	return _screen


## Every drawn frame, so the ray never lags behind the hand.
func _process(delta: float) -> void:
	if not in_vr:
		return
	# A controller that is asleep or set down reports no pose: no ray then.
	if not hand.get_has_tracking_data():
		_ray.visible = false
		_dot.visible = false
		_aim({})
		return
	_ray.visible = true
	var from := hand.global_position
	var forward := -hand.global_transform.basis.z
	var hit := _cast(from, forward)
	var length := reach if hit.is_empty() else from.distance_to(hit.position)
	_ray.global_transform = ray_transform(from, forward, length)
	_aim(hit)
	# The ray only shows on a panel, and never from a hand that is carrying
	# something, so it doesn't draw across the lesson.
	_ray.visible = _screen != null and not _busy_grabbing()
	_dot.visible = _ray.visible
	if _screen:
		# The dot sits where a click would land, which may be a button it
		# snapped onto.
		_dot.global_position = _screen.pixel_to_world(_pixel)
	_scroll_cooldown = maxf(0.0, _scroll_cooldown - delta)
	var stick := hand.get_vector2("primary")
	if absf(stick.y) > 0.6 and _scroll_cooldown == 0.0 and _screen:
		_screen.pointer_scroll(_pixel, -1 if stick.y > 0 else 1)
		_scroll_cooldown = 0.12


func _unhandled_input(event: InputEvent) -> void:
	if in_vr or camera == null:
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var from := camera.project_ray_origin(event.position)
		_aim(_cast(from, camera.project_ray_normal(event.position)))
		if event is InputEventMouseButton:
			if event.pressed and _screen:
				_pressed_on = _screen
				_screen.pointer_button(_pixel, true, event.button_index)
				# The click was for the panel: the grab layer must not see it.
				get_viewport().set_input_as_handled()
			elif not event.pressed and _pressed_on:
				if is_instance_valid(_pressed_on):
					_pressed_on.pointer_button(_pixel, false, event.button_index)
				_pressed_on = null


## Points at whatever `hit` is: tells the screen under it, and the one it left.
func _aim(hit: Dictionary) -> void:
	var screen = null
	if not hit.is_empty() and hit.collider.has_meta("screen"):
		screen = hit.collider.get_meta("screen")
		# A panel only shows from the front, so it can't be pressed from behind.
		if screen.global_transform.basis.z.dot(hit.normal) < 0.0:
			screen = null
	if screen != _screen and _screen and is_instance_valid(_screen):
		_screen.pointer_exit()
	_screen = screen
	if _screen:
		_pixel = _screen.world_to_pixel(hit.position)
		if snap_to_buttons:
			_pixel = _screen.snap_pixel(_pixel, snap_distance * _screen.pixels_per_meter)
		_screen.pointer_move(_pixel)


## The ray mesh is a 1 m cylinder along its y axis: stretch y to `length`
## along `forward`, starting at `from`.
static func ray_transform(from: Vector3, forward: Vector3, length: float) -> Transform3D:
	var y := forward.normalized()
	var x := y.cross(Vector3.UP)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y)
	return Transform3D(Basis(x, y * length, z), from + y * length / 2.0)


func _cast(from: Vector3, direction: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction.normalized() * reach)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _busy_grabbing() -> bool:
	if grabber == null or grabber.get("held") == null:
		return false
	var holding = grabber.get("holding_hand")
	return holding != null and hand != null and holding.tracker == hand.tracker


func _on_hand_pressed(action: String) -> void:
	if action in click_actions and _screen and not _busy_grabbing():
		_pressed_on = _screen
		_screen.pointer_button(_pixel, true)


func _on_hand_released(action: String) -> void:
	if action in click_actions and _pressed_on:
		if is_instance_valid(_pressed_on):
			_pressed_on.pointer_button(_pixel, false)
		_pressed_on = null


## Clicks a point in the world, as the pointer would (tests and scripted
## demos). `from` is where the ray starts. True when a screen was hit.
func click_at(point: Vector3, from: Vector3) -> bool:
	_aim(_cast(from, point - from))
	if _screen == null:
		return false
	_screen.pointer_button(_pixel, true)
	_screen.pointer_button(_pixel, false)
	return true
