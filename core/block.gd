@tool

extends Node2D
class_name Block

@export var move_by_amount = Vector2i.ZERO:
	set(value):
		loc += value

@export var loc = Vector2i.ZERO

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	global_position = lerp(global_position, 64.0 * get_loc(), 0.5)

func get_loc():
	return get_parent().loc + loc

func set_loc(new_loc: Vector2i):
	loc = new_loc

func move_by():
	loc += move_by_amount
	notify_property_list_changed()
	pass
