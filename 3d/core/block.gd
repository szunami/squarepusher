@tool

extends MeshInstance3D
class_name Block3D


@export var move_by_amount = Vector2i.ZERO:
	set(value):
		loc += value

@export var loc = Vector2i.ZERO

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	var target = expand(get_loc(), global_position.y)
	# Jumps (portals, and undoing them) snap instead of sliding across the map.
	if global_position.distance_to(target) > 1.5:
		global_position = target
	else:
		global_position = global_position.move_toward(target, 0.25)

func get_loc():
	if get_parent() != null and (get_parent() is ShapeThreeD or get_parent() is Immovable):
		return get_parent().loc + loc
	else:
		return loc

func set_loc(new_loc: Vector2i):
	loc = new_loc

# loc before each turn this block moved on its own (through a portal without
# the rest of its shape), for undo.
var locs: Dictionary = {}

func move_loc(new_loc: Vector2i, turn: int):
	locs[turn] = loc
	loc = new_loc

func undo(turn: int):
	if locs.has(turn):
		loc = locs[turn]
		locs.erase(turn)

func expand(v: Vector2i, y: float) -> Vector3:
	return Vector3(v.x, y, v.y)

func set_id(id: int):
	get_surface_override_material(0).albedo_color = Events.colors[id]
