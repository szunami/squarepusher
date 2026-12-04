@tool
extends "res://addons/squarepusher_tools/editor_tool.gd"

# With a shape selected (or any node inside one), press B over a 3D viewport
# to add a block to that shape at the grid cell under the mouse (y=0 plane).
# Hold B and move the mouse to paint blocks into every cell you pass over;
# releasing B finishes the stroke. Each stroke is one undo step.

const BLOCK_SCENE := preload("res://3d/core/block.tscn")
const KEY := KEY_B

var _shape: Node = null          # Shape being painted into, null when not painting.
var _added: Array[Block3D] = []  # Blocks added during the current stroke.
var _last_cell: Variant = null   # Last cell painted, for filling gaps on fast drags.


func _exit() -> void:
	_finish_stroke()


func _handles(object: Object) -> bool:
	return object is Node and _find_shape(object) != null


func _process(_delta: float) -> void:
	# Safety net in case the release happens outside the viewport.
	if _shape != null and not Input.is_physical_key_pressed(KEY) and not Input.is_key_pressed(KEY):
		_finish_stroke()


func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key != null and key.keycode == KEY:
		if key.pressed and not key.echo:
			if key.ctrl_pressed or key.meta_pressed or key.alt_pressed or key.shift_pressed:
				return false
			return _start_stroke(camera)
		if not key.pressed:
			var was_painting := _shape != null
			_finish_stroke()
			return was_painting
		return _shape != null  # Swallow key repeats while painting.

	if _shape != null and event is InputEventMouseMotion:
		_paint_at_mouse(camera)
	return false


func _start_stroke(camera: Camera3D) -> bool:
	var selected := EditorInterface.get_selection().get_selected_nodes()
	if selected.is_empty():
		return false
	var shape = _find_shape(selected[0])
	if shape == null:
		return false
	_finish_stroke()
	_shape = shape
	_added.clear()
	_last_cell = null
	_paint_at_mouse(camera)
	return true


func _paint_at_mouse(camera: Camera3D) -> void:
	var hit = mouse_to_plane(camera.get_viewport(), camera, 0.0)
	if hit == null:
		return
	var p: Vector3 = hit
	var cell := Vector2i(roundi(p.x), roundi(p.z))
	if _last_cell == null:
		_add_block(cell)
	elif cell != _last_cell:
		# Walk from the last cell so a quick drag doesn't leave gaps.
		var from: Vector2i = _last_cell
		var steps := maxi(absi(cell.x - from.x), absi(cell.y - from.y))
		for i in range(1, steps + 1):
			var t := float(i) / steps
			_add_block(Vector2i(roundi(lerpf(from.x, cell.x, t)), roundi(lerpf(from.y, cell.y, t))))
	_last_cell = cell


# Adds a block right away so it shows while painting; undo is recorded at the end.
func _add_block(cell: Vector2i) -> void:
	# Block.loc is relative to its shape's loc.
	var local_loc: Vector2i = cell - _shape.loc
	for child in _shape.get_children():
		if child is Block3D and child.loc == local_loc:
			return

	var block: Block3D = BLOCK_SCENE.instantiate()
	block.name = "Box"
	block.loc = local_loc
	block.position = Vector3(cell.x, 0, cell.y) - _shape.global_position
	_shape.add_child(block, true)
	block.owner = EditorInterface.get_edited_scene_root()
	block.set_id(_shape.id)
	_added.append(block)


# Records the whole stroke as one undo action (already applied, so not re-run).
func _finish_stroke() -> void:
	if _shape == null:
		return
	var shape = _shape
	var blocks := _added.duplicate()
	_shape = null
	_added.clear()
	_last_cell = null
	if blocks.is_empty() or plugin == null:
		return

	var root := EditorInterface.get_edited_scene_root()
	var ur := plugin.get_undo_redo()
	var label := "Add block to %s" % shape.name if blocks.size() == 1 \
			else "Add %d blocks to %s" % [blocks.size(), shape.name]
	ur.create_action(label, UndoRedo.MERGE_DISABLE, root)
	for block in blocks:
		ur.add_do_method(shape, "add_child", block, true)
		ur.add_do_method(block, "set_owner", root)
		ur.add_do_method(block, "set_id", shape.id)
		ur.add_do_reference(block)
		ur.add_undo_method(shape, "remove_child", block)
	ur.commit_action(false)


# The shape a node belongs to: itself, or its nearest ShapeThreeD/Immovable ancestor.
func _find_shape(node: Node) -> Node:
	var root := EditorInterface.get_edited_scene_root()
	while node != null:
		if node is ShapeThreeD or node is Immovable:
			return node
		if node == root:
			break
		node = node.get_parent()
	return null
