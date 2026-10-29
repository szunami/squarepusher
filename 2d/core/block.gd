@tool

extends Node2D
class_name Block

@export var move_by_amount = Vector2i.ZERO:
	set(value):
		loc += value

@export var loc = Vector2i.ZERO

@export_tool_button("recalculate_edges") var recalculate_edges_button = recalculate_edges

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	global_position = global_position.move_toward(64.0 * get_loc(), 16.0)

func get_loc():
	if get_parent() != null and (get_parent() is Shape):
		return get_parent().loc + loc
	else:
		return loc

func set_loc(new_loc: Vector2i):
	loc = new_loc

func move_by():
	loc += move_by_amount
	notify_property_list_changed()
	pass

func recalculate_edges():
	pass