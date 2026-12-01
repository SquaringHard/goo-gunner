@tool
extends GooBody
## Rocket-shooting robot. Stationary, mounted on a floor/wall/ceiling (rotate it in the
## editor like the running robot; it snaps onto the surface under its feet).
## IDLE:   player not in sight (out of `detect_range` or line of sight blocked).
## AIMING: player in sight; after `rest_time` it fires a rocket straight at the player,
##         then rests `rest_time` again before the next one, as long as it sees him.
## DEAD:   shot by goo: glued, harmless, standable, grabbable; falls when dropped.
## Touching it while alive kills the player.

enum Mode { IDLE, AIMING, DEAD }

const ROCKET_SCENE := preload("res://enemies/rocket.tscn")

@export var detect_range := 700.0     ## px
@export var rest_time := 1.0          ## sec between seeing the player / shots
@export var rocket_speed := 450.0     ## px/s
@export var idle_texture: Texture2D = preload("res://enemies/robot2_idle.png")
@export var aiming_texture: Texture2D = preload("res://enemies/robot2_aiming.png")
@export var dead_texture: Texture2D = preload("res://enemies/robot2_dead.png")

var mode := Mode.IDLE
var dead: bool:
	get: return mode == Mode.DEAD
var _timer := 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var hitbox: Area2D = $Hitbox

func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_set_mode(Mode.IDLE)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if dead:
		super(delta)   # glued / carried / falling like any GooBody
		return
	_aim_process(delta)

func _aim_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player == null or player.get("dead") or not _sees(player):
		_set_mode(Mode.IDLE)
		return
	if mode == Mode.IDLE:
		_set_mode(Mode.AIMING)
		_timer = rest_time
	_timer -= delta
	if _timer <= 0.0:
		_fire(player.global_position)
		_timer = rest_time

func _sees(player: Node2D) -> bool:
	if global_position.distance_to(player.global_position) > detect_range:
		return false
	var query := PhysicsRayQueryParameters2D.create(global_position, player.global_position, 1, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func _fire(target: Vector2) -> void:
	var dir := global_position.direction_to(target)
	var rocket := ROCKET_SCENE.instantiate()
	rocket.velocity = dir * rocket_speed
	rocket.rotation = dir.angle()
	rocket.position = global_position + dir * 24.0
	get_tree().current_scene.add_child(rocket)

func _set_mode(m: Mode) -> void:
	mode = m
	match m:
		Mode.IDLE: sprite.texture = idle_texture
		Mode.AIMING: sprite.texture = aiming_texture
		Mode.DEAD: sprite.texture = dead_texture
	hitbox.set_deferred("monitoring", m != Mode.DEAD)

func goo_hit(direction: Vector2) -> void:
	_set_mode(Mode.DEAD)
	super(direction)

func _on_goo_hit() -> void:
	set_standable(true)   # dead robots are one-way platforms for the player

func _on_hitbox_area_entered(area: Area2D) -> void:
	if dead: return
	var target := area.get_parent()
	if target.has_method("die"): target.die()

func can_be_grabbed() -> bool:
	return dead

func _snaps_in_editor() -> bool:
	return true

func reset() -> void:
	super()
	_set_mode(Mode.IDLE)
