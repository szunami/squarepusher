class_name LevelProgress
extends Resource
## Tracks which levels have been beaten. Use LevelProgress.get_progress() from anywhere.
## Saved to user:// so it survives restarts.

const SAVE_PATH := "user://level_progress.tres"

## Scene paths (res://...) of beaten levels.
@export var beaten: Array[String] = []

static var _instance: LevelProgress


static func get_progress() -> LevelProgress:
	if _instance == null:
		if ResourceLoader.exists(SAVE_PATH):
			_instance = ResourceLoader.load(SAVE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as LevelProgress
		if _instance == null:
			_instance = LevelProgress.new()
	return _instance


func is_beaten(scene_path: String) -> bool:
	return scene_path in beaten


func mark_beaten(scene_path: String) -> void:
	if scene_path.is_empty() or is_beaten(scene_path):
		return
	beaten.append(scene_path)
	ResourceSaver.save(self, SAVE_PATH)
	emit_changed()


func reset() -> void:
	beaten.clear()
	ResourceSaver.save(self, SAVE_PATH)
	emit_changed()
