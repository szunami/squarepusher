@tool

extends Node2D

@export var loc = Vector2i.ZERO

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	global_position = lerp(global_position, 64.0 * loc, 0.5)

	var move = Vector2i.ZERO

	if Input.is_action_just_pressed("up"):
		move += Vector2i.UP
	elif Input.is_action_just_pressed("left"):
		move += Vector2i.LEFT
	elif Input.is_action_just_pressed("down"):
		move += Vector2i.DOWN
	elif Input.is_action_just_pressed("right"):
		move += Vector2i.RIGHT


	if move != Vector2i.ZERO:

		var found_collision = true
		var checking = [loc + move]
		var next_checking = []
		var already_hit = []
		var i = 0

		while found_collision:
			i += 1

			print(i, checking)

			found_collision = false
			for block in get_tree().get_nodes_in_group("blocks"):

				var shape = block.get_parent()
				
				if block.loc in checking and !(shape in already_hit):
					print("colliding with ", block.get_path())
					for sibling in shape.get_children():
						sibling.loc += move
						next_checking.push_back(sibling.loc)
					found_collision = true
					already_hit.push_back(shape)
					print(checking)

			checking = next_checking
		

	loc += move
