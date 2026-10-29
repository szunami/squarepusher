@tool

extends Node3D
class_name ShapeThreeD

@export var loc = Vector2i.ZERO

@export_tool_button("recalculate_edges") var recalculate_edges_button = recalculate_edges

@export var id = 0:
	set(value):
		for child in get_children():
			if child is Block3D or child is Floor3D:
				child.set_id(id)
		id = value


var locs = []

func get_loc():
	return loc

func set_loc(new_loc: Vector2i):
	locs.push_back(loc)
	loc = new_loc

func undo():
	if len(locs) > 0:
		loc = locs.pop_back()

func recalculate_edges():
	var d: Dictionary[Vector2i, Node3D] = {}
	for child in get_children():
		d[child.loc] = child

	# for child in get_children():
	# 	child.update_edges(!child.loc + Vector2i.UP in d, !child.loc + Vector2i.LEFT in d, !child.loc + Vector2i.DOWN in d, !child.loc + Vector2i.RIGHT in d)
