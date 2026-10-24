@tool

extends Node2D

@export var loc = Vector2i.ZERO

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	global_position = lerp(global_position, 64.0 * loc, 0.5)

func get_loc():
	return loc

func set_loc(new_loc: Vector2i):
	loc = new_loc
