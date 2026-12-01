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
var _attached := false
var _attach_tries := 0
var _graph: SurfaceGraph
var _loop := -1      # which surface loop we're crawling on
var _s := 0.0        # arc length along that loop
var _v := 0.0        # signed speed along the loop (px/s)
var _snapping := false

@onready var sprite: Sprite2D = $Sprite2D
@onready var hitbox: Area2D = $Hitbox

func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		set_notify_transform(true)
		return
	_enter_wait()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint() and not _snapping:
		_snapping = true
		_editor_snap()
		_snapping = false

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not _attached:
		# Level (tilemap) collision only exists after the first physics frame or so;
		# keep trying to snap onto our surface until the ray finds it.
		_attach_tries += 1
		if not _attach_to_surface(Vector2.UP.rotated(rotation)) and _attach_tries < 10:
			return
		_attached = true
		_start_position = global_position
		_start_rotation = rotation
		_start_n = surface_n
	if mode == Mode.CHASE and GooSplat.find_touching(self, collision_box):
		_die()             # crawled into goo: glued and dead where it is
		pinned = true
		set_standable(true)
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
	if player == null or player.get("dead"):
		return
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
	if player == null:
		return
	if _loop < 0 and not _locate_on_graph():
		return
	var length := _graph.loop_length(_loop)
	var target := _graph.closest_s(_loop, player.global_position)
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
	if dist >= 0.5:
		desired = dir * minf(speed, sqrt(2.0 * accel * dist))
	_v = move_toward(_v, desired, accel * delta)
	if absf(_v) < 0.01:
		return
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
	if tm == null:
		return false
	_graph = SurfaceGraph.for_tilemap(tm, _half())
	var found := _graph.locate(global_position, surface_n)
	_loop = found[0]
	_s = found[1]
	return _loop >= 0

func _level() -> TileMapLayer:
	var nodes := get_tree().current_scene.find_children("*", "TileMapLayer", true, false)
	return nodes[0] as TileMapLayer if not nodes.is_empty() else null

# ---------------------------------------------------------------- surfaces

## Snap onto the surface below our feet (along -up) and face away from it.
## Returns false if no surface was found.
func _attach_to_surface(up: Vector2) -> bool:
	surface_n = _snap_axis(up)
	rotation = surface_n.angle() + PI / 2.0
	var hit := _ray(global_position, global_position - surface_n * 2000.0)
	if hit.is_empty():
		return false
	global_position = (hit.position as Vector2) + surface_n * (_half().y + 0.1)
	return true

## Editor live snap: put our feet on the nearest tile surface below us (along -up),
## read straight from the tilemap cells (no physics in the editor).
func _editor_snap() -> void:
	var root := get_tree().edited_scene_root if get_tree() else null
	if root == null or not root.is_ancestor_of(self):
		return
	var nodes := root.find_children("*", "TileMapLayer", true, false)
	if nodes.is_empty():
		return
	var tm := nodes[0] as TileMapLayer
	var n := _snap_axis(Vector2.UP.rotated(rotation))
	var step := Vector2i(n)
	var cell := tm.local_to_map(tm.to_local(global_position))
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
	if not found:
		return
	var face := tm.to_global(tm.map_to_local(cell) + Vector2(n) * Vector2(tm.tile_set.tile_size) * 0.5)
	var half := (($CollisionBox as CollisionShape2D).shape as RectangleShape2D).size.y * 0.5
	var pos := global_position
	if n.x != 0.0:
		pos.x = face.x + n.x * (half + 0.1)
	else:
		pos.y = face.y + n.y * (half + 0.1)
	rotation = n.angle() + PI / 2.0
	global_position = pos

# ---------------------------------------------------------------- death

func goo_hit(direction: Vector2) -> void:
	_die()
	super(direction)

func _die() -> void:
	if mode == Mode.DEAD:
		return
	mode = Mode.DEAD
	hitbox.set_deferred("monitoring", false)
	sprite.texture = dead_texture

func _on_goo_hit() -> void:
	set_standable(true)   # dead robots are one-way platforms for the player

func _on_hitbox_area_entered(area: Area2D) -> void:
	if mode != Mode.CHASE: return
	var target := area.get_parent()
	if target.has_method("die"): target.die()

## Only dead robots can be picked up.
func can_be_grabbed() -> bool:
	return dead

func reset() -> void:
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
	if absf(v.x) > absf(v.y):
		return Vector2(signf(v.x), 0.0)
	return Vector2(0.0, signf(v.y))
