extends Node3D
## A flat panel in the room that shows normal Godot UI (buttons, lists, text).
##
## Screen UI (CanvasLayer) doesn't show in a headset, so every panel in the
## app is one of these: the UI is drawn in a SubViewport and shown on a quad.
## The pointer (scripts/input/pointer.gd) aims at the quad, and this turns
## where it hits into mouse events for the UI, so ordinary Buttons work with
## the mouse or a controller.
##
## To keep the frame rate up, the panel is only redrawn when something on it
## changes: call refresh() after changing its controls. Pointing at it also
## redraws it, so hovers and presses show.

## Panel size in the room (meters).
@export var size := Vector2(1.6, 0.9)
## Pixels per meter of the UI texture. 1200 makes a 1.6 m panel 1920 px wide.
@export var pixels_per_meter := 1200.0
## Seconds the panel keeps redrawing after the last change or pointer move
## (long enough for a hover or press to finish animating).
@export var live_time := 0.4
## Turn the panel to keep facing the player as they walk around. It only
## turns once they are well off to one side, and then smoothly.
@export var follow_player := false
## How far off to the side (degrees) the player must be before it turns.
@export var follow_after := 30.0

var viewport: SubViewport
## Put the panel's controls under this; it fills the panel.
var ui_root: Control
## The body pointers hit. It carries a "screen" meta pointing back here.
var body: StaticBody3D

var _mesh: MeshInstance3D
var _shape: CollisionShape3D
var _last_pixel := Vector2.ZERO
var _live := 0.0
var _follow_wait := 0.0
var _turning: Tween


func _ready() -> void:
	viewport = SubViewport.new()
	viewport.name = "Viewport"
	viewport.size = Vector2i(size * pixels_per_meter)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.gui_embed_subwindows = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	ui_root = Control.new()
	ui_root.name = "UI"
	ui_root.size = Vector2(viewport.size)
	viewport.add_child(ui_root)

	var quad := QuadMesh.new()
	quad.size = size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Cut out, not blended: the panels are nearly opaque, and a cut-out quad
	# writes depth, so it sorts right against everything and costs no overdraw.
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.5
	material.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	material.albedo_texture = viewport.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_mesh = MeshInstance3D.new()
	_mesh.name = "Screen"
	_mesh.mesh = quad
	_mesh.material_override = material
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)

	body = StaticBody3D.new()
	body.name = "Body"
	body.set_meta("screen", self)
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, size.y, 0.01)
	_shape.shape = box
	body.add_child(_shape)
	add_child(body)
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()
	refresh()


func _process(delta: float) -> void:
	if follow_player:
		_follow_wait -= delta
		if _follow_wait <= 0.0:
			_follow_wait = 0.25
			_face_player()
	if _live <= 0.0:
		return
	_live -= delta
	if _live <= 0.0:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


## How far (degrees) the panel would have to turn to face a point straight on.
func angle_to(point: Vector3) -> float:
	var to_point := point - global_position
	to_point.y = 0.0
	var facing := global_transform.basis.z
	facing.y = 0.0
	if to_point.length() < 0.05 or facing.length() < 0.01:
		return 0.0
	return rad_to_deg(facing.signed_angle_to(to_point, Vector3.UP))


func _face_player() -> void:
	var view := get_viewport().get_camera_3d() if is_inside_tree() else null
	if view == null or not is_visible_in_tree():
		return
	var off := angle_to(view.global_position)
	if absf(off) < follow_after or (_turning and _turning.is_running()):
		return
	_turning = create_tween()
	_turning.tween_property(self, "rotation:y", rotation.y + deg_to_rad(off), 0.35).set_trans(Tween.TRANS_SINE)


## Redraws the panel. Call it after changing anything on it.
func refresh() -> void:
	if viewport == null:
		return
	_live = live_time
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED


## True while the panel is being redrawn each frame.
func is_live() -> bool:
	return viewport != null and viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS


## The UI pixel under a point on the panel (world space), or (-1, -1) when
## the point is off the panel.
func world_to_pixel(world_point: Vector3) -> Vector2:
	var local := to_local(world_point)
	var uv := Vector2(local.x / size.x + 0.5, 0.5 - local.y / size.y)
	if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
		return Vector2(-1, -1)
	return uv * Vector2(viewport.size)


## The world position of a UI pixel (the inverse of world_to_pixel).
func pixel_to_world(pixel: Vector2) -> Vector3:
	var uv := pixel / Vector2(viewport.size)
	return to_global(Vector3((uv.x - 0.5) * size.x, (0.5 - uv.y) * size.y, 0.0))


## The world position of the middle of a control on this panel.
func control_to_world(control: Control) -> Vector3:
	return pixel_to_world(control.get_global_rect().get_center())


## Where the pointer should act when it is at `pixel`: the same pixel when
## it is on a button or far from every one, and otherwise a point just
## inside the nearest button within `within` pixels. So a ray that lands
## just beside a button from across the room still presses it.
func snap_pixel(pixel: Vector2, within: float) -> Vector2:
	if within <= 0.0 or pixel.x < 0.0:
		return pixel
	var best := pixel
	var best_distance := within
	for button in _buttons(ui_root):
		var rect := _shown_rect(button)
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			continue
		if rect.has_point(pixel):
			return pixel
		var inside := rect.grow(-minf(4.0, minf(rect.size.x, rect.size.y) / 2.0))
		var nearest := pixel.clamp(inside.position, inside.end)
		var distance := pixel.distance_to(pixel.clamp(rect.position, rect.end))
		if distance <= best_distance:
			best = nearest
			best_distance = distance
	return best


## Every button under a control that can be pressed right now.
func _buttons(under: Control) -> Array[BaseButton]:
	var found: Array[BaseButton] = []
	for child in under.get_children():
		var control := child as Control
		if control == null or not control.visible:
			continue
		var button := control as BaseButton
		if button and not button.disabled and button.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			found.append(button)
		found.append_array(_buttons(control))
	return found


## The part of a control that shows: its rectangle, cut by every scrolling
## or clipping box it is in and by the panel's own edge.
func _shown_rect(control: Control) -> Rect2:
	var rect := control.get_global_rect().intersection(Rect2(Vector2.ZERO, Vector2(viewport.size)))
	var parent := control.get_parent() as Control
	while parent and parent != ui_root:
		if parent.clip_contents or parent is ScrollContainer:
			rect = rect.intersection(parent.get_global_rect())
		parent = parent.get_parent() as Control
	return rect


## The pointer moved over the panel. A pointer resting on one spot sends
## nothing, so a panel that is only being looked at isn't redrawn.
func pointer_move(pixel: Vector2) -> void:
	if pixel.distance_to(_last_pixel) < 1.0:
		return
	var event := InputEventMouseMotion.new()
	event.position = pixel
	event.global_position = pixel
	event.relative = pixel - _last_pixel
	_last_pixel = pixel
	viewport.push_input(event, true)
	refresh()


## The pointer's button went down or up over the panel (a click is both).
func pointer_button(pixel: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = pixel
	event.global_position = pixel
	event.button_index = button
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
	viewport.push_input(event, true)
	refresh()


## Scrolls whatever is under the pointer: positive `steps` scrolls down.
func pointer_scroll(pixel: Vector2, steps: int) -> void:
	var button := MOUSE_BUTTON_WHEEL_DOWN if steps > 0 else MOUSE_BUTTON_WHEEL_UP
	for i in absi(steps):
		pointer_button(pixel, true, button)
		pointer_button(pixel, false, button)


## The pointer left the panel.
func pointer_exit() -> void:
	pointer_move(Vector2(-100, -100))


## Clicks a control on this panel, as the pointer would (tests and demos).
func click(control: Control) -> void:
	var pixel := control.get_global_rect().get_center()
	pointer_move(pixel)
	pointer_button(pixel, true)
	pointer_button(pixel, false)


## A hidden panel can't be pointed at and isn't redrawn.
func _on_visibility_changed() -> void:
	var shown := is_visible_in_tree()
	if _shape:
		_shape.set_deferred("disabled", not shown)
	if shown:
		refresh()
	elif viewport:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
