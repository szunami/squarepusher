@tool

extends Node2D

@export var loc = Vector2i.ZERO

@export var block_texture: Texture:
	set(value):
		block_texture = value
		for child in get_children():
			if child is Block:
				child.texture = value

@export var lava_texture: Texture:
	set(value):
		lava_texture = value
		for child in get_children():
			if child is Lava:
				child.texture = value


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	global_position = lerp(global_position, 64.0 * get_loc(), 0.5)

func get_loc():
	return loc
