@tool

extends Node3D

@export var loc = Vector2i.ZERO

var locs: Dictionary[int, Vector2i] = {}

var turn = 0

# How quickly the camera catches up to the player. Higher is snappier.
@export var camera_follow_speed: float = 8.0

var camera: Camera3D
var camera_offset := Vector3.ZERO

func _ready() -> void:
	locs[0] = loc
	# Portals look the player up through this group to show a preview.
	add_to_group("player")
	if Engine.is_editor_hint():
		return
	# Detach the child camera so it trails the player instead of being glued on.
	for child in get_children():
		if child is Camera3D:
			camera = child
			break
	if camera:
		camera_offset = camera.position
		camera.top_level = true
		camera.global_position = expand(loc, global_position.y) + camera_offset

func _process(delta: float) -> void:
	if camera == null:
		return
	# Exponential smoothing: same feel at any frame rate.
	var weight = 1.0 - exp(-camera_follow_speed * delta)
	camera.global_position = camera.global_position.lerp(global_position + camera_offset, weight)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	var target = expand(get_loc(), global_position.y)
	# Portal jumps (and undoing them) snap instead of sliding across the map.
	if global_position.distance_to(target) > 1.5:
		global_position = target
	else:
		global_position = global_position.move_toward(target, 0.25)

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
		# Standing on a portal, the player steps out of the paired portal, pushing
		# whatever is there. If that's blocked, they move normally from here.
		var dest = loc + move
		var plan = null
		for portal in get_tree().get_nodes_in_group("portals"):
			if portal.get_loc() != loc:
				continue
			for partner in portal.partners():
				plan = try_move(partner.get_loc() + move, move)
				if plan != null:
					dest = partner.get_loc() + move
					break
			if plan != null:
				break
		if plan == null:
			dest = loc + move
			plan = try_move(dest, move)
		if plan != null:
			for shape in plan:
				shape.set_loc(shape.get_loc() + plan[shape], turn - 1)
			set_loc(dest)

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

# Works out the player moving into cell dest in direction move (usually
# dest = loc + move; through a portal it's the exit cell). Returns the shapes to
# move and their offsets, or null if the push is blocked.
# A shape on a portal tries jumping through first; if that push gets blocked,
# it's retried without that jump (pushed normally), one shape at a time.
func try_move(dest: Vector2i, move: Vector2i):
	var no_jump = []
	while true:
		var result = plan_move(dest, move, no_jump)
		if result.ok:
			return result.offsets
		var retry = null
		for shape in result.jumped:
			if !(shape in no_jump):
				retry = shape
		if retry == null:
			return null
		no_jump.push_back(retry)
	return null

# One attempt for try_move. Shapes in no_jump don't jump through portals.
# Returns {ok, offsets: shape -> offset, jumped: shapes that jumped}.
func plan_move(dest: Vector2i, move: Vector2i, no_jump: Array) -> Dictionary:
	var found_collision = true
	var checking = [dest]
	# Cells something actually moves into (checking also gets partner-portal
	# cells added, see below).
	var entered = [dest]
	var next_checking = []
	var already_hit = []

	var to_update = []

	var hit_immovable = false

	# Shapes that jump through a portal instead of moving by `move`,
	# mapped to their offset, and the cells they land on.
	var jumps = {}
	var jumped = []
	var reserved = []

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
				found_collision = true
				already_hit.push_back(shape)
				# A shape jumping through a portal pushes whatever is where it lands.
				# Only when it's hit on its own portal: a shape hit because something
				# entered the paired portal is pushed out of its own side, like normal.
				var step = move
				if !(shape in no_jump) and block.get_loc() in entered:
					var jump = portal_jump(shape, move, dest, reserved)
					if jump != null:
						jumps[shape] = jump
						jumped.push_back(shape)
						step = jump
				for sibling in shape.get_children():
					if sibling is Block3D or (sibling is Airlock3D and sibling.locked):
						next_checking.push_back(sibling.get_loc() + step)
						entered.push_back(sibling.get_loc() + step)

		for airlock in get_tree().get_nodes_in_group("airlocks"):
			if !airlock.locked:
				continue
			var shape = airlock.get_parent()
			if airlock.get_loc() in checking and !(shape in already_hit):
				if shape is PlayerOnlyShape and !direct:
					hit_immovable = true
				to_update.push_back(shape)
				found_collision = true
				already_hit.push_back(shape)
				# A shape jumping through a portal pushes whatever is where it lands.
				# Only when it's hit on its own portal: a shape hit because something
				# entered the paired portal is pushed out of its own side, like normal.
				var step = move
				if !(shape in no_jump) and airlock.get_loc() in entered:
					var jump = portal_jump(shape, move, dest, reserved)
					if jump != null:
						jumps[shape] = jump
						jumped.push_back(shape)
						step = jump
				for sibling in shape.get_children():
					if sibling is Block3D or (sibling is Airlock3D and sibling.locked):
						next_checking.push_back(sibling.get_loc() + step)
						entered.push_back(sibling.get_loc() + step)
		checking = next_checking
		direct = false

		# Portals: a block pushed into a portal's cell also pushes whatever
		# is in each paired portal's cell (same id), in the same direction.
		# Only cells blocks are pushed into count, not the player's own step.
		var through_portals = []
		for portal in get_tree().get_nodes_in_group("portals"):
			if portal.get_loc() in checking:
				for partner in portal.partners():
					var partner_loc = partner.get_loc()
					if !(partner_loc in checking) and !(partner_loc in through_portals):
						through_portals.push_back(partner_loc)
		if !through_portals.is_empty():
			checking.append_array(through_portals)
			found_collision = true

	var offsets = {}
	for shape in to_update:
		offsets[shape] = jumps.get(shape, move)
	return {"ok": !hit_immovable, "offsets": offsets, "jumped": jumped}

# A shape with a block standing on a portal, when pushed, comes out of the
# paired portal instead: each piece lands at (partner + move) relative to the
# portal it was on, pushing whatever is there. Returns that offset, or null when
# the shape isn't on a portal (or would land on the player or another jumper).
func portal_jump(shape, move: Vector2i, player_dest: Vector2i, reserved: Array):
	if shape is Immovable:
		return null
	for block in shape.get_children():
		if !(block is Block3D):
			continue
		for portal in get_tree().get_nodes_in_group("portals"):
			if portal.get_loc() != block.get_loc():
				continue
			for partner in portal.partners():
				var offset = partner.get_loc() - portal.get_loc() + move
				var cells = []
				var fits = true
				for piece in shape.get_children():
					if piece is Block3D or (piece is Airlock3D and piece.locked):
						var cell = piece.get_loc() + offset
						if cell == player_dest or cell in reserved:
							fits = false
						cells.push_back(cell)
				if fits:
					reserved.append_array(cells)
					return offset
	return null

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
