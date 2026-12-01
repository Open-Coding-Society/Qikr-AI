extends Node3D
## The room everything happens in: light, floor, the player and the input
## layer. The menu and every lesson instance scenes/room.tscn and add their
## own things to it.
##
## Two ways in, picked once at start. In a headset (OpenXR is running) the
## player stands at the XROrigin3D, walks around for real, grabs with the
## controllers and points with one of them. On a laptop the Camera3D is used:
## the mouse grabs and clicks, and dragging with the right button (or the
## arrow keys) walks the camera around `focus`. Either way `grabber` and
## `pointer` behave the same, so lessons don't care which is in use.

const MouseGrabber := preload("res://scripts/input/mouse_grabber.gd")
const VRGrabber := preload("res://scripts/input/vr_grabber.gd")
const Pointer := preload("res://scripts/input/pointer.gd")

## Settings, comfort "seated": the headset player sits, so the room is set
## this much lower around them (meters).
const SEATED_LOWER := 0.35

## What the laptop camera looks at and walks around (meters).
@export var focus := Vector3(0, 1.3, -1.2)
## How far the laptop camera is from `focus`, and how far it may go.
@export var distance := 2.1
@export var min_distance := 0.9
@export var max_distance := 3.5
## The laptop camera's starting angles around `focus` (degrees): left or
## right, and up or down.
@export var yaw_degrees := 0.0
@export var pitch_degrees := 8.0

@onready var camera: Camera3D = $Camera3D
@onready var mouse_grabber: MouseGrabber = $MouseGrabber
@onready var vr_grabber: VRGrabber = $VRGrabber
@onready var xr_origin: XROrigin3D = $XROrigin3D
@onready var pointer: Pointer = $Pointer

## The grab layer in use: vr_grabber in the headset, mouse_grabber on a laptop.
var grabber: Node
## True when the app is running in a headset.
var in_vr := false

var _orbiting := false


func _ready() -> void:
	var xr := XRServer.find_interface("OpenXR")
	in_vr = xr != null and xr.is_initialized()
	mouse_grabber.camera = camera
	pointer.camera = camera
	if in_vr:
		# The headset sets the frame rate, so the window's vsync must not hold it back.
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
		$XROrigin3D/XRCamera3D.make_current()
		mouse_grabber.set_process_unhandled_input(false)
		grabber = vr_grabber
	else:
		camera.make_current()
		xr_origin.visible = false
		vr_grabber.set_physics_process(false)
		grabber = mouse_grabber
		_place_camera()
	pointer.grabber = grabber
	apply_settings()
	pointer.use_vr(in_vr)
	var saves := get_node_or_null("/root/SaveService")
	if saves:
		saves.profile_changed.connect(apply_settings)


## Applies the learner's settings: seated or standing, and which hand points.
func apply_settings() -> void:
	var saves := get_node_or_null("/root/SaveService")
	var comfort: String = saves.setting("comfort", "standing") if saves else "standing"
	xr_origin.position.y = SEATED_LOWER if comfort == "seated" else 0.0
	var side: String = saves.setting("pointer_hand", "right") if saves else "right"
	pointer.set_hand($XROrigin3D/LeftAim if side == "left" else $XROrigin3D/RightAim)


## Where the player's eyes are: the headset in VR, the camera on a laptop.
func eye_position() -> Vector3:
	return $XROrigin3D/XRCamera3D.global_position if in_vr else camera.global_position


func _unhandled_input(event: InputEvent) -> void:
	if in_vr:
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
	if in_vr:
		return
	var turn := Input.get_axis("ui_left", "ui_right")
	var tilt := Input.get_axis("ui_down", "ui_up")
	if turn != 0.0 or tilt != 0.0:
		orbit(turn * 90.0 * delta, tilt * 60.0 * delta)


## Walks the laptop camera around `focus`: degrees left or right and up or
## down, and meters nearer or farther.
func orbit(yaw_by: float, pitch_by: float, distance_by := 0.0) -> void:
	yaw_degrees = wrapf(yaw_degrees + yaw_by, -180.0, 180.0)
	pitch_degrees = clampf(pitch_degrees + pitch_by, -20.0, 70.0)
	distance = clampf(distance + distance_by, min_distance, max_distance)
	_place_camera()


func _place_camera() -> void:
	var yaw := deg_to_rad(yaw_degrees)
	var pitch := deg_to_rad(pitch_degrees)
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	camera.global_position = focus + offset
	camera.look_at(focus, Vector3.UP)
