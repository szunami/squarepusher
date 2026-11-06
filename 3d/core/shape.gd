@tool

extends Node3D
class_name ShapeThreeD

@export var loc = Vector2i.ZERO

@export var id = 0:
	set(value):
		for child in get_children():
			if child is Block3D or child is Floor3D:
				child.set_id(value)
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
