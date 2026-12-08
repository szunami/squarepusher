@tool

extends Node3D

@export var loc = Vector2i.ZERO

var locs: Dictionary[int, Vector2i] = {}

var turn = 0

# Moves made this run (U/D/L/R, undone moves removed). Press P to print (dev).
var move_log := ""

# How quickly the camera catches up to the player. Higher is snappier.
@export var camera_follow_speed: float = 8.0

var camera: Camera3D
var camera_offset := Vector3.ZERO

# Things an airlock closed on, by the turn key their move was saved under
# (turn - 1, like set_loc): turn -> Array of [node, group]. Destroyed blocks
# and portals are hidden and taken out of their group, so pushes, goals,
# outlines and portal pairing all skip them, but they're kept so undo can
# bring them back.
var destroyed: Dictionary = {}
# The player itself was caught in an airlock: hidden, and only undo or reset
# do anything.
var dead := false
var _mesh = null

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

# Dev shortcut: P prints the moves made so far, e.g. LLLRRUD.
func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_P:
		print("moves: ", move_log)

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
			move_log = move_log.substr(0, move_log.length() - 1)
			undo(turn)
			turn = turn - 1
			restore_destroyed(turn)
			for shape in get_tree().get_nodes_in_group("shapes"):
				shape.undo(turn)
			# Blocks and portals that went through a portal on their own.
			for block in get_tree().get_nodes_in_group("blocks"):
				block.undo(turn)
			for portal in get_tree().get_nodes_in_group("portals"):
				portal.undo(turn)

	if dead:
		pass
	elif Input.is_action_just_pressed("up"):
		turn += 1
		move += Vector2i.UP
		move_log += "U"
	elif Input.is_action_just_pressed("left"):
		turn += 1
		move += Vector2i.LEFT
		move_log += "L"
	elif Input.is_action_just_pressed("down"):
		turn += 1
		move += Vector2i.DOWN
		move_log += "D"
	elif Input.is_action_just_pressed("right"):
		turn += 1
		move += Vector2i.RIGHT
		move_log += "R"


	if move != Vector2i.ZERO:
		var step: Variant = player_step(move)
		if step != null:
			var plan: Variant = plan_move(step[0], step[1])
			if plan != null:
				for moved in plan:
					if moved is Block3D or moved is Portal3D:
						# A piece of a shape going through a portal on its own.
						moved.move_loc(moved.loc + plan[moved], turn - 1)
					else:
						moved.set_loc(moved.get_loc() + plan[moved], turn - 1)
				set_loc(step[0])
				crush_airlocks(turn - 1)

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
# exclude: the piece's own shape (its own portals don't count).
# moving: shapes already moving this turn; their portals carry the piece along.
func piece_motion(cell: Vector2i, dir: Vector2i, exclude = null, moving: Dictionary = {}) -> Variant:
	var portal: Portal3D = portal_at(cell, exclude, moving)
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
				if !push_shape(portal.get_parent(), d, direct, dest, offsets, queue):
					return null
				continue
			# Into the mouth: whatever is inside the pair is pushed out the other end.
			var partner: Portal3D = partner_of(portal)
			if partner == null:
				return null
			if loc == portal.get_loc() or loc == partner.get_loc():
				return null  # The player is inside; it can't be pushed.
			# In this portal: it's pushed further in, so it comes out of the
			# partner. In the partner: it's pushed back out of the partner's mouth.
			var inside: Variant = occupant_at(portal.get_loc(), portal.get_parent())
			var push_dir: Vector2i = d
			if inside == null:
				inside = occupant_at(partner.get_loc(), partner.get_parent())
				push_dir = partner.mouth_dir()
			if inside != null and !offsets.has(inside):
				if !push_shape(inside, push_dir, direct, dest, offsets, queue):
					return null
			continue

		var shape: Variant = occupant_at(cell)
		if shape == null or offsets.has(shape):
			continue
		if !push_shape(shape, d, direct, dest, offsets, queue):
			return null
	return offsets

# Pushes shape in direction d and queues pushes for where its pieces land.
# The shape moves by d, except that a block inside a portal pair, pushed
# further in, comes out of the partner's mouth on its own: it gets an entry
# of its own in offsets (its extra offset on top of the shape's). A piece
# inside a portal pair pushed sideways blocks the move.
# Returns false if that blocks the whole move.
func push_shape(shape, d: Vector2i, direct: bool, dest: Vector2i, offsets: Dictionary, queue: Array) -> bool:
	if !(shape is ShapeThreeD):
		print('hit immovable!')
		return false
	if shape is PlayerOnlyShape and !direct:
		print('hit player-only shape indirectly!')
		return false
	offsets[shape] = d
	for piece in pieces(shape):
		if piece is Portal3D:
			# A portal can itself be inside another portal pair.
			var through: Variant = piece_motion(piece.get_loc(), d, shape, offsets)
			if through == null:
				return false
			if through[0] == d:
				if !carry_portal(piece, d, dest, offsets, queue):
					return false
			else:
				offsets[piece] = through[0] - d
				var exit_cell: Vector2i = piece.get_loc() + through[0]
				if exit_cell == dest:
					return false
				queue.push_back([exit_cell, through[1], false])
			continue
		var motion: Variant = piece_motion(piece.get_loc(), d, shape, offsets)
		if motion == null:
			return false
		if motion[0] != d:
			if !(piece is Block3D):
				return false
			offsets[piece] = motion[0] - d
		var target: Vector2i = piece.get_loc() + motion[0]
		if target == dest:
			return false  # Would land where the player is stepping.
		queue.push_back([target, motion[1], false])
	return true

# A portal moving by d with its shape. Seen from the portal, everything else
# moves the other way, so:
# - Mouth first: whatever is just ahead goes into the portal (it stays put and
#   ends up inside). Whatever was already inside comes out of the partner's
#   mouth. If something goes in while the partner holds something, that's
#   pushed out of the partner's mouth.
# - Back first: it pushes what's ahead, and whatever was inside stays put,
#   left in front of the mouth.
# - Side first: it pushes what's ahead and carries whatever is inside along,
#   pushing the whole shape that belongs to.
# A block inside that moves without its shape gets its own entry in offsets.
# Returns false if that blocks the whole move.
func carry_portal(portal: Portal3D, d: Vector2i, dest: Vector2i, offsets: Dictionary, queue: Array) -> bool:
	var cell: Vector2i = portal.get_loc()
	var ahead: Vector2i = cell + d
	if ahead == dest:
		return false  # Would land where the player is stepping.
	var n: Vector2i = portal.mouth_dir()
	var inside: Block3D = block_at(cell)
	if inside != null and offsets.has(inside.get_parent()):
		inside = null  # Already moving with its own shape.
	var partner: Portal3D = partner_of(portal)

	if d == n:
		var ahead_shape: Variant = occupant_at(ahead)
		var swallow: bool = ahead_shape != null and !offsets.has(ahead_shape)
		if swallow and !(ahead_shape is ShapeThreeD):
			return false
		if inside != null or swallow:
			if partner == null or loc == partner.get_loc():
				return false
		if inside != null:
			# Out of the partner's mouth (where the partner will be after this move).
			var partner_cell: Vector2i = partner.get_loc()
			if offsets.has(partner.get_parent()):
				partner_cell += d
			var exit_cell: Vector2i = partner_cell + partner.mouth_dir()
			if exit_cell == dest:
				return false
			offsets[inside] = exit_cell - inside.get_loc()
			queue.push_back([exit_cell, partner.mouth_dir(), false])
		elif swallow:
			var partner_shape: Variant = occupant_at(partner.get_loc())
			if partner_shape != null and !offsets.has(partner_shape):
				if !push_shape(partner_shape, partner.mouth_dir(), false, dest, offsets, queue):
					return false
		if !swallow:
			queue.push_back([ahead, d, false])
	elif d == -n:
		queue.push_back([ahead, d, false])
	else:
		queue.push_back([ahead, d, false])
		if inside != null:
			# Carried along: the whole shape the block belongs to moves too.
			if !push_shape(inside.get_parent(), d, false, dest, offsets, queue):
				return false
	return true

# Airlocks that this move closed destroy whatever is in their cell: blocks and
# portals of other shapes, and the player. airlock.locked still holds the state
# from before the move (airlocks update it in their own _physics_process).
func crush_airlocks(key: int) -> void:
	for airlock in get_tree().get_nodes_in_group("airlocks"):
		if airlock.locked or !airlock.would_lock():
			continue
		var cell: Vector2i = airlock.get_loc()
		for group in ["blocks", "portals"]:
			for node in get_tree().get_nodes_in_group(group):
				if node.get_loc() == cell and node.get_parent() != airlock.get_parent():
					destroy(node, group, key)
		if loc == cell and !dead:
			destroy(self, "player", key)

func destroy(node: Node3D, group: String, key: int) -> void:
	print("destroyed ", node.name)
	if !destroyed.has(key):
		destroyed[key] = []
	destroyed[key].push_back([node, group])
	if node == self:
		# Hide the mesh only: hiding the node would hide the camera too.
		dead = true
		_mesh = get("mesh")
		set("mesh", null)
		return
	node.visible = false
	node.remove_from_group(group)

func restore_destroyed(key: int) -> void:
	if !destroyed.has(key):
		return
	for entry in destroyed[key]:
		var node: Node3D = entry[0]
		if node == self:
			dead = false
			set("mesh", _mesh)
			continue
		node.visible = true
		node.add_to_group(entry[1])
	destroyed.erase(key)

# The block in cell, or null.
func block_at(cell: Vector2i) -> Block3D:
	for block in get_tree().get_nodes_in_group("blocks"):
		if block.get_loc() == cell:
			return block
	return null

# The pieces of a shape that take up a cell.
func pieces(shape) -> Array:
	var result = []
	for piece in shape.get_children():
		if piece is Block3D or piece is Portal3D:
			# Destroyed pieces have left their group.
			if piece.is_in_group("blocks") or piece.is_in_group("portals"):
				result.push_back(piece)
		elif piece is Airlock3D and piece.locked:
			result.push_back(piece)
	return result

# The shape owning the block or locked airlock in cell, or null. With host
# (the shape of a portal at cell), portals of other shapes count too: what's
# inside that portal. Otherwise portals are ignored.
func occupant_at(cell: Vector2i, host = null) -> Variant:
	for block in get_tree().get_nodes_in_group("blocks"):
		if block.get_loc() == cell:
			return block.get_parent()
	for airlock in get_tree().get_nodes_in_group("airlocks"):
		if airlock.locked and airlock.get_loc() == cell:
			return airlock.get_parent()
	if host != null:
		for portal in get_tree().get_nodes_in_group("portals"):
			if portal.get_loc() == cell and portal.get_parent() != host:
				return portal.get_parent()
	return null

# The portal at cell, or null, ignoring portals of exclude and of shapes in moving. If a portal is
# inside another one there are two; the one whose shape has more pieces is
# taken to be the outer one.
func portal_at(cell: Vector2i, exclude = null, moving: Dictionary = {}) -> Portal3D:
	var found: Portal3D = null
	var found_size := -1
	for portal in get_tree().get_nodes_in_group("portals"):
		if portal.get_loc() == cell and portal.get_parent() != exclude and !moving.has(portal.get_parent()):
			var size: int = portal.get_parent().get_child_count()
			if size > found_size:
				found = portal
				found_size = size
	return found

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
