extends Node
## Autoload: pressing ESC in any scene returns to the start (level select) screen.

const START_SCENE := "res://3d/start/start.tscn"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_ESCAPE:
		var current := get_tree().current_scene
		if current == null or current.scene_file_path != START_SCENE:
			get_viewport().set_input_as_handled()
			get_tree().change_scene_to_file(START_SCENE)
