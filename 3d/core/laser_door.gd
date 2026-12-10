@tool

extends Node3D
class_name LaserDoor3D

# A door that's open while every Receiver3D with laser_id == receiver_id is
# lit (and there's at least one). Otherwise it's closed: a solid piece of its
# shape, like a locked airlock. When a move closes it, whatever is in its cell
# is destroyed, like an airlock closing on it (player.gd crush_airlocks).

@export var move_by_amount = Vector2i.ZERO:
	set(value):
		loc += value

@export var loc = Vector2i.ZERO

@export var receiver_id := 1

@export var locked = true

var _field: MeshInstance3D
var _field_material: StandardMaterial3D
var _post_material: StandardMaterial3D
var _open_amount := 0.0  # 0 closed, 1 open; animates toward the state.

func _ready() -> void:
	_post_material = StandardMaterial3D.new()
	for corner in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		var post := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.12, 1.0, 0.12)
		post.mesh = box
		post.material_override = _post_material
		post.position = Vector3(corner.x * 0.44, 0, corner.y * 0.44)
		add_child(post, false, Node.INTERNAL_MODE_BACK)

	_field_material = StandardMaterial3D.new()
	_field_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_field_material.emission_enabled = true
	_field_material.emission_energy_multiplier = 1.5
	_field_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_field = MeshInstance3D.new()
	var field_box := BoxMesh.new()
	field_box.size = Vector3(0.8, 1.0, 0.8)
	_field.mesh = field_box
	_field.material_override = _field_material
	_field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_field, false, Node.INTERNAL_MODE_BACK)
	_open_amount = 0.0 if locked else 1.0

func _physics_process(delta: float) -> void:
	var target = expand(get_loc(), global_position.y)
	# Jumps (portals, and undoing them) snap instead of sliding across the map.
	if global_position.distance_to(target) > 1.5:
		global_position = target
	else:
		global_position = global_position.move_toward(target, 0.25)

	locked = would_lock()

	if _field == null:
		return
	_open_amount = move_toward(_open_amount, 0.0 if locked else 1.0, delta * 6.0)
	# Closed: a full-height glowing field. Open: it drops into the floor.
	var h := maxf(1.0 - _open_amount, 0.001)
	_field.scale = Vector3(1, h, 1)
	_field.position = Vector3(0, -0.5 + h / 2, 0)
	_field.visible = _open_amount < 0.999
	var color: Color = Events.colors[posmod(receiver_id, Events.colors.size())]
	_field_material.albedo_color = Color(color, 0.55)
	_field_material.emission = color
	var parent = get_parent()
	if parent is ShapeThreeD or parent is Immovable:
		_post_material.albedo_color = Events.colors[posmod(parent.id, Events.colors.size())]

# Whether this door is closed given where everything is right now. player.gd
# calls this right after a move to catch doors closing on something.
func would_lock() -> bool:
	if !is_inside_tree():
		return true
	var any := false
	for receiver in get_tree().get_nodes_in_group("receivers"):
		if receiver.laser_id != receiver_id or !receiver.is_in_group("blocks"):
			continue  # Another id, or destroyed.
		any = true
		if !receiver.receiving():
			return true
	return !any

func get_loc():
	if get_parent() != null and (get_parent() is ShapeThreeD or get_parent() is Immovable):
		return get_parent().loc + loc
	else:
		return loc

func set_loc(new_loc: Vector2i):
	loc = new_loc

func expand(v: Vector2i, y: float) -> Vector3:
	return Vector3(v.x, y, v.y)
