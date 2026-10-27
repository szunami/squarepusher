@tool

extends Sprite2D
class_name AirLock

@export var move_by_amount = Vector2i.ZERO:
	set(value):
		loc += value

@export var loc = Vector2i.ZERO

@export var id = 0

@export var locked = true

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	global_position = global_position.move_toward(64.0 * get_loc(), 16.0)

	var any_close = false
	for airlock in get_tree().get_nodes_in_group("airlocks"):
		if airlock.get_loc().distance_to(get_loc()) == 1 and airlock.id == id:
			any_close = true
	locked = !any_close

	var target_alpha = 0.5
	if locked:
		target_alpha = 1.0
	var existing_color = texture.gradient.get_color(0)
	texture.gradient.set_color(0, Color(existing_color.r, existing_color.g, existing_color.b, target_alpha))

func get_loc():
	return get_parent().loc + loc

func set_loc(new_loc: Vector2i):
	loc = new_loc

func move_by():
	loc += move_by_amount
	notify_property_list_changed()
	pass
