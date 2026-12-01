@tool
extends GooBody
## Running robot.
## WAIT:   idle on its surface (harmless). Wakes when the player is within
##         `detect_range` with clear line of sight.
## CHASE:  crawls along the surfaces (floor/wall/ceiling) connected to the one it's on
##         (see SurfaceGraph), to the reachable spot closest to the player, taking the
##         shorter way round. Speeds up / slows down smoothly (`accel`). Never jumps or falls.
##         Stuck on goo -> DEAD (glued where it is). Stuck because its box doesn't fit
##         somewhere (e.g. a narrow gap) -> back to WAIT where it stopped.
## DEAD:   shot by goo: glued, harmless, standable, grabbable; falls normally when dropped.
##
## Placement: drag the robot near a surface; in the editor it snaps live onto the
## surface under its feet. Rotate it to put it on a wall (±90°) or ceiling (180°).

enum Mode { WAIT, CHASE, DEAD }

const SETTLE_MAX := 16.0    # px, less contact than this (half a block) -> slide onto the block
const SETTLE_TIME := 0.08   # sec, that slide

@export var speed := 225.0                  ## px/s while chasing
@export var accel := 1200.0                 ## px/s², how fast it speeds up / slows down / turns around
@export var detect_range := 140.0           ## px, wake-up distance
@export var wait_texture: Texture2D = preload("res://enemies/robot1_idle.png")
@export var active_texture: Texture2D = preload("res://enemies/robot1_active.png")
@export var dead_texture: Texture2D = preload("res://enemies/robot1_dead.png")

var mode := Mode.WAIT
var dead: bool:
	get: return mode == Mode.DEAD
## Outward normal of the surface we're on (our "up").
var surface_n := Vector2.UP

var _start_n := Vector2.UP
var _graph: SurfaceGraph
var _loop := -1      # which surface loop we're crawling on
var _s := 0.0        # arc length along that loop
var _v := 0.0        # signed speed along the loop (px/s)
var _settle_tween: Tween

@onready var sprite: Sprite2D = $Sprite2D
@onready var hitbox: Area2D = $Hitbox

func _ready() -> void:
	super()
	if Engine.is_editor_hint(): return
	# Placement (position/rotation) is done by the editor snap; our "up" follows the rotation.
	surface_n = _snap_axis(Vector2.UP.rotated(rotation))
	_start_n = surface_n
	_enter_wait()

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if mode != Mode.DEAD and GooSplat.find_touching(self, collision_box):
		_die()             # touching goo: glued and dead where it is
		pinned = true
		set_standable(true)
		_settle(-surface_n)
		return
	super(delta)

# ---------------------------------------------------------------- modes

func _move(delta: float) -> void:
	match mode:
		Mode.WAIT: _wait_process()
		Mode.CHASE: _chase_process(delta)
		Mode.DEAD: super(delta)  # plain gravity (e.g. after being dropped)

func _enter_wait() -> void:
	mode = Mode.WAIT
	_v = 0.0
	hitbox.set_deferred("monitoring", false)
	sprite.texture = wait_texture

func _wait_process() -> void:
	var player := _player()
	if player == null or player.get("dead"): return
	if global_position.distance_to(player.global_position) > detect_range:
		return
	if not _ray(global_position, player.global_position).is_empty():
		return  # line of sight blocked
	mode = Mode.CHASE
	_v = 0.0
	sprite.texture = active_texture
	hitbox.set_deferred("monitoring", true)

func _chase_process(delta: float) -> void:
	var player := _player()
	if player == null: return
	if _loop < 0 and not _locate_on_graph(): return
	var length := _graph.loop_length(_loop)
	# Only stop where at least half a block is under us (so we only go round a corner
	# when the target spot past it is properly on the next surface).
	var target := _graph.stop_s(_loop, _graph.closest_s(_loop, player.global_position), player.global_position, SETTLE_MAX)
	# Shorter way round the loop.
	var ahead := fposmod(target - _s, length)
	var dir := 1.0
	var dist := ahead
	if length - ahead < ahead:
		dir = -1.0
		dist = length - ahead
	# Ease: accelerate toward full speed in that direction, brake so we stop at the
	# target, and decelerate before reversing when the direction changes.
	var desired := 0.0
	if dist >= 0.5: desired = dir * minf(speed, sqrt(2.0 * accel * dist))
	_v = move_toward(_v, desired, accel * delta)
	if absf(_v) < 0.01: return
	var new_s := fposmod(_s + _v * delta, length)
	var pose := _graph.pose_at(_loop, new_s)
	if pose.straight and not fits_at(pose.pos, pose.rot):
		_enter_wait()  # doesn't fit (e.g. narrow gap): stuck -> wait here
		return
	_s = new_s
	global_position = pose.pos
	rotation = pose.rot
	surface_n = pose.n
	sprite.flip_h = _v < 0.0

## Find the surface loop we're standing on. Returns false if we're not on one.
func _locate_on_graph() -> bool:
	var tm := _level()
	if tm == null: return false
	_graph = SurfaceGraph.for_tilemap(tm, _half())
	var found := _graph.locate(global_position, surface_n)
	_loop = found[0]
	_s = found[1]
	return _loop >= 0

func _level() -> TileMapLayer:
	var nodes := get_tree().current_scene.find_children("*", "TileMapLayer", true, false)
	return nodes[0] as TileMapLayer if not nodes.is_empty() else null

# ---------------------------------------------------------------- death

func goo_hit(direction: Vector2) -> void:
	_die()
	super(direction)
	_settle(direction)

func _die() -> void:
	if mode == Mode.DEAD: return
	mode = Mode.DEAD
	hitbox.set_deferred("monitoring", false)
	sprite.texture = dead_texture
	# Square up (it may have died mid-way round a corner) and get out of any block.
	rotation = snappedf(rotation, PI / 2.0)
	_unstick()

## Smallest axis nudge (up to half a block) that gets our box out of the level.
func _unstick() -> void:
	if fits_at(global_position): return
	for offset in range(1, int(SETTLE_MAX) + 1):
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			if fits_at(global_position + d * offset):
				global_position += d * offset
				return

## Glued against a surface (found along `dir`): if less than half a block of the
## touching side has blocks behind it, slide quickly onto the block.
func _settle(dir: Vector2) -> void:
	var tm := _level()
	if tm == null: return
	# Which side touches: the blocked axis direction closest to `dir`.
	var side := Vector2.ZERO
	var best := -INF
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		if test_move(global_transform, d * 0.5) and d.dot(dir) > best:
			side = d
			best = d.dot(dir)
	if side == Vector2.ZERO: return
	# Sample the line just beyond that side, 1px apart.
	var rect := _world_rect()
	var along := Vector2(absf(side.y), absf(side.x))     # direction along the side
	var length := rect.size.dot(along)
	var start := rect.get_center() + side * (rect.size.dot(side.abs()) * 0.5 + 1.0) - along * length * 0.5
	var solid := 0
	var solid_sum := 0.0
	for i in int(length):
		var t := i + 0.5
		if tm.get_cell_source_id(tm.local_to_map(tm.to_local(start + along * t))) != -1:
			solid += 1
			solid_sum += t
	if solid == 0 or solid >= SETTLE_MAX: return
	# Slide toward the supported end until the whole side is on the block.
	var toward := 1.0 if solid_sum / solid > length * 0.5 else -1.0
	var target := global_position + along * toward * (length - solid)
	if not fits_at(target): return
	_settle_tween = create_tween()
	_settle_tween.tween_property(self, "global_position", target, SETTLE_TIME)

func _on_goo_hit() -> void:
	set_standable(true)   # dead robots are one-way platforms for the player

func _on_hitbox_area_entered(area: Area2D) -> void:
	if mode != Mode.CHASE: return
	var target := area.get_parent()
	if target.has_method("die"): target.die()

func _snaps_in_editor() -> bool:
	return true

## Only dead robots can be picked up.
func can_be_grabbed() -> bool:
	return dead

func reset() -> void:
	if _settle_tween: _settle_tween.kill()
	super()
	surface_n = _start_n
	_loop = -1
	_enter_wait()

# ---------------------------------------------------------------- helpers

## Half size of our box in our own frame (x = along surface, y = away from it).
func _half() -> Vector2:
	return (collision_box.shape as RectangleShape2D).size * 0.5

func _player() -> Node2D:
	return get_tree().get_first_node_in_group(&"player") as Node2D

## Ray against the level. Returns the hit dictionary or {}.
func _ray(from: Vector2, to: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(from, to, 1, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(query)

static func _snap_axis(v: Vector2) -> Vector2:
	if absf(v.x) > absf(v.y): return Vector2(signf(v.x), 0.0)
	return Vector2(0.0, signf(v.y))
