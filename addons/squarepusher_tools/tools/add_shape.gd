@tool
extends "res://addons/squarepusher_tools/editor_tool.gd"

# Press S over a 3D viewport to add a new shape at the grid point under the
# mouse (y=0 plane). The shape goes under the scene root, like existing
# levels, and is left selected so B/A can paint into it right away.
# Works whenever any 3D node is selected (the editor only forwards viewport
# input to plugins while something they handle is selected).

const SHAPE_SCENE := preload("res://3d/core/shape.tscn")
const KEY := KEY_S


func _handles(object: Object) -> bool:
	var nodes := nodes_for(object)
	if nodes.is_empty():
		return false
	for node in nodes:
		if not node is Node3D:
			return false
	return true


func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY:
		return false
	if key.ctrl_pressed or key.meta_pressed or key.alt_pressed or key.shift_pressed:
		return false
	if is_freelook_active():
		return false
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return false
	var hit = mouse_to_plane(camera.get_viewport(), camera, 0.0)
	if hit == null:
		return false
	var p: Vector3 = hit
	_add_shape(root, Vector2i(roundi(p.x), roundi(p.z)))
	return true


func _add_shape(root: Node, cell: Vector2i) -> void:
	var shape = SHAPE_SCENE.instantiate()
	shape.name = "Shape"
	# Shapes sit at the origin; their pieces are placed from shape.loc.
	shape.loc = cell

	var ur := plugin.get_undo_redo()
	ur.create_action("Add shape at %s" % cell, UndoRedo.MERGE_DISABLE, root)
	ur.add_do_method(root, "add_child", shape, true)
	ur.add_do_method(shape, "set_owner", root)
	var selection := EditorInterface.get_selection()
	ur.add_do_method(selection, "clear")
	ur.add_do_method(selection, "add_node", shape)
	ur.add_do_reference(shape)
	ur.add_undo_method(root, "remove_child", shape)
	ur.commit_action()

