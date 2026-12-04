@tool
class_name GooBody
extends CharacterBody2D
## Base for entities the goo gun can hit (robots, boxes).
## A goo hit instantly moves the body along the shot (a shape cast of its own
## collision shape) until it hits something. Stopped by the level: glued (pinned) in
## place, no moving, no gravity. Stopped by another solid body: stays loose.
## Needs a child CollisionShape2D named "CollisionBox". Optional child "Platform"
## (StaticBody2D on physics layer 7 "solid_entity") makes us solid for the player
## (stand on it, bump into its sides/bottom) while `solid`. Solid bodies also collide
## with each other's Platform (e.g. boxes and dead robots stack and block each other).

const SOLID_ENTITY_LAYER := 7   # layer number of the "solid_entity" Platforms
const ENTITY_LAYER := 8          # physics layer 4 "enemy" (goo-hittable entities)
const PIN_MAX_DISTANCE := 4000.0   # px, how far a goo hit can push a body
const PIN_STEP := 8.0              # px, sweep step (long sweeps can tunnel into merged tile collision)
## When a pushed body only grazes an edge (contact shorter than half a block),
## nudge it past the corner instead of gluing it there floating.
const CORNER_TOLERANCE := 16.0     # px
const RESET_GROUP := &"room_reset"

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
## Glued in place by a goo shot.
var pinned := false
## Node carrying us (the player), or null.
var carrier: CollisionObject2D = null
var _start_position: Vector2
var _start_rotation: float
var _start_layer: int
## Whether we're solid for the player (when not carried).
@export var solid := false
var _start_solid := false
var _player_body: PhysicsBody2D      # looked up once (see _player)
var _player_box: CollisionShape2D
var _fit_query: PhysicsShapeQueryParameters2D
## The player is (partly) inside us, e.g. we were dropped/pushed/fell onto them: we're
## not solid for them until they're out, so they don't get shoved or trapped.
var _passing_player := false

@onready var _platform_shape: CollisionShape2D = get_node_or_null("Platform/CollisionShape2D")

@onready var collision_box: CollisionShape2D = $CollisionBox

func _ready() -> void:
	if Engine.is_editor_hint():
		if _snaps_in_editor(): set_notify_transform(true)
		return
	_start_position = global_position
	_start_rotation = rotation
	_start_layer = collision_layer
	_start_solid = solid
	if _platform_shape: add_collision_exception_with(_platform_shape.get_parent())  # not our own
	_update_platform()
	add_to_group(RESET_GROUP)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	_update_player_pass()
	if carrier:
		_follow_carrier()
		return
	if pinned: return
	if GooSplat.find_touching(self, collision_box):
		_on_touch_goo()
		return
	_move(delta)

## Touching a goo splat (and not glued/carried): stuck, no movement this frame.
## Override for other reactions (e.g. robots die).
func _on_touch_goo() -> void:
	velocity = Vector2.ZERO

## Normal movement; override in subclasses.
func _move(delta: float) -> void:
	if not is_on_floor(): velocity.y += gravity * delta
	move_and_slide()

## Called by the goo gun for every body its shot passes through.
func goo_hit(direction: Vector2) -> void:
	if carrier: carrier.call("drop_carried")
	velocity = Vector2.ZERO
	var dir := direction.normalized()

	# Sweep against the level in short steps (one long sweep can tunnel into
	# merged tile collision).
	var travelled := 0.0
	var corrections := 0
	var stopped_by: Object = null
	while travelled < PIN_MAX_DISTANCE:
		var step := minf(PIN_STEP, PIN_MAX_DISTANCE - travelled)
		var col := move_and_collide(dir * step)
		if col == null:
			travelled += step
			continue
		travelled += col.get_travel().length()
		if corrections < 8 and _corner_correct(dir, col.get_normal()):
			corrections += 1
			continue
		stopped_by = col.get_collider()
		break
	# Glued only to the level: stopped by another body's Platform -> stays loose (falls).
	pinned = not (stopped_by is Node and (stopped_by as Node).get_parent() is GooBody)
	# Right away, so bodies swept after us in the same shot stop against us.
	_update_platform(true)

## Try sliding sideways (along the hit surface) by up to CORNER_TOLERANCE px so
## we can keep moving along `dir`. Smallest nudge wins. Returns true if nudged.
func _corner_correct(dir: Vector2, normal: Vector2) -> bool:
	var tangent := Vector2(-normal.y, normal.x)
	for offset in range(1, int(CORNER_TOLERANCE) + 1):
		for side in [1.0, -1.0]:
			var nudge: Vector2 = tangent * side * offset
			if test_move(global_transform, nudge): continue  # nudge itself is blocked
			if test_move(global_transform.translated(nudge), dir * PIN_STEP):
				continue  # still blocked after nudging
			global_position += nudge
			return true
	return false

## Our collision box on screen (axis-aligned, accounts for wall rotation).
func world_rect() -> Rect2:
	return box_rect(collision_box)

## Screen rect of a rectangle CollisionShape2D (rotations of 90° swap width/height).
static func box_rect(box: CollisionShape2D) -> Rect2:
	var size := (box.shape as RectangleShape2D).size
	if absf(sin(box.global_rotation)) > 0.7: size = Vector2(size.y, size.x)
	return Rect2(box.global_position - size * 0.5, size)

## Whether the player may pick this up right now (override in subclasses).
func can_be_grabbed() -> bool:
	return true

## Picked up: unstuck, and no longer collides with anything while carried.
func grab(by: CollisionObject2D) -> void:
	carrier = by
	pinned = false
	velocity = Vector2.ZERO
	collision_layer = 0
	_update_platform()

## Whether our collision box would fit at `pos` (with rotation `rot`) without
## overlapping anything we collide with.
func fits_at(pos: Vector2, rot := NAN) -> bool:
	if is_nan(rot): rot = rotation
	if _fit_query == null:
		_fit_query = PhysicsShapeQueryParameters2D.new()
		_fit_query.exclude = [get_rid()]
	_fit_query.shape = collision_box.shape
	_fit_query.transform = Transform2D(rot, pos) * collision_box.transform
	_fit_query.collision_mask = collision_mask
	return get_world_2d().direct_space_state.intersect_shape(_fit_query, 1).is_empty()

## Dropped: falls under gravity from where it is.
func release() -> void:
	carrier = null
	collision_layer = _start_layer
	velocity = Vector2.ZERO
	_update_platform()

## Pushed sideways by `dx` px (by the player walking into us), stopped by the level.
## Only when loose: not glued, carried, or stuck on goo.
func push(dx: float) -> void:
	if pinned or carrier or GooSplat.find_touching(self, collision_box): return
	move_and_collide(Vector2(dx, 0.0))

## Make us solid for the player or not.
func set_solid(on: bool) -> void:
	solid = on
	_update_platform()

## Solid for the player right now (carried bodies never are).
func _blocks_player() -> bool:
	return solid and carrier == null

## `now`: apply immediately (incl. the Platform's physics position) instead of next
## frame; only safe outside physics callbacks.
func _update_platform(now := false) -> void:
	set_collision_mask_value(SOLID_ENTITY_LAYER, solid)
	if _platform_shape == null: return
	var on := _blocks_player()
	var platform := _platform_shape.get_parent() as StaticBody2D
	if on:
		# Keep the solid box upright whatever our rotation, covering our box as it is on screen.
		platform.global_rotation = 0.0
		var shape := RectangleShape2D.new()
		shape.size = world_rect().size
		_platform_shape.shape = shape
	if not now:
		_platform_shape.set_deferred("disabled", not on)
		return
	_platform_shape.disabled = not on
	PhysicsServer2D.body_set_state(platform.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, platform.global_transform)

## The player (and its CollisionBox in _player_box), or null if there's none.
func _player() -> PhysicsBody2D:
	if not is_instance_valid(_player_body):
		_player_body = get_tree().get_first_node_in_group(&"player") as PhysicsBody2D
		if _player_body: _player_box = _player_body.get_node("CollisionBox")
	return _player_body

## Let the player pass through us while they're inside us (see _passing_player).
func _update_player_pass() -> void:
	if _platform_shape == null or _player() == null: return
	var inside := _blocks_player() and world_rect().grow(-1.0).intersects(box_rect(_player_box))
	if inside == _passing_player: return
	_passing_player = inside
	var platform := _platform_shape.get_parent() as PhysicsBody2D
	if inside: _player_body.add_collision_exception_with(platform)
	else: _player_body.remove_collision_exception_with(platform)

## Sit centered on top of the carrier's head. Start with our bottom at the carrier's
## center, pushed sideways out of any wall, then sweep up so a ceiling stops us.
func _follow_carrier() -> void:
	var carrier_box: CollisionShape2D = carrier.get_node("CollisionBox")
	var carrier_half := (carrier_box.shape as RectangleShape2D).size.y * 0.5
	var my_size := world_rect().size
	var start := carrier_box.global_position - collision_box.position + Vector2.UP * my_size.y * 0.5
	if not fits_at(start):
		for d in range(1, int(my_size.x * 0.5) + 1):
			if fits_at(start + Vector2(d, 0)):
				start.x += d
				break
			if fits_at(start - Vector2(d, 0)):
				start.x -= d
				break
	global_position = start
	move_and_collide(Vector2.UP * (carrier_half + 1.0))

# ---------------------------------------------------------------- editor snap

static var _snapping := false

## Override to return true for bodies that sit on a surface (robots): in the editor they
## snap live onto the surface under their feet while dragged/rotated.
func _snaps_in_editor() -> bool:
	return false

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint():
		snap_to_surface(self, (collision_box.shape as RectangleShape2D).size.y * 0.5)

## Editor live snap (also used by door buttons): put `node`'s feet (`half` px below its
## center, along its -up) on the nearest tile surface below it, and square up its
## rotation to that surface. Read straight from the tilemap cells (no physics in the editor).
static func snap_to_surface(node: Node2D, half: float) -> void:
	if _snapping: return   # our own move below re-triggers the transform notification
	var root := node.get_tree().edited_scene_root if node.get_tree() else null
	if root == null or not root.is_ancestor_of(node): return
	var tm := find_tilemap(root)
	if tm == null: return
	var n := snap_axis(Vector2.UP.rotated(node.rotation))
	var step := Vector2i(n)
	var cell := tm.local_to_map(tm.to_local(node.global_position))
	var found := false
	if tm.get_cell_source_id(cell) != -1:
		# Inside a block: walk out along up to the first free cell.
		for i in 200:
			if tm.get_cell_source_id(cell + step) == -1:
				found = true
				break
			cell += step
	else:
		# In the air: walk down (against up) to the first block.
		for i in 200:
			cell -= step
			if tm.get_cell_source_id(cell) != -1:
				found = true
				break
	if not found: return
	var face := tm.to_global(tm.map_to_local(cell) + Vector2(n) * Vector2(tm.tile_set.tile_size) * 0.5)
	var pos := node.global_position
	if n.x != 0.0: pos.x = face.x + n.x * (half + 0.1)
	else: pos.y = face.y + n.y * (half + 0.1)
	_snapping = true
	node.rotation = n.angle() + PI / 2.0
	node.global_position = pos
	_snapping = false

## The level tilemap: the first TileMapLayer under `root` ("Tiles", before "Spikes"), or null.
static func find_tilemap(root: Node) -> TileMapLayer:
	var nodes := root.find_children("*", "TileMapLayer", true, false)
	return null if nodes.is_empty() else nodes[0] as TileMapLayer

## `v` snapped to the closest of up/down/left/right (zero -> up).
static func snap_axis(v: Vector2) -> Vector2:
	if v == Vector2.ZERO: return Vector2.UP
	if absf(v.x) > absf(v.y): return Vector2(signf(v.x), 0.0)
	return Vector2(0.0, signf(v.y))

## Restore the state from level start (called on player respawn).
func reset() -> void:
	carrier = null
	set_solid(_start_solid)
	collision_layer = _start_layer
	global_position = _start_position
	rotation = _start_rotation
	velocity = Vector2.ZERO
	pinned = false
