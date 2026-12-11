extends Control

## Folder holding the playtest levels. Button N loads the scene whose file name starts with "N_".
@export_dir var levels_dir := "res://3d/levels/1_playtest"

## Text colour for levels that have been beaten.
@export var beaten_color := Color(0.45, 0.45, 0.45)

@onready var _grid: GridContainer = %Levels


func _ready() -> void:
	for button: Button in _grid.get_children():
		var number := int(button.text)
		var path := _level_path(number)
		if path.is_empty():
			button.disabled = true
			push_warning("No playtest level found for %d" % number)
		else:
			if LevelProgress.get_progress().is_beaten(path):
				for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
					button.add_theme_color_override(c, beaten_color)
			button.pressed.connect(get_tree().change_scene_to_file.bind(path))
	if _grid.get_child_count() > 0:
		(_grid.get_child(0) as Button).grab_focus()


func _level_path(number: int) -> String:
	var prefix := "%d_" % number
	# ResourceLoader.list_directory also works in exported builds (handles .remap files).
	for file in ResourceLoader.list_directory(levels_dir):
		if file.begins_with(prefix) and file.ends_with(".tscn"):
			return levels_dir.path_join(file)
	return ""
