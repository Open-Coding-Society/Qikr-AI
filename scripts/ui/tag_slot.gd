extends Node3D
## The look of a slot a name card goes in: a frame the shape of a card, a
## leader line to the part it names, and a dot on that part. It sits on a
## SnapZone as its "Look" child, with "Frame", "Slot", "Line" and "Dot".
##
## The dot lights up while a card is held near the slot, so the player can
## see which slot a drop will land in. Any card lights it, not only the right
## one, so it never gives the answer away. Once the right card is in, the
## line goes solid and turns green with the dot.
##
## Every color comes from ui_theme.gd.

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

@onready var zone: Area3D = get_parent() as Area3D
@onready var line: MeshInstance3D = get_node_or_null("Line")
@onready var dot: MeshInstance3D = get_node_or_null("Dot")

var _lit := false
var _placed := false


func _ready() -> void:
	if zone and zone.has_signal("snapped"):
		zone.snapped.connect(func(_zone, _object) -> void: _set_placed(true))
		zone.removed.connect(func(_zone, _object) -> void: _set_placed(false))
	_paint()


func _process(_delta: float) -> void:
	var near := not _placed and _card_near()
	if near != _lit:
		_lit = near
		_paint()


## True while the dot is lit for a card held near the slot.
func is_lit() -> bool:
	return _lit


func is_placed() -> bool:
	return _placed


## The line's color now.
func line_color() -> Color:
	return (line.material_override as StandardMaterial3D).albedo_color if line and line.material_override else UiTheme.CLEAR


func _set_placed(placed: bool) -> void:
	_placed = placed
	_lit = false
	_paint()


## A held object of a kind this group of slots takes, within reach.
func _card_near() -> bool:
	if zone == null or not is_inside_tree():
		return false
	for object in get_tree().get_nodes_in_group(&"grabbable"):
		if object.is_held and _takes(object) and object.global_position.distance_to(zone.global_position) <= UiTheme.TAG_NEAR:
			return true
	return false


## True when this slot or one of its siblings is for this kind of object.
func _takes(object: Node) -> bool:
	for sibling in zone.get_parent().get_children():
		if sibling is Area3D and sibling.get("accepts") == object.get("object_type"):
			return true
	return false


func _paint() -> void:
	if line:
		line.material_override = UiTheme.tag_material(UiTheme.TAG_EDGE_GOOD if _placed else UiTheme.TAG_LINE)
	if dot:
		var color := UiTheme.TAG_DOT
		if _placed:
			color = UiTheme.TAG_EDGE_GOOD
		elif _lit:
			color = UiTheme.TAG_DOT_HOT
		dot.material_override = UiTheme.tag_material(color)
		dot.scale = Vector3.ONE * (1.6 if _lit else 1.0)
