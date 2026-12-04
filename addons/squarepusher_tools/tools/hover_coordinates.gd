@tool
extends "res://addons/squarepusher_tools/editor_tool.gd"

# Shows the x,z position under the mouse on the y=0 plane, in the 3D editor
# toolbar, while a viewport is in Top orthogonal view. Also shows the grid
# cell (rounded to integers, matching Block3D.loc).

const IDLE_TEXT := "x: —  z: —"

var _label: Label


func _enter() -> void:
	_label = Label.new()
	_label.text = IDLE_TEXT
	_label.tooltip_text = "Mouse position on the y=0 plane (Top orthogonal view only)"
	_label.custom_minimum_size.x = 260
	plugin.add_control_to_container(EditorPlugin.CONTAINER_SPATIAL_EDITOR_MENU, _label)


func _exit() -> void:
	if _label:
		plugin.remove_control_from_container(EditorPlugin.CONTAINER_SPATIAL_EDITOR_MENU, _label)
		_label.queue_free()
		_label = null


func _process(_delta: float) -> void:
	if _label == null or not _label.is_visible_in_tree():
		return
	_set_text(_compute_text())


func _compute_text() -> String:
	var vp := get_hovered_viewport_3d()
	if vp == null:
		return IDLE_TEXT
	var camera := vp.get_camera_3d()
	if not is_top_down_ortho(camera):
		return IDLE_TEXT
	var hit = mouse_to_plane(vp, camera, 0.0)
	if hit == null:
		return IDLE_TEXT
	var p: Vector3 = hit
	return "x: %.2f  z: %.2f  cell: (%d, %d)" % [p.x, p.z, roundi(p.x), roundi(p.z)]


func _set_text(text: String) -> void:
	if _label.text != text:
		_label.text = text
