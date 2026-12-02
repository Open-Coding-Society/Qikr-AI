extends Node3D
## The look of a name card a student carries to a 3D model: a rounded dark
## card with a colored edge. It sits on a GrabbableObject as its "Mesh"
## child, next to the object's "Name" Label3D.
##
## Every color comes from ui_theme.gd. The scene only says which side the
## card's part is on.

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

## Which side the part is on: "right", "left", or anything else for a valve.
@export var side := ""

@onready var edge: MeshInstance3D = get_node_or_null("Edge")
@onready var card: MeshInstance3D = get_node_or_null("Card")


func _ready() -> void:
	_paint(UiTheme.tag_edge(side), UiTheme.TAG_CARD)


func _paint(edge_color: Color, card_color: Color) -> void:
	if edge:
		edge.material_override = UiTheme.tag_material(edge_color)
	if card:
		card.material_override = UiTheme.tag_material(card_color)


## The edge's color now.
func edge_color() -> Color:
	return (edge.material_override as StandardMaterial3D).albedo_color if edge and edge.material_override else UiTheme.CLEAR
