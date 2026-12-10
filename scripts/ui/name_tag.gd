extends Node3D
## The look of a name card a student carries to a 3D model: a rounded dark
## card with a colored edge. It sits on a GrabbableObject as its "Mesh"
## child, next to the object's "Name" Label3D.
##
## The card turns to face the player, and its words turn with it, flat on
## its front. (Words that face the player by themselves while the card
## stays put slide half behind the card as soon as it is seen from the
## side.) It stays upright: it turns left and right only.
##
## On the right spot the card turns green. On a wrong spot it gives a short
## shake there, then slides back to where it came from. The object itself is
## already home by then (the lesson logic never waits for a look); only the
## card's looks travel back.
##
## Every color comes from ui_theme.gd. The scene only says which side the
## card's part is on.

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

## Which side the part is on: "right", "left", or anything else for a valve.
@export var side := ""
## Seconds of the shake on a wrong spot, and of the slide home after it.
@export var shake_time := 0.3
@export var return_time := 0.25

@onready var edge: MeshInstance3D = get_node_or_null("Edge")
@onready var card: MeshInstance3D = get_node_or_null("Card")
@onready var object: Node3D = get_parent() as Node3D

## Turn the card to face the player. Off, it keeps the way the scene set it.
@export var face_player := true

## The looks that move with the card when it shakes and turn with it when it
## faces the player, and where they rest.
var _movers: Array[Node3D] = []
var _rest: Array[Vector3] = []
var _motion: Tween
## How far the looks are from their rest places (a shake), and which way
## they face, both in the object's own space.
var _offset := Vector3.ZERO
var _facing := Basis.IDENTITY


func _ready() -> void:
	if object == null:
		set_process(false)
		return
	for node in [self, object.get_node_or_null("Name"), object.get_node_or_null("Fact")]:
		if node is Node3D:
			_movers.append(node)
			_rest.append(node.position)
		# The words lie on the card; the card does the turning.
		if node is Label3D and face_player:
			node.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	set_process(face_player)
	if object.has_signal("installed"):
		object.installed.connect(func(_object, _zone) -> void: _paint(true))
		object.removed.connect(func(_object, _zone) -> void: _paint(false))
		object.turned_away.connect(_on_turned_away)
	_paint(false)


func _process(_delta: float) -> void:
	# Grabbed again while it was still sliding home: it is in the hand now.
	if _motion and object.get("is_held"):
		_stop()
	if face_player and is_inside_tree():
		var view := get_viewport().get_camera_3d()
		if view:
			face(view.global_position)


## Turns the card, upright, to face a point in the room (the player's eyes).
func face(point: Vector3) -> void:
	var to := point - object.global_position
	to.y = 0.0
	if to.length() < 0.05:
		return
	var toward := Basis(Vector3.UP, atan2(to.x, to.z))
	var facing := object.global_transform.basis.orthonormalized().inverse() * toward
	if facing.is_equal_approx(_facing):
		return
	_facing = facing
	_move(_offset)


## Which way the card's front points now, in the room.
func front() -> Vector3:
	return (global_transform.basis.z).normalized()


## True while the card is shaking or sliding home.
func is_moving() -> bool:
	return _motion != null and _motion.is_valid() and _motion.is_running()


## The edge's color now.
func edge_color() -> Color:
	return (edge.material_override as StandardMaterial3D).albedo_color if edge and edge.material_override else UiTheme.CLEAR


func _paint(placed: bool) -> void:
	if edge:
		edge.material_override = UiTheme.tag_material(UiTheme.TAG_EDGE_GOOD if placed else UiTheme.tag_edge(side))
	if card:
		card.material_override = UiTheme.tag_material(UiTheme.TAG_CARD_GOOD if placed else UiTheme.TAG_CARD)


## The zone said no. Where the card was let go is where it shakes; the
## object goes home right after this, so the move waits a frame.
func _on_turned_away(_object, _zone) -> void:
	_shake_from.call_deferred(object.global_position)


func _shake_from(dropped_at: Vector3) -> void:
	if not is_inside_tree():
		return
	_stop()
	var offset := object.global_transform.basis.inverse() * (dropped_at - object.global_position)
	_motion = create_tween()
	_motion.tween_method(func(t: float) -> void:
		_move(offset + Vector3(sin(t * TAU * 3.0) * 0.015 * (1.0 - t), 0, 0)), 0.0, 1.0, shake_time)
	_motion.tween_method(func(t: float) -> void: _move(offset * (1.0 - t)), 0.0, 1.0, return_time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.finished.connect(_stop)
	set_process(true)


func _move(offset: Vector3) -> void:
	_offset = offset
	for i in _movers.size():
		_movers[i].transform = Transform3D(_facing, _facing * _rest[i] + offset)


func _stop() -> void:
	if _motion:
		_motion.kill()
		_motion = null
	set_process(face_player)
	_move(Vector3.ZERO)
