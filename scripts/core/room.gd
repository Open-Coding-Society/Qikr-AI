extends Node3D
## The space everything happens in: light, the player and the input layer.
## The menu and every lesson instance scenes/room.tscn and add their own
## things to it.
##
## Two ways in, picked once at start.
##
## In a headset (OpenXR is running) the app is mixed reality: the player sees
## their real room through the headset, and only the lesson's own things (the
## model, the labels, the panels) are drawn into it. There is no virtual
## room. They stand at the XROrigin3D, walk around for real, grab with the
## controllers (by hand, or from afar along a ray) and point with one of them. Flicking a thumbstick left or
## right turns the lesson around them, for small rooms.
##
## The learner can swap the real room for a plain black one in the settings
## ("room": "black"): nothing but the lesson, for a busy or bright room.
##
## On a laptop there is no real room to show, so a dark floor and sky are
## drawn (or the black room, if that is the setting) and the Camera3D is used: the mouse grabs and clicks, and dragging
## with the right button (or the arrow keys) walks the camera around `focus`.
##
## Either way `grabber` and `pointer` behave the same, so lessons don't care
## which is in use.

const MouseGrabber := preload("res://scripts/input/mouse_grabber.gd")
const VRGrabber := preload("res://scripts/input/vr_grabber.gd")
const Pointer := preload("res://scripts/input/pointer.gd")

## The player left (true) or came back (false): the headset came off or the
## system menu opened. Lessons stop their clock while away.
signal player_away(away: bool)

## Settings, comfort "seated": the headset player sits, so everything is set
## this much lower around them (meters).
const SEATED_LOWER := 0.35
## The "height" setting: how far the lesson is moved down (meters) for each
## choice, so a shorter learner can reach the top and a taller one needn't
## stoop. Minus is up.
const HEIGHTS := {"low": 0.2, "usual": 0.0, "high": -0.15}
## The "reach" setting: how big the lesson looks for each choice. Smaller
## also brings its far parts nearer, for small arms and small rooms.
const REACHES := {"small": 0.8, "full": 1.0}
## The controller buttons that open a lesson's pause panel: the left
## controller's menu button, and B or Y.
const MENU_ACTIONS := ["menu_button", "by_button"]
## Degrees one flick of the thumbstick turns the lesson around the player.
const SNAP_TURN := 30.0
## How far from the player the shell that dims the room is (meters): past
## everything a lesson shows.
const DIM_RADIUS := 6.0

## What the laptop camera looks at and walks around, and what a headset
## player's snap turn swings around (meters).
@export var focus := Vector3(0, 1.3, -1.2)
## How far the laptop camera is from `focus`, and how far it may go.
@export var distance := 2.1
@export var min_distance := 0.9
@export var max_distance := 3.5
## The laptop camera's starting angles around `focus` (degrees): left or
## right, and up or down. `max_yaw` keeps it from going behind a flat menu.
@export var yaw_degrees := 0.0
@export var pitch_degrees := 8.0
@export var max_yaw := 180.0
## In the headset, show the real room instead of a virtual one.
@export var passthrough := true

@onready var camera: Camera3D = $Camera3D
@onready var mouse_grabber: MouseGrabber = $MouseGrabber
@onready var vr_grabber: VRGrabber = $VRGrabber
@onready var xr_origin: XROrigin3D = $XROrigin3D
@onready var pointer: Pointer = $Pointer

## The grab layer in use: vr_grabber in the headset, mouse_grabber on a laptop.
var grabber: Node
## True when the app is running in a headset.
var in_vr := false

## The player pressed the menu button (Esc on a laptop). A lesson opens its
## pause panel on it.
signal menu_pressed
## True when the real room is showing behind the lesson.
var seeing_real_room := false

## How far down the lesson sits for this learner (meters, as they see it),
## and how big it looks (1 is as built). Set by place_lesson().
var lesson_lower := 0.0
var lesson_look := 1.0
## False when the learner has turned snap turning off in the settings.
var snap_turn := true
## False when the learner has turned "Snap from afar" off in the settings.
var far_grab := true

## What is behind the lesson now: "real" (the player's own room, through
## the headset), "black" (a plain black room) or "built" (the dark floor and
## sky a laptop gets, and a headset that can't show the real room).
var room_mode := "built"

var _orbiting := false
var _turn_ready := true
## The headset's XR interface (null on a laptop). Untyped so a test can
## stand in for it.
var _xr = null
var _built_environment: Environment

## How much darker than usual everything around the lesson is (0 to 1).
var dim := 0.0
var _dim: MeshInstance3D = null


func _ready() -> void:
	var xr := XRServer.find_interface("OpenXR")
	in_vr = xr != null and xr.is_initialized()
	mouse_grabber.camera = camera
	pointer.camera = camera
	_built_environment = $WorldEnvironment.environment
	if in_vr:
		_xr = xr
		start_headset(xr)
	else:
		camera.make_current()
		xr_origin.visible = false
		vr_grabber.set_process(false)
		grabber = mouse_grabber
		_place_camera()
	pointer.grabber = grabber
	apply_settings()
	pointer.use_vr(in_vr)
	var saves := get_node_or_null("/root/SaveService")
	if saves:
		saves.profile_changed.connect(apply_settings)


## Sets the room up for the headset.
func start_headset(xr: XRInterface) -> void:
	# The headset sets the frame rate, so the window's vsync must not hold it
	# back, and physics should tick as often as frames are drawn.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var rate := float(xr.get("display_refresh_rate")) if xr.get("display_refresh_rate") != null else 0.0
	if rate >= 60.0:
		Engine.physics_ticks_per_second = int(round(rate))
	get_viewport().use_xr = true
	$XROrigin3D/XRCamera3D.make_current()
	mouse_grabber.set_process_unhandled_input(false)
	grabber = vr_grabber
	for hand in [$XROrigin3D/LeftHand, $XROrigin3D/RightHand]:
		hand.button_pressed.connect(_on_hand_button)
	for signal_name in ["session_visible", "session_stopping"]:
		if xr.has_signal(signal_name):
			xr.connect(signal_name, func() -> void: player_away.emit(true))
	if xr.has_signal("session_focussed"):
		xr.connect("session_focussed", func() -> void: player_away.emit(false))


## Mixed reality: the headset's cameras show the real room, and the virtual
## floor and sky are taken away so only the lesson is drawn over it. If the
## headset can't do it, the virtual room stays.
func show_real_room(xr) -> void:
	if not xr.get_supported_environment_blend_modes().has(XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND):
		push_warning("This headset has no passthrough; keeping the virtual room")
		return
	xr.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND
	get_viewport().transparent_bg = true
	clear_virtual_room()
	seeing_real_room = true
	room_mode = "real"


## A plain black room: no floor, no sky and, in the headset, no view of the
## real room. Only the lesson is left to look at. The lights stay.
func show_black_room() -> void:
	if _xr:
		_xr.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_OPAQUE
	get_viewport().transparent_bg = false
	clear_virtual_room(Color(0.0, 0.0, 0.0, 1.0))
	seeing_real_room = false
	room_mode = "black"


## The dark floor and sky the room was built with.
func show_built_room() -> void:
	if _xr:
		_xr.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_OPAQUE
	get_viewport().transparent_bg = false
	$WorldEnvironment.environment = _built_environment
	$Floor.visible = true
	$Stage.visible = true
	seeing_real_room = false
	room_mode = "built"


## Puts the room the learner chose behind the lesson: "black", or anything
## else for the real room. Where the real room can't be shown (a laptop, a
## headset with no passthrough, a scene that turned passthrough off), that
## means the built one.
func show_room(choice: String) -> void:
	if choice == "black":
		if room_mode != "black":
			show_black_room()
		return
	if _xr and passthrough:
		if room_mode != "real":
			show_real_room(_xr)
		if room_mode == "real":
			return
	if room_mode != "built" or $WorldEnvironment.environment != _built_environment:
		show_built_room()


## Hides the virtual floor and makes the background one flat color:
## see-through for the real room, solid black for the black room. The lights
## stay, so the lesson's things are still lit.
func clear_virtual_room(background := Color(0.0, 0.0, 0.0, 0.0)) -> void:
	var environment: Environment = _built_environment.duplicate()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = background
	$WorldEnvironment.environment = environment
	$Floor.visible = false
	$Stage.visible = false


## Applies the learner's settings: the room behind the lesson, seated or
## standing, how high and how big the lesson is, which hand points,
## whether a thumbstick flick turns them, whether things can be grabbed
## from afar, and how much things move (the "motion" setting).
func apply_settings() -> void:
	var saves := get_node_or_null("/root/SaveService")
	var comfort: String = saves.setting("comfort", "standing") if saves else "standing"
	var height: String = str(saves.setting("height", "usual")) if saves else "usual"
	var reach: String = str(saves.setting("reach", "full")) if saves else "full"
	place_lesson((SEATED_LOWER if comfort == "seated" else 0.0) + float(HEIGHTS.get(height, 0.0)), float(REACHES.get(reach, 1.0)))
	var side: String = saves.setting("pointer_hand", "right") if saves else "right"
	pointer.set_hand($XROrigin3D/LeftAim if side == "left" else $XROrigin3D/RightAim)
	snap_turn = bool(saves.setting("snap_turn", true)) if saves else true
	set_far_grab(bool(saves.setting("far_grab", true)) if saves else true)
	show_room(str(saves.setting("room", "real")) if saves else "real")
	if is_inside_tree():
		get_tree().call_group(&"motion", "set_gentle", (str(saves.setting("motion", "full")) if saves else "full") == "gentle")


## Turns snapping from afar on or off, for the controllers and the mouse:
## grabbing and placing things along a ray, and the pointer snapping onto a
## button it lands just beside. Off, a controller only grabs what the hand
## is on, the mouse only drags, and a button must be hit dead on. Something picked up by a click goes home when it is turned off.
func set_far_grab(on: bool) -> void:
	far_grab = on
	if not on and grabber and grabber.picked:
		grabber.cancel()
	vr_grabber.far_grab = on
	pointer.snap_to_buttons = on
	mouse_grabber.click_to_place = on


## Moves and sizes the whole lesson for the headset player, without touching
## the lesson: `lower` meters down, and `look` times its built size (0.8 is
## four fifths). It is the player who is moved and scaled, so every part of
## the lesson, its zones and its panels stay in step with each other.
func place_lesson(lower: float, look := 1.0) -> void:
	lesson_lower = lower
	lesson_look = clampf(look, 0.5, 1.5)
	# A bigger player sees a smaller world. Growing lifts the eyes too, so
	# the drop is set in the lesson's own meters.
	xr_origin.world_scale = 1.0 / lesson_look
	xr_origin.position.y = lower / lesson_look


## Darkens everything around the lesson by `amount` (0 is as usual, 1 is
## black), so the lesson stands out: the real room seen through the headset,
## or the built floor and sky. The lesson's own things stay as bright as
## they were. It is a dark, see-through shell around the player, well
## outside the lesson, drawn before anything else see-through.
func set_dim(amount: float) -> void:
	dim = clampf(amount, 0.0, 1.0)
	if _dim == null:
		if dim <= 0.0:
			return
		_dim = _make_dim()
	_dim.visible = dim > 0.001
	(_dim.material_override as StandardMaterial3D).albedo_color = Color(0.0, 0.0, 0.0, dim)
	_dim.global_position = eye_position()
	# The built floor is nearer than the shell, so it is faded as well.
	for near in [$Floor, $Stage]:
		near.transparency = dim * 0.6


func _make_dim() -> MeshInstance3D:
	var shell := SphereMesh.new()
	shell.radius = DIM_RADIUS
	shell.height = DIM_RADIUS * 2.0
	shell.radial_segments = 24
	shell.rings = 12
	shell.flip_faces = true
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.render_priority = -100
	var node := MeshInstance3D.new()
	node.name = "Dim"
	node.mesh = shell
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	return node


## Where the player's eyes are: the headset in VR, the camera on a laptop.
func eye_position() -> Vector3:
	return $XROrigin3D/XRCamera3D.global_position if in_vr else camera.global_position


func _on_hand_button(action: String) -> void:
	if MENU_ACTIONS.has(action):
		menu_pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if in_vr:
		return
	if event.is_action_pressed("ui_cancel"):
		menu_pressed.emit()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_orbiting = event.pressed
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		orbit(0.0, 0.0, -0.15)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		orbit(0.0, 0.0, 0.15)
	elif event is InputEventMouseMotion and _orbiting:
		orbit(-event.relative.x * 0.3, event.relative.y * 0.3)


func _process(delta: float) -> void:
	if _dim and _dim.visible:
		_dim.global_position = eye_position()
	if in_vr:
		_read_snap_turn()
		return
	var turn := Input.get_axis("ui_left", "ui_right")
	var tilt := Input.get_axis("ui_down", "ui_up")
	if turn != 0.0 or tilt != 0.0:
		orbit(turn * 90.0 * delta, tilt * 60.0 * delta)


## Walks the laptop camera around `focus`: degrees left or right and up or
## down, and meters nearer or farther.
func orbit(yaw_by: float, pitch_by: float, distance_by := 0.0) -> void:
	yaw_degrees = wrapf(yaw_degrees + yaw_by, -180.0, 180.0) if max_yaw >= 180.0 else clampf(yaw_degrees + yaw_by, -max_yaw, max_yaw)
	pitch_degrees = clampf(pitch_degrees + pitch_by, -20.0, 70.0)
	distance = clampf(distance + distance_by, min_distance, max_distance)
	_place_camera()


## Swings the headset player around `focus`, so they see the lesson from
## another side without walking. Positive turns them to the right.
func turn_player(degrees: float) -> void:
	var around := Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), Vector3.ZERO)
	var placed := xr_origin.global_transform
	placed.origin -= Vector3(focus.x, 0.0, focus.z)
	placed = around * placed
	placed.origin += Vector3(focus.x, 0.0, focus.z)
	xr_origin.global_transform = placed


## A flick of either thumbstick left or right is one snap turn. The stick
## has to come back to the middle before it turns again. The pointing hand's
## stick is left alone while it is over a panel (there it scrolls).
func _read_snap_turn() -> void:
	if not snap_turn:
		return
	var push := 0.0
	for hand in [$XROrigin3D/LeftHand, $XROrigin3D/RightHand]:
		if pointer.screen_under() != null and pointer.hand and hand.tracker == pointer.hand.tracker:
			continue
		var x: float = hand.get_vector2("primary").x
		if absf(x) > absf(push):
			push = x
	if absf(push) < 0.3:
		_turn_ready = true
	elif absf(push) > 0.7 and _turn_ready:
		_turn_ready = false
		turn_player(SNAP_TURN * signf(push))


func _place_camera() -> void:
	var yaw := deg_to_rad(yaw_degrees)
	var pitch := deg_to_rad(pitch_degrees)
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	camera.global_position = focus + offset
	camera.look_at(focus, Vector3.UP)
