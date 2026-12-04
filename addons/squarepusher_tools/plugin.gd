@tool
extends EditorPlugin

# Entry point for all squarepusher editor tools.
# To add a tool: write a script in tools/ that extends editor_tool.gd,
# then add it to TOOLS below.

const TOOLS: Array[Script] = [
	preload("res://addons/squarepusher_tools/tools/hover_coordinates.gd"),
	preload("res://addons/squarepusher_tools/tools/paint.gd"),
	preload("res://addons/squarepusher_tools/tools/add_shape.gd"),
]

var _tools: Array = []


func _enter_tree() -> void:
	for tool_script in TOOLS:
		var t = tool_script.new()
		t.plugin = self
		t._enter()
		_tools.append(t)


func _exit_tree() -> void:
	for t in _tools:
		t._exit()
		t.plugin = null
	_tools.clear()


func _process(delta: float) -> void:
	for t in _tools:
		t._process(delta)


# 3D viewport input only reaches the plugin while it "handles" the selected
# object, so ask each tool whether it wants the current selection.
func _handles(object: Object) -> bool:
	for t in _tools:
		if t._handles(object):
			return true
	return false


func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> int:
	for t in _tools:
		if t._forward_3d_gui_input(camera, event):
			return EditorPlugin.AFTER_GUI_INPUT_STOP
	return EditorPlugin.AFTER_GUI_INPUT_PASS
