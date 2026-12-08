@tool
extends MeshInstance3D
class_name ShapeOutline

# Draws an outline around the outer boundary of a shape's blocks, on top of
# the blocks. Edges between neighbouring blocks of the same shape are skipped.
# ShapeThreeD and Immovable add one of these as an internal child (not saved
# in the scene). Runs in the editor and in game, and follows the blocks as
# they move.

@export var color := Color.BLACK:
	set(value):
		color = value
		if _material:
			_material.albedo_color = value
@export var width := 0.08:
	set(value):
		width = value
		_cells_key = ""  # Force a rebuild.

const TOP := 0.5 + 0.01  # Just above the top face of a unit box at y=0.

var _material: StandardMaterial3D
var _cells_key := ""


func _init() -> void:
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.albedo_color = color
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
	var shape := get_parent()
	if shape == null:
		return
	var blocks: Array[Block3D] = []
	for child in shape.get_children():
		# Blocks destroyed by an airlock leave their group (see player.gd).
		if child is Block3D and child.is_in_group("blocks"):
			blocks.append(child)
	if blocks.is_empty():
		mesh = null
		_cells_key = ""
		return

	var cells := {}
	for b in blocks:
		cells[b.loc] = true
	var key := str(cells.keys())
	if key != _cells_key:
		_cells_key = key
		mesh = _build_mesh(cells)

	# Blocks animate towards their cells; follow them using the first block.
	var first := blocks[0]
	global_position = first.global_position - Vector3(first.loc.x, 0, first.loc.y)


func _build_mesh(cells: Dictionary) -> ArrayMesh:
	var verts: Array[Vector3] = []
	var h := 0.5
	var w := width * 0.5
	for c: Vector2i in cells:
		var x := float(c.x)
		var z := float(c.y)
		# Each edge is a strip centred on the cell border, extended by half the
		# width at both ends so corners (inner and outer) join without gaps.
		if not cells.has(c + Vector2i(0, -1)):
			_quad(verts, x - h - w, x + h + w, z - h - w, z - h + w)
		if not cells.has(c + Vector2i(0, 1)):
			_quad(verts, x - h - w, x + h + w, z + h - w, z + h + w)
		if not cells.has(c + Vector2i(-1, 0)):
			_quad(verts, x - h - w, x - h + w, z - h - w, z + h + w)
		if not cells.has(c + Vector2i(1, 0)):
			_quad(verts, x + h - w, x + h + w, z - h - w, z + h + w)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(verts)
	var m := ArrayMesh.new()
	if not verts.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func _quad(verts: Array[Vector3], x0: float, x1: float, z0: float, z1: float) -> void:
	var a := Vector3(x0, TOP, z0)
	var b := Vector3(x1, TOP, z0)
	var c := Vector3(x1, TOP, z1)
	var d := Vector3(x0, TOP, z1)
	verts.append(a); verts.append(b); verts.append(c)
	verts.append(a); verts.append(c); verts.append(d)
