@tool

extends MeshInstance3D
class_name Goal3D

@export var move_by_amount = Vector2i.ZERO:
	set(value):
		loc += value

@export var loc = Vector2i.ZERO

@export var id = 0

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	global_position = global_position.move_toward(expand(get_loc(), global_position.y), 0.25)

	get_surface_override_material(0).albedo_color = Events.colors[id]

func get_loc():
	if get_parent() != null and (get_parent() is ShapeThreeD):
		return get_parent().loc + loc
	else:
		return loc

func set_loc(new_loc: Vector2i):
	loc = new_loc

func move_by():
	loc += move_by_amount
	notify_property_list_changed()
	pass

func expand(v: Vector2i, y: float) -> Vector3:
	return Vector3(v.x, y, v.y)