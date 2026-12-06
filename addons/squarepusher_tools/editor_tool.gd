@tool
extends RefCounted

# Base class for squarepusher editor tools. The plugin creates one instance
# of each tool, calls _enter() when the plugin loads, _process() every editor
# frame, and _exit() when the plugin unloads. Override what you need.

var plugin: EditorPlugin


func _enter() -> void:
	pass


func _exit() -> void:
	pass


func _process(_delta: float) -> void:
	pass


# Return true if this tool wants 3D viewport input while `object` is selected.
func _handles(_object: Object) -> bool:
	return false


# Called for input in a 3D viewport. Return true to consume the event.
func _forward_3d_gui_input(_camera: Camera3D, _event: InputEvent) -> bool:
	return false


# Returns the editor 3D viewport the mouse is over (0-3), or null.
func get_hovered_viewport_3d() -> SubViewport:
	for i in 4:
		var vp := EditorInterface.get_editor_viewport_3d(i)
		if vp == null:
			continue
		var container := vp.get_parent() as Control
		if container == null or not container.is_visible_in_tree():
			continue
		# Check against the container's on-screen rect: the SubViewport keeps
		# its last mouse position after the cursor leaves it.
		if container.get_global_rect().has_point(container.get_global_mouse_position()):
			return vp
	return null


# True when the camera is orthogonal and looking straight down (Top view).
static func is_top_down_ortho(camera: Camera3D) -> bool:
	if camera == null or camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		return false
	var forward := -camera.global_transform.basis.z
	return forward.dot(Vector3.DOWN) > 0.999


# Intersects the mouse ray with the horizontal plane y = height.
# Returns null if the ray is parallel to the plane.
static func mouse_to_plane(vp: Viewport, camera: Camera3D, height := 0.0) -> Variant:
	var mouse := vp.get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var dir := camera.project_ray_normal(mouse)
	return Plane(Vector3.UP, height).intersects_ray(origin, dir)


# True while the right mouse button is held, i.e. the editor's WASD freelook
# is in use, so tools shouldn't treat those keys as shortcuts.
static func is_freelook_active() -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)


# The nodes behind an object passed to _handles(). With several nodes
# selected the editor passes a MultiNodeEdit instead of a Node, so fall back
# to the current selection.
static func nodes_for(object: Object) -> Array[Node]:
	var nodes: Array[Node] = []
	if object is Node:
		nodes.append(object)
	elif object != null and object.get_class() == "MultiNodeEdit":
		nodes.assign(EditorInterface.get_selection().get_selected_nodes())
	return nodes
