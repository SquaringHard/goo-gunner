extends CharacterBody2D

const BLOCK := 32.0                     # px per block (16px tile scaled x2)
const SPEED := 150.0
const JUMP_VELOCITY := -390.0

# Goo gun propulsion (GDD values, in blocks)
const PROPEL_SPEED := 12.0 * BLOCK      # added opposite to aim on each shot
const PROPEL_DECEL := 20.0 * BLOCK      # px/s^2, bleeds horizontal speed above walk speed
## Upward recoil multiplier per consecutive mid-air upward shot (prevents infinite
## helicopter-spam while keeping full horizontal speed chaining). Resets on floor/goo.
const AIR_UP_SCALES: Array[float] = [1.0, 0.45, 0.15, 0.0]
const BOUNCE_FACTOR := 1.6              # v_new = v_old - 1.6 * v_ortho
const BOUNCE_MIN_SPEED := 100.0         # px/s, slower impacts just stop (no endless micro-bounces)
const GOO_GRACE := 0.2                  # sec after jumping/shooting off goo before it can grab you again
const GRAB_RANGE := 12.0                # px gap between us and an entity we can pick up
const RESPAWN_DELAY := 0.4              # sec lying dead before respawning
const WALK_FRAME_TIME := 0.15           # sec per walk frame

const TEX_IDLE := preload("res://player/guy0.png")
const TEX_WALK: Array[Texture2D] = [preload("res://player/guy0.png"), preload("res://player/guy1.png")]
const TEX_JUMP := preload("res://player/guy_jump.png")
const DEATH_EFFECT := preload("res://player/death_effect.tscn")

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var dead := false
var _respawn_timer := 0.0
var _walk_time := 0.0
var spawn_point: Vector2
## True after a goo shot until the player settles on the floor at normal speed.
## Only propelled impacts bounce, so normal jumping/landing feels the same as before.
var propelled := false
var _air_up_shots := 0
var _goo_grace := 0.0
## Goo we were touching after last frame's move (reused this frame instead of querying again).
var _goo: GooSplat = null
## Entity we're carrying, or null.
var carried: GooBody = null

@onready var sprite: Sprite2D = $Sprite2D
@onready var goo_gun: GooGun = $GooGun
@onready var collision_box: CollisionShape2D = $CollisionBox

func _ready() -> void:
	spawn_point = global_position
	add_to_group(&"player")
	goo_gun.fired.connect(_on_goo_fired)

func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("restart"):
		_flash()
		respawn()
		return

	_goo_grace = maxf(_goo_grace - delta, 0.0)

	if not is_on_floor(): velocity.y += gravity * delta
	if dead:
		velocity.x = 0.0
		move_and_slide()
		_respawn_timer -= delta
		if _respawn_timer <= 0.0: respawn()
		return

	if Input.is_action_just_pressed("grab"):
		if carried:
			drop_carried()
			Sfx.play(&"drop", -6.0)
		else: _try_grab()

	var goo := _goo if _goo_grace <= 0.0 and is_instance_valid(_goo) else null
	if goo:
		_stuck_process(goo)
		_set_texture(TEX_IDLE)
		return

	var dir := 0.0
	if Input.is_action_pressed("move_left"): dir -= 1.0
	if Input.is_action_pressed("move_right"): dir += 1.0

	if is_on_floor() and Input.is_action_pressed("jump"):
		velocity.y = JUMP_VELOCITY
		Sfx.play(&"jump", -6.0)

	if absf(velocity.x) > SPEED:
		# Carrying propulsion momentum: decelerate toward walk speed instead of snapping.
		velocity.x = move_toward(velocity.x, signf(velocity.x) * SPEED, PROPEL_DECEL * delta)
	else: velocity.x = dir * SPEED
	if dir != 0.0: sprite.flip_h = dir < 0.0

	var bounced := _move_with_bounce()
	_push_bodies(dir, delta)
	if is_on_floor(): _air_up_shots = 0
	if propelled and not bounced and is_on_floor() and absf(velocity.x) <= SPEED:
		propelled = false
	_animate(delta, dir)

## Airborne: jump frame. On the floor: walk cycle while walking, else idle.
func _animate(delta: float, dir: float) -> void:
	if not is_on_floor():
		_walk_time = 0.0
		_set_texture(TEX_JUMP)
	elif dir != 0.0:
		var prev_step := int(_walk_time / WALK_FRAME_TIME)
		_walk_time += delta
		var cur_step := int(_walk_time / WALK_FRAME_TIME)
		if cur_step != prev_step and cur_step % 2 == 1:
			Sfx.play(&"footstep", -12.0, 0.12)
		_set_texture(TEX_WALK[cur_step % TEX_WALK.size()])
	else:
		_walk_time = 0.0
		_set_texture(TEX_IDLE)

func _set_texture(tex: Texture2D) -> void:
	if sprite.texture != tex: sprite.texture = tex

## Walking into the side of a box / dead robot pushes it at walk speed.
func _push_bodies(dir: float, delta: float) -> void:
	if dir == 0.0: return
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var n := col.get_normal()
		if absf(n.x) < 0.7 or signf(n.x) == dir: continue   # not a side we're walking into
		var hit := col.get_collider() as Node
		var body := hit.get_parent() as GooBody if hit else null
		if body: body.push(dir * SPEED * delta)

## move_and_slide, but propelled impacts reflect part of the velocity instead of
## killing it. Returns true if a bounce happened.
func _move_with_bounce() -> bool:
	var v_before := velocity
	var was_goo := _goo != null
	move_and_slide()
	_goo = _touching_goo()
	if _goo:
		# Goo catches you instead of bouncing (momentum is killed next frame).
		if not was_goo: Sfx.play(&"goo_stick", -6.0)
		velocity = Vector2.ZERO
		propelled = false
		_air_up_shots = 0
		return false
	if not propelled: return false

	var v_new := v_before
	var bounced := false
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		var into := v_new.dot(n)          # negative = moving into the surface
		if into < -BOUNCE_MIN_SPEED:
			v_new -= BOUNCE_FACTOR * into * n
			bounced = true
	if bounced:
		velocity = v_new
		propelled = false   # one bounce per shot; next impact stops normally
		Sfx.play(&"bounce", -4.0)
	return bounced

## On goo: stuck in place, can't move or fall. Jump (or shoot) to get off.
func _stuck_process(goo: GooSplat) -> void:
	velocity = Vector2.ZERO
	propelled = false
	_air_up_shots = 0
	if Input.is_action_just_pressed("jump"):
		var n := goo.normal
		# Floor: jump up. Wall: jump up and away. Ceiling: drop down.
		var jump_dir := n if absf(n.x) < 0.5 else (n + Vector2.UP).normalized()
		velocity = jump_dir * -JUMP_VELOCITY
		_goo_grace = GOO_GRACE
		Sfx.play(&"jump", -6.0)
		move_and_slide()

func _touching_goo() -> GooSplat:
	if _goo_grace > 0.0: return null
	return GooSplat.find_touching(self, collision_box)

func _on_goo_fired(direction: Vector2, _hit_pos: Vector2, _hit_normal: Vector2, _collider: Object) -> void:
	var impulse := -direction * PROPEL_SPEED
	if impulse.y < -10.0:
		var up_scale := AIR_UP_SCALES[mini(_air_up_shots, AIR_UP_SCALES.size() - 1)]
		impulse.y *= up_scale
		_air_up_shots += 1
	velocity += impulse
	propelled = true
	_goo_grace = GOO_GRACE

## Pick up the closest grabbable entity within GRAB_RANGE.
func _try_grab() -> void:
	var reach := GooBody.box_rect(collision_box).grow(GRAB_RANGE)
	var best: GooBody = null
	var best_dist := INF
	for node in get_tree().get_nodes_in_group(GooBody.RESET_GROUP):
		var body := node as GooBody
		if body == null or not body.can_be_grabbed() or not reach.intersects(body.world_rect()):
			continue
		var d := body.global_position.distance_squared_to(global_position)
		if d < best_dist:
			best = body
			best_dist = d
	if best:
		carried = best
		best.grab(self)
		Sfx.play(&"grab", -5.0)

## Put the carried entity down in front of us (facing side) if there's room,
## otherwise let it fall from above our head.
func drop_carried() -> void:
	if carried == null: return
	var body := carried
	carried = null
	var my_half := (collision_box.shape as RectangleShape2D).size * 0.5
	var its_half := body.world_rect().size * 0.5
	var facing := -1.0 if sprite.flip_h else 1.0
	var box_center := Vector2(
		collision_box.global_position.x + facing * (my_half.x + its_half.x + 1.0),
		collision_box.global_position.y + my_half.y - its_half.y - 0.5)  # bottoms aligned
	var target := box_center - body.collision_box.position
	var fits := body.fits_at(target)
	body.release()
	if fits: body.global_position = target

func die() -> void:
	if dead: return
	drop_carried()
	dead = true
	sprite.visible = false
	var effect := DEATH_EFFECT.instantiate()
	effect.global_position = global_position
	get_tree().current_scene.add_child(effect)
	_respawn_timer = RESPAWN_DELAY
	Sfx.play(&"player_death", -2.0, 0.04)
	_flash()

func _flash() -> void:
	var world := get_tree().get_first_node_in_group(&"world")
	if world: world.flash()

func respawn() -> void:
	dead = false
	propelled = false
	_air_up_shots = 0
	_goo_grace = 0.0
	_goo = null
	if carried: carried.reset()   # carried from another level: back to its own start
	carried = null
	get_tree().call_group(&"rocket", "queue_free")   # rockets in flight
	get_tree().get_first_node_in_group(&"world").reset_checkpoint_level()
	sprite.visible = true
	velocity = Vector2.ZERO
	global_position = spawn_point

## Call from a checkpoint to change where the player respawns.
func set_checkpoint(point: Vector2) -> void:
	spawn_point = point
