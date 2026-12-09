extends Node3D
## Spins this node continuously around its own local axis.

## Rotation speed in degrees per second.
@export var degrees_per_second: float = 2.0
## Local axis to spin around (a SphereMesh's poles are on local Y).
@export var axis: Vector3 = Vector3.UP


func _process(delta: float) -> void:
	rotate_object_local(axis.normalized(), deg_to_rad(degrees_per_second) * delta)
