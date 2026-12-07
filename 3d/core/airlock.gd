@tool

extends Node3D
class_name Airlock3D

@export var move_by_amount = Vector2i.ZERO:
	set(value):
		loc += value

@export var loc = Vector2i.ZERO

@export var id = 0

@export var models: Array[MeshInstance3D]

@export var animation_players: Array[AnimationPlayer]

@export var locked = true
var was_locked = locked

func _ready() -> void:
	for animation_player in animation_players:
		animation_player.play("Close")

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	var target = expand(get_loc(), global_position.y)
	# Jumps (portals, and undoing them) snap instead of sliding across the map.
	if global_position.distance_to(target) > 1.5:
		global_position = target
	else:
		global_position = global_position.move_toward(target, 0.25)

	for model in models:
		model.get_surface_override_material(0).albedo_color = Events.colors[id]

	var any_close = false
	for airlock in get_tree().get_nodes_in_group("airlocks"):

		var dir = Vector2.UP.rotated(rotation.y)
		dir = Vector2i(roundi(dir.x), roundi(dir.y))

		var airlock_dir = Vector2.UP.rotated(airlock.rotation.y)
		airlock_dir = Vector2i(roundi(airlock_dir.x), roundi(airlock_dir.y))

		if (airlock.get_loc() == get_loc() + dir or airlock.get_loc() == get_loc() - dir) and (airlock.get_loc() == get_loc() + airlock_dir or airlock.get_loc() == get_loc() - airlock_dir) and airlock.id == id:
			any_close = true
	locked = !any_close

	if (locked and !was_locked) or (!locked and was_locked):
		if !locked:
			print('open')
			for animation_player in animation_players:
				animation_player.play("Open")
		else:
			print('close')
			for animation_player in animation_players:
				animation_player.play("Close")	

	was_locked = locked
		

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
