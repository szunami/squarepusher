@tool

extends MeshInstance3D
class_name Portal3D

# Portals come in pairs: portals with the same pair_id are linked.
# A portal is a cell with walls on its back and sides (from outside they act
# like blocks of its shape; in an Immovable they're walls) and an open mouth.
# The portal surface (the ring) is on the back wall: something in the cell
# pushed against the back goes through into the partner's cell, moving out
# of the partner's mouth. Each portal cell can hold one thing. See player.gd.
# Something partway through a portal's back is drawn on both sides: see _update_ghost.
# Two ids: pair_id picks the partner and colours the ring. The movement id
# (move_id()) is the id of the shape the portal sits in: it moves with that
# shape's blocks, and its walls take that shape's colour.

@export var move_by_amount = Vector2i.ZERO:
	set(value):
		loc += value

@export var loc = Vector2i.ZERO

@export var pair_id = 0

# Scenes saved before pair_id existed store the pairing as `id`.
func _set(property: StringName, value) -> bool:
	if property == &"id":
		pair_id = value
		return true
	return false

func _get(property: StringName):
	if property == &"id":
		return pair_id
	return null

# The id of the blocks this portal moves with: its shape's id.
func move_id() -> int:
	var parent = get_parent()
	if parent is ShapeThreeD or parent is Immovable:
		return parent.id
	return pair_id

# Which side the mouth opens toward (in grid terms: Up is -z, Right is +x).
@export_enum("Up", "Right", "Down", "Left") var mouth: int = 1

const MOUTH_DIRS = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

# Walls on the back and both sides; the mouth side is left open.
# Internal children: not saved in scenes.
var _walls: Array[MeshInstance3D] = []
var _wall_material: StandardMaterial3D
var _walls_for := -1  # Mouth the walls were last laid out for.
var _ring: MeshInstance3D
var _ring_material: StandardMaterial3D

# Portal effect: whatever is in this portal (a block or the player) is cut
# off at the portal's middle, keeping only the half on the mouth side, and the
# cut-off half is drawn coming out of the partner portal (the "ghost").
const CLIP_SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec3 clip_point;
uniform vec3 clip_normal;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (dot(world_pos - clip_point, clip_normal) < 0.0) {
		discard;
	}
	ALBEDO = albedo.rgb;
}
"""
static var _clip_shader: Shader

var _guest: MeshInstance3D = null        # What's in this portal now.
var _guest_material: ShaderMaterial      # Cuts the guest at the middle.
var _ghost: MeshInstance3D               # The partner's guest, coming out of here.
var _ghost_material: ShaderMaterial

func _ready() -> void:
	if _clip_shader == null:
		_clip_shader = Shader.new()
		_clip_shader.code = CLIP_SHADER_CODE
	_guest_material = ShaderMaterial.new()
	_guest_material.shader = _clip_shader
	_ghost_material = ShaderMaterial.new()
	_ghost_material.shader = _clip_shader
	_ghost = MeshInstance3D.new()
	_ghost.top_level = true
	_ghost.material_override = _ghost_material
	_ghost.visible = false
	add_child(_ghost, false, Node.INTERNAL_MODE_BACK)

	# Standing ring whose hole looks out of the mouth. The portal node's own
	# torus (from the scene) lies flat, so it's made invisible instead.
	_ring_material = StandardMaterial3D.new()
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.26
	torus.outer_radius = 0.4
	_ring.mesh = torus
	_ring.material_override = _ring_material
	add_child(_ring, false, Node.INTERNAL_MODE_BACK)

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
	# Turn the ring's hole (its y axis) to point out of the mouth, standing
	# against the back wall.
	var out := Vector3(d.x, 0, d.y)
	_ring.transform = Transform3D(Basis(Vector3.UP.cross(out).normalized(), PI / 2), Vector3(-d.x * 0.34, 0.45, -d.y * 0.34))
	_walls_for = mouth

# Unit grid direction pointing out of the mouth.
func mouth_dir() -> Vector2i:
	return MOUTH_DIRS[mouth]

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	global_position = global_position.move_toward(expand(get_loc(), global_position.y), 0.25)

	# Hide the scene's flat torus (see _ready); the standing ring replaces it.
	var own = get_surface_override_material(0)
	if own is BaseMaterial3D:
		own.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		own.albedo_color = Color(0, 0, 0, 0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _ring_material != null:
		_ring_material.albedo_color = Events.colors[pair_id]

	if !_walls.is_empty():
		_wall_material.albedo_color = Events.colors[move_id()]
		if _walls_for != mouth:
			_layout_walls()

	_update_ghost()

# Middle of the back wall, where the portal surface is.
func back_point() -> Vector3:
	var n := mouth_dir()
	return global_position - Vector3(n.x, 0, n.y) * 0.5

# The block or player drawn partly through this portal's back wall (in line
# with the mouth and less than half a cell from the back), or null. Something
# sitting in the portal cell isn't through it.
func find_guest() -> MeshInstance3D:
	var back := back_point()
	var here := Vector2(back.x, back.z)
	var n := Vector2(mouth_dir().x, mouth_dir().y)
	for node in get_tree().get_nodes_in_group("blocks") + get_tree().get_nodes_in_group("player"):
		if node is MeshInstance3D and node.get_parent() != get_parent() and node.is_visible_in_tree():
			var rel := Vector2(node.global_position.x, node.global_position.z) - here
			if rel.dot(n) < 0.49 and rel.dot(n) > -0.5 and absf(rel.dot(Vector2(n.y, -n.x))) < 0.3:
				return node
	return null

func _base_color(node: MeshInstance3D) -> Color:
	var material = node.get_surface_override_material(0)
	if material == null and node.mesh != null:
		material = node.mesh.surface_get_material(0)
	if material is BaseMaterial3D:
		return material.albedo_color
	return Color.WHITE

func _update_ghost() -> void:
	if _ghost == null:
		return
	var n := Vector3(mouth_dir().x, 0, mouth_dir().y)

	# Cut what's through this portal at the back wall, keeping the mouth side. Not in
	# the editor: material_override would get saved into the scene.
	var guest: MeshInstance3D = null if Engine.is_editor_hint() else find_guest()
	if guest != _guest:
		if is_instance_valid(_guest) and _guest.material_override == _guest_material:
			_guest.material_override = null
		_guest = guest
	if _guest != null:
		_guest_material.set_shader_parameter("albedo", _base_color(_guest))
		_guest_material.set_shader_parameter("clip_point", back_point())
		_guest_material.set_shader_parameter("clip_normal", n)
		_guest.material_override = _guest_material

	# Draw the part of the partner's guest that's through its back wall coming
	# out of this portal's back wall: its place relative to the partner's back,
	# turned so going into the partner's mouth means coming out of this one.
	var shown: MeshInstance3D = null
	var partner: Portal3D = null
	for p in partners():
		shown = p.find_guest()
		if shown != null:
			partner = p
			break
	if shown == null:
		_ghost.visible = false
		return
	var into_partner := Vector2(-partner.mouth_dir().x, -partner.mouth_dir().y)
	var out_here := Vector2(mouth_dir().x, mouth_dir().y)
	var turn_2d := into_partner.angle_to(out_here)
	var rel := shown.global_position - partner.back_point()
	var rel_2d := Vector2(rel.x, rel.z).rotated(turn_2d)
	# A turn of a in the x/z plane is a turn of -a around the y axis.
	var ghost_basis := Basis(Vector3.UP, -turn_2d) * shown.global_transform.basis
	var back := back_point()
	var ghost_pos := Vector3(back.x + rel_2d.x, shown.global_position.y, back.z + rel_2d.y)
	_ghost.global_transform = Transform3D(ghost_basis, ghost_pos)
	_ghost.mesh = shown.mesh
	_ghost_material.set_shader_parameter("albedo", _base_color(shown))
	_ghost_material.set_shader_parameter("clip_point", back_point())
	_ghost_material.set_shader_parameter("clip_normal", n)
	_ghost.visible = true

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

# Quarter turns (clockwise) from its shape's direction to its own. Going
# through a portal on its own can turn it (two portals with the same mouth
# turn it around): when its shape then moves by d, it moves by d turned this
# much, so the shape keeps moving as one piece through the portal. See
# player.gd push_shape.
var turns := 0
var turns_log: Dictionary = {}

func move_loc(new_loc: Vector2i, turn: int, new_turns: int = turns):
	locs[turn] = loc
	turns_log[turn] = turns
	loc = new_loc
	turns = new_turns

func undo(turn: int):
	if locs.has(turn):
		loc = locs[turn]
		locs.erase(turn)
	if turns_log.has(turn):
		turns = turns_log[turn]
		turns_log.erase(turn)

# The other portals sharing this portal's pair_id.
func partners() -> Array:
	var result = []
	for portal in get_tree().get_nodes_in_group("portals"):
		if portal != self and portal.pair_id == pair_id:
			result.push_back(portal)
	return result

func expand(v: Vector2i, y: float) -> Vector3:
	return Vector3(v.x, y, v.y)
