@tool

extends ShapeThreeD
class_name PlayerOnlyShape

# A shape that only moves when the player pushes it directly. If another
# shape is pushed into it, it doesn't budge, and the whole push is blocked
# the same way an Immovable blocks it. See player.gd.

func _ready() -> void:
	super()
	# Re-apply the colour now that the child blocks exist.
	id = id
