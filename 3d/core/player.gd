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
	var focus = global_position
	# Inside a portal pair: aim halfway between the player and its preview on
	# the paired portal.
	var here: Portal3D = portal_at(loc)
	if here != null:
		var partner: Portal3D = partner_of(here)
		if partner != null:
			focus = (global_position + expand(partner.get_loc(), global_position.y)) / 2.0
	camera.global_position = camera.global_position.lerp(focus + camera_offset, weight)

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
		var step: Variant = player_step(move)
		if step != null:
			var plan: Variant = plan_move(step[0], step[1])
			if plan != null:
				for shape in plan:
					shape.set_loc(shape.get_loc() + plan[shape], turn - 1)
				set_loc(step[0])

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

# Portals act like blocks of their shape from their back and sides: moving
# into one pushes its shape (so a portal in an Immovable is a wall). Their
# mouth side (Portal3D.mouth_dir(), pointing out of the mouth) is open:
# - Moving into an empty pair's mouth stops you inside the pair, half in each
#   side. (Logically you're at the portal you entered.)
# - Moving into a mouth while the pair holds something pushes that out of the
#   other end: out of the partner's mouth if it's in the portal you entered,
#   out of this portal's mouth if it's in the partner.
# - From inside you can only leave through a mouth: pushed further in (against
#   the entered portal's mouth direction) you come out of the partner's mouth;
#   pushed back the way you came you come out of the entered portal's mouth.
#   Any other direction is blocked.

# Where the player ends up stepping in direction move: [cell, direction it's
# moving when it gets there], or null if it can't move that way.
func player_step(move: Vector2i) -> Variant:
	var motion: Variant = piece_motion(loc, move)
	if motion == null:
		return null
	return [loc + motion[0], motion[1]]

# How a piece at cell moves when pushed in direction dir: [offset, direction
# it's moving afterwards], or null if it can't. Only differs from [dir, dir]
# for a piece inside a portal pair.
func piece_motion(cell: Vector2i, dir: Vector2i) -> Variant:
	var portal: Portal3D = portal_at(cell)
	if portal == null or dir == portal.mouth_dir():
		return [dir, dir]
	if dir == -portal.mouth_dir():
		var partner: Portal3D = partner_of(portal)
		if partner == null:
			return null
		var out: Vector2i = partner.mouth_dir()
		return [partner.get_loc() + out - cell, out]
	return null

# Works out the player moving into cell dest going direction dir. Returns
# shape -> offset for every shape that moves, or null if the push is blocked.
func plan_move(dest: Vector2i, dir: Vector2i) -> Variant:
	# Each entry is [cell, direction, direct]: something is moving into cell
	# going that direction. The first is the player's own step, so whatever it
	# hits is pushed directly by the player; everything after is indirect.
	var queue = [[dest, dir, true]]
	var offsets = {}
	var i = 0
	while i < queue.size():
		var cell: Vector2i = queue[i][0]
		var d: Vector2i = queue[i][1]
		var direct: bool = queue[i][2]
		i += 1

		var portal: Portal3D = portal_at(cell)
		if portal != null and !offsets.has(portal.get_parent()):
			if d != -portal.mouth_dir():
				# Back or side: the portal is a block of its shape.
				if !push_shape(portal.get_parent(), [d, d], direct, dest, offsets, queue):
					return null
				continue
			# Into the mouth: whatever is inside the pair is pushed out the other end.
			var partner: Portal3D = partner_of(portal)
			if partner == null:
				return null
			if loc == portal.get_loc() or loc == partner.get_loc():
				return null  # The player is inside; it can't be pushed.
			var inside: Variant = occupant_at(portal.get_loc())
			var exit_motion: Array = [partner.get_loc() + partner.mouth_dir() - portal.get_loc(), partner.mouth_dir()]
			if inside == null:
				inside = occupant_at(partner.get_loc())
				exit_motion = [portal.mouth_dir(), portal.mouth_dir()]
			if inside != null and !offsets.has(inside):
				if !push_shape(inside, exit_motion, direct, dest, offsets, queue):
					return null
			continue

		var shape: Variant = occupant_at(cell)
		if shape == null or offsets.has(shape):
			continue
		# A shape with a piece inside a portal pair can only leave through a mouth.
		var motion: Variant = [d, d]
		for piece in pieces(shape):
			if piece is Portal3D:
				continue
			var m: Variant = piece_motion(piece.get_loc(), d)
			if m == null:
				return null
			if m[0] != d:
				motion = m
				break
		if !push_shape(shape, motion, direct, dest, offsets, queue):
			return null
	return offsets

# Moves shape by motion[0] (then moving in direction motion[1]) and queues
# pushes for its pieces. Returns false if that blocks the whole move.
func push_shape(shape, motion: Array, direct: bool, dest: Vector2i, offsets: Dictionary, queue: Array) -> bool:
	if !(shape is ShapeThreeD):
		print('hit immovable!')
		return false
	if shape is PlayerOnlyShape and !direct:
		print('hit player-only shape indirectly!')
		return false
	var offset: Vector2i = motion[0]
	offsets[shape] = offset
	for piece in pieces(shape):
		var target: Vector2i = piece.get_loc() + offset
		if target == dest:
			return false  # Would land where the player is stepping.
		queue.push_back([target, motion[1], false])
	return true

# The pieces of a shape that take up a cell.
func pieces(shape) -> Array:
	var result = []
	for piece in shape.get_children():
		if piece is Block3D or piece is Portal3D or (piece is Airlock3D and piece.locked):
			result.push_back(piece)
	return result

# The shape owning the block or locked airlock in cell, or null. Ignores
# portals (a block can be inside one).
func occupant_at(cell: Vector2i) -> Variant:
	for block in get_tree().get_nodes_in_group("blocks"):
		if block.get_loc() == cell:
			return block.get_parent()
	for airlock in get_tree().get_nodes_in_group("airlocks"):
		if airlock.locked and airlock.get_loc() == cell:
			return airlock.get_parent()
	return null

# The portal at cell, or null.
func portal_at(cell: Vector2i) -> Portal3D:
	for portal in get_tree().get_nodes_in_group("portals"):
		if portal.get_loc() == cell:
			return portal
	return null

# The portal paired with portal (same id), or null.
func partner_of(portal: Portal3D) -> Portal3D:
	var partners: Array = portal.partners()
	if partners.is_empty():
		return null
	return partners[0]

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
