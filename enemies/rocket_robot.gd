@tool
extends Robot
## Rocket-shooting robot (shared robot behaviour: see Robot). Stationary, mounted on a
## floor/wall/ceiling (rotate it in the editor like the running robot; it snaps onto the
## surface under its feet).
## IDLE:   player not in sight (out of `detect_range` or line of sight blocked).
## AIMING: player in sight; after `rest_time` it fires a rocket straight at the player,
##         then rests `rest_time` again before the next one, as long as it sees him.
## DEAD:   shot by goo: glued, harmless, solid, grabbable; falls when dropped.
## Touching it while alive kills the player. While aiming, a red line of sight (Sight)
## points at the player.

enum Mode { IDLE, AIMING }

const ROCKET_SCENE := preload("res://enemies/rocket.tscn")

@export var detect_range := 700.0     ## px
@export var rest_time := 1.0          ## sec between seeing the player / shots
@export var rocket_speed := 450.0     ## px/s

# Frames of the sprite sheet (robot2.png).
const FRAME_IDLE := 0
const FRAME_AIMING := 1
const FRAME_DEAD := 2

var mode := Mode.IDLE
var _timer := 0.0

## Red line of sight to the player while aiming.
@onready var sight: Line2D = $Sight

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
	var player := _player()
	if player == null or player.get("dead") or not _sees(player, detect_range):
		_set_mode(Mode.IDLE)
		return
	if mode == Mode.IDLE:
		_set_mode(Mode.AIMING)
		_timer = rest_time
	sight.points = [Vector2.ZERO, to_local(player.global_position)]
	_timer -= delta
	if _timer <= 0.0:
		_fire(player.global_position)
		_timer = rest_time

func _fire(target: Vector2) -> void:
	var dir := global_position.direction_to(target)
	var rocket := ROCKET_SCENE.instantiate()
	rocket.velocity = dir * rocket_speed
	rocket.rotation = dir.angle()
	rocket.position = global_position + dir * 24.0
	get_tree().current_scene.add_child(rocket)

func _set_mode(m: Mode) -> void:
	mode = m
	sight.visible = m == Mode.AIMING
	match m:
		Mode.IDLE: sprite.frame = FRAME_IDLE
		Mode.AIMING: sprite.frame = FRAME_AIMING

func _on_die() -> void:
	sight.visible = false
	sprite.frame = FRAME_DEAD

func reset() -> void:
	super()
	_set_mode(Mode.IDLE)
