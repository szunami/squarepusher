extends Node

@export var colors: Array[Color]

func expand(v: Vector2i, y: float) -> Vector3:
    return Vector3(v.x, y, v.y)