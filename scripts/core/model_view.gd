extends Node3D
## Holds an imported model (a .glb instanced as a child) and hides the parts
## of it a lesson doesn't want shown: an outer shell to see inside, a cover
## over a slot.
##
## The model stays an instance of its file, so a new version of the file is
## picked up without rebuilding the scene.

## Names of nodes inside the model to hide.
@export var hide_nodes: PackedStringArray = []


func _ready() -> void:
	for node_name in hide_nodes:
		var node := find_child(node_name, true, false) as Node3D
		if node:
			node.visible = false
		else:
			push_warning("ModelView %s: the model has no node named %s" % [name, node_name])
