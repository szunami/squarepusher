@tool

extends MeshInstance3D
class_name Portal3D

# A floor tile that comes in pairs. Portals with the same id are linked: when a
# block is pushed into one portal's cell, whatever sits in its partner's cell is
# pushed too, in the same direction. See player.gd.
# The id is a pairing colour, like an airlock's id, separate from shape ids.

@export var move_by_amount = Vector2i.ZERO:
	set(value):
		loc += value

@export var loc = Vector2i.ZERO

@export var id = 0

# See-through copy of a block standing on a paired portal, shown on this portal
# so the block appears in both places. Internal child: not saved in scenes.
var _ghost: MeshInstance3D
var _ghost_material: StandardMaterial3D

func _ready() -> void:
	_ghost_material = StandardMaterial3D.new()
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost = MeshInstance3D.new()
	_ghost.top_level = true
	_ghost.material_override = _ghost_material
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.visible = false
	add_child(_ghost, false, Node.INTERNAL_MODE_BACK)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	global_position = global_position.move_toward(expand(get_loc(), global_position.y), 0.25)

	get_surface_override_material(0).albedo_color = Events.colors[id]

	_update_ghost()

func _update_ghost() -> void:
	if _ghost == null:
		return
	# A block or the player standing on a paired portal.
	var shown = null
	for partner in partners():
		for node in get_tree().get_nodes_in_group("blocks") + get_tree().get_nodes_in_group("player"):
			if node is MeshInstance3D and node.get_loc() == partner.get_loc():
				shown = node
				break
		if shown != null:
			break
	if shown == null:
		_ghost.visible = false
		return
	_ghost.visible = true
	_ghost.mesh = shown.mesh
	var color := Color.WHITE
	var material = shown.get_active_material(0)
	if material is BaseMaterial3D:
		color = material.albedo_color
	color.a = 0.45
	_ghost_material.albedo_color = color
	var cell = get_loc()
	_ghost.global_position = Vector3(cell.x, shown.global_position.y, cell.y)

func get_loc():
	if get_parent() != null and (get_parent() is ShapeThreeD or get_parent() is Immovable):
		return get_parent().loc + loc
	else:
		return loc

func set_loc(new_loc: Vector2i):
	loc = new_loc

# The other portals sharing this portal's id.
func partners() -> Array:
	var result = []
	for portal in get_tree().get_nodes_in_group("portals"):
		if portal != self and portal.id == id:
			result.push_back(portal)
	return result

func expand(v: Vector2i, y: float) -> Vector3:
	return Vector3(v.x, y, v.y)
