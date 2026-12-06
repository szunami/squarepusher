@tool

extends Node3D

@export var loc = Vector2i.ZERO

var locs: Dictionary[int, Vector2i] = {}

var turn = 0

func _ready() -> void:
	locs[0] = loc

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	global_position = global_position.move_toward(expand(get_loc(), global_position.y), 0.25)

	if Engine.is_editor_hint(): 
		return

	var move = Vector2i.ZERO

	if Input.is_action_just_pressed("reset"):
		get_tree().reload_current_scene()
		return

	if Input.is_action_just_pressed("undo"):
		if turn > 0:
			undo(turn)
			turn = turn - 1
			for shape in get_tree().get_nodes_in_group("shapes"):
				shape.undo(turn)

	if Input.is_action_just_pressed("up"):
		turn += 1
		move += Vector2i.UP
	elif Input.is_action_just_pressed("left"):
		turn += 1
		move += Vector2i.LEFT
	elif Input.is_action_just_pressed("down"):
		turn += 1
		move += Vector2i.DOWN
	elif Input.is_action_just_pressed("right"):
		turn += 1
		move += Vector2i.RIGHT


	if move != Vector2i.ZERO:

		var found_collision = true
		var checking = [loc + move]
		var next_checking = []
		var already_hit = []

		var to_update = []

		var hit_immovable = false

		# The first pass checks the cell the player steps into, so anything hit
		# then is pushed directly by the player. Later passes are indirect.
		var direct = true

		while found_collision:

			found_collision = false
			for block in get_tree().get_nodes_in_group("blocks"):
				var shape = block.get_parent()
				if block.get_loc() in checking and !(shape in already_hit):

					if shape is Immovable:
						hit_immovable = true
						print('hit immovable!')

					if shape is PlayerOnlyShape and !direct:
						hit_immovable = true
						print('hit player-only shape indirectly!')

					to_update.push_back(shape)
					for sibling in shape.get_children():
						if sibling is Block3D or (sibling is Airlock3D and sibling.locked):
							next_checking.push_back(sibling.get_loc() + move)
					found_collision = true
					already_hit.push_back(shape)

			for airlock in get_tree().get_nodes_in_group("airlocks"):
				if !airlock.locked:
					continue
				var shape = airlock.get_parent()
				if airlock.get_loc() in checking and !(shape in already_hit):
					if shape is PlayerOnlyShape and !direct:
						hit_immovable = true
					to_update.push_back(shape)
					for sibling in shape.get_children():
						if sibling is Block3D or (sibling is Airlock3D and sibling.locked):
							next_checking.push_back(sibling.get_loc() + move)
					found_collision = true
					already_hit.push_back(shape)
			checking = next_checking
			direct = false

		if !hit_immovable:
			for shape in to_update:
					shape.set_loc(shape.get_loc() + move, turn - 1)
			set_loc(loc + move)

	for lava in get_tree().get_nodes_in_group("lava"):
		if lava.get_loc() == loc:
			get_tree().reload_current_scene()

	var all_done = true
	for goal in get_tree().get_nodes_in_group("goals"):

		var any_in_place = false

		for block in get_tree().get_nodes_in_group("blocks"):
			if block.get_loc() == goal.get_loc() and block.get_parent().id == goal.id:
				any_in_place = true

		if !any_in_place:
			all_done = false
	
	# if all_done:
	# 	print("done")

func get_loc():
	return loc

func set_loc(new_loc: Vector2i):
	print("setting ", turn, " to ", new_loc)
	locs[turn] = loc
	loc = new_loc

func undo(new_turn):
	print("undoing ", new_turn)
	if locs.has(new_turn):
		loc = locs[new_turn]
		locs.erase(new_turn)

func expand(v: Vector2i, y: float) -> Vector3:
	return Vector3(v.x, y, v.y)
