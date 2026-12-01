class_name GooGun
extends Node2D
## Hit-scan goo gun. Aims at the mouse, fires on left click.

## Emitted on every shot. `collider` is null if nothing was hit.
signal fired(direction: Vector2, hit_position: Vector2, hit_normal: Vector2, collider: Object)

const COOLDOWN := 0.125          # sec, max 8 shots/sec
## Solid level pieces in this group never get goo splats (e.g. doors that move).
const NO_GOO_GROUP := &"no_goo"
const MAX_RANGE := 10000.0       # px, "infinite" range
const SHOT_RADIUS := 3.0         # px, small width so it doesn't clip through wall corners

## Layers that stop the shot (the level).
@export_flags_2d_physics var surface_mask: int = 1
## Layers the shot passes through, blasting each body along the shot (robots, boxes).
@export_flags_2d_physics var entity_mask: int = GooBody.ENTITY_LAYER

const MAX_ENTITIES_PER_SHOT := 32

var _cooldown_left := 0.0
var _shape := CircleShape2D.new()

func _ready() -> void:
	_shape.radius = SHOT_RADIUS

func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	var shooter := get_parent()
	if shooter and shooter.get("dead"):
		return
	if Input.is_action_just_pressed("shoot") and _cooldown_left <= 0.0 and not _mouse_on_ui():
		var dir := (get_global_mouse_position() - global_position).normalized()
		if dir != Vector2.ZERO:
			_fire(dir)

func _fire(dir: Vector2) -> void:
	_cooldown_left = COOLDOWN
	var origin := global_position
	var space := get_world_2d().direct_space_state
	var exclude: Array[RID] = []
	var shooter := get_parent()
	if shooter is CollisionObject2D:
		exclude.append(shooter.get_rid())

	# 1) Where does the shot hit the level?
	var hit_pos := origin + dir * MAX_RANGE
	var hit_normal := -dir
	var collider: Object = null
	var surface_dist := MAX_RANGE
	var hit := _cast(space, origin, dir, MAX_RANGE, surface_mask, exclude)
	if not hit.is_empty():
		hit_pos = hit.point
		hit_normal = hit.normal
		collider = hit.collider
		surface_dist = hit.distance

	# 2) Entities between us and that surface. Things that only react to shots
	#    (e.g. buttons) are passed through. The first GooBody (robot, box) stops the
	#    shot: the goo carries it along until it hits the level, where it's glued, and
	#    the shot ends there (no splat on the surface behind it).
	var pierced: Array[Object] = []
	var stopper: GooBody = null
	for i in MAX_ENTITIES_PER_SHOT:
		var e_hit := _cast(space, origin, dir, surface_dist, entity_mask, exclude)
		if e_hit.is_empty():
			break
		exclude.append(e_hit.rid)
		if e_hit.collider is GooBody:
			stopper = e_hit.collider
			break
		if e_hit.collider.has_method("goo_hit"):
			pierced.append(e_hit.collider)
	for thing in pierced:
		thing.goo_hit(dir)

	if stopper:
		stopper.goo_hit(dir)
		hit_pos = stopper.global_position
		hit_normal = -dir
		collider = stopper
		_spawn_trail(origin, hit_pos, true)
	else:
		_spawn_trail(origin, hit_pos, collider != null)
		if collider and collider.has_method("goo_hit"):
			collider.goo_hit(dir)   # level pieces that react to shots (e.g. windows)
		elif collider is TileMapLayer or (collider is StaticBody2D and not collider.is_in_group(NO_GOO_GROUP)):
			GooSplat.spawn(get_tree().current_scene, collider, hit_pos, hit_normal, dir)
	fired.emit(dir, hit_pos, hit_normal, collider)

## Sweeps the shot circle from `origin` along `dir` for `length` px.
## Returns {} or {point, normal, collider, rid, distance} for the first hit.
func _cast(space: PhysicsDirectSpaceState2D, origin: Vector2, dir: Vector2, length: float, mask: int, exclude: Array[RID]) -> Dictionary:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _shape
	query.transform = Transform2D(0.0, origin)
	query.motion = dir * length
	query.collision_mask = mask
	query.exclude = exclude
	var fractions := space.cast_motion(query)
	if fractions[1] >= 1.0:
		return {}
	# Casts are only accurate to ~1/256 of their length: refine with a short
	# second cast starting from the last safe point.
	var safe_dist := length * fractions[0]
	var refine_len := length * (fractions[1] - fractions[0]) + 1.0
	query.transform = Transform2D(0.0, origin + dir * safe_dist)
	query.motion = dir * refine_len
	var fine := space.cast_motion(query)
	var contact_dist := safe_dist + refine_len * minf(fine[1], 1.0)
	# Move the shape to the first contact and ask what it touched.
	var contact_center := origin + dir * contact_dist
	query.transform = Transform2D(0.0, contact_center)
	query.motion = Vector2.ZERO
	var info := space.get_rest_info(query)
	if info.is_empty():
		return {}
	return {
		point = info.point,
		normal = info.normal,
		collider = instance_from_id(info.collider_id),
		rid = info.rid,
		distance = contact_dist,
	}

func _spawn_trail(from: Vector2, to: Vector2, did_hit: bool) -> void:
	var trail := GooTrail.new()
	trail.from = from
	trail.to = to
	trail.show_splat = did_hit
	get_tree().current_scene.add_child(trail)

## True while the mouse is over a HUD button (clicking it shouldn't also shoot).
func _mouse_on_ui() -> bool:
	var hud := get_tree().get_first_node_in_group(&"hud")
	return hud != null and hud.is_mouse_on_ui()
