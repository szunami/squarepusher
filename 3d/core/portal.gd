@tool

extends MeshInstance3D
class_name Portal3D

# Portals come in pairs: portals with the same id are linked.
# From its back and sides a portal acts like a block of its shape (in an
# Immovable it's a wall). Its open side is the mouth: whatever moves into the
# mouth is spat straight out of the paired portal's mouth, moving the way that
# mouth faces, and pushes whatever is there. Nothing ever sits on a portal.
# The three walls show the solid sides. See player.gd.
# The id is a pairing colour, like an airlock's id, separate from shape ids.

@export var move_by_amount = Vector2i.ZERO:
	set(value):
		loc += value

@export var loc = Vector2i.ZERO

@export var id = 0

# Which side the mouth opens toward (in grid terms: Up is -z, Right is +x).
@export_enum("Up", "Right", "Down", "Left") var mouth: int = 1

const MOUTH_DIRS = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

# Walls on the back and both sides; the mouth side is left open.
# Internal children: not saved in scenes.
var _walls: Array[MeshInstance3D] = []
var _wall_material: StandardMaterial3D
var _walls_for := -1  # Mouth the walls were last laid out for.

# See-through copy of a block or the player inside the pair via the partner
# portal, shown on this portal so it appears half in each side.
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

	_wall_material = StandardMaterial3D.new()
	for i in 3:
		var wall := MeshInstance3D.new()
		wall.mesh = BoxMesh.new()
		wall.material_override = _wall_material
		add_child(wall, false, Node.INTERNAL_MODE_BACK)
		_walls.append(wall)

func _layout_walls() -> void:
	var d := mouth_dir()
	var side := Vector2i(d.y, -d.x)
	var sides := [-d, side, -side]
	for i in 3:
		var n: Vector2i = sides[i]
		# The portal sits on the floor (y=-0.45); walls are a unit box tall.
		_walls[i].position = Vector3(n.x * 0.46, 0.45, n.y * 0.46)
		var mesh: BoxMesh = _walls[i].mesh
		mesh.size = Vector3(0.08, 1.0, 0.92) if n.x != 0 else Vector3(0.92, 1.0, 0.08)
	_walls_for = mouth

# Unit grid direction pointing out of the mouth.
func mouth_dir() -> Vector2i:
	return MOUTH_DIRS[mouth]

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	global_position = global_position.move_toward(expand(get_loc(), global_position.y), 0.25)

	get_surface_override_material(0).albedo_color = Events.colors[id]

	if !_walls.is_empty():
		_wall_material.albedo_color = Events.colors[id]
		if _walls_for != mouth:
			_layout_walls()

	_update_ghost()

func _update_ghost() -> void:
	if _ghost == null:
		return
	# A block or the player inside the pair through a partner portal.
	var shown: MeshInstance3D = null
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

# loc before each turn this portal moved on its own (through another portal
# without the rest of its shape), for undo.
var locs: Dictionary = {}

func move_loc(new_loc: Vector2i, turn: int):
	locs[turn] = loc
	loc = new_loc

func undo(turn: int):
	if locs.has(turn):
		loc = locs[turn]
		locs.erase(turn)

# The other portals sharing this portal's id.
func partners() -> Array:
	var result = []
	for portal in get_tree().get_nodes_in_group("portals"):
		if portal != self and portal.id == id:
			result.push_back(portal)
	return result

func expand(v: Vector2i, y: float) -> Vector3:
	return Vector3(v.x, y, v.y)
