@tool

extends Sprite2D
class_name Goal

@export var move_by_amount = Vector2i.ZERO:
	set(value):
		loc += value

@export var loc = Vector2i.ZERO

@export var id = 0

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	global_position = global_position.move_toward(64.0 * get_loc(), 16.0)

	var color = Events.colors[id]
	color.a = 0.5

	texture.gradient.set_color(0, color)

func get_loc():
	return get_parent().loc + loc

func set_loc(new_loc: Vector2i):
	loc = new_loc

func move_by():
	loc += move_by_amount
	notify_property_list_changed()
	pass
