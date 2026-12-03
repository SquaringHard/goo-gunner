extends Area2D
## Rocket: flies straight, kills the player on contact (hurtbox), explodes on the level.

const LIFETIME := 6.0
const GROUP := &"rocket"
const EXPLOSION_FRAME_TIME := 0.05   # sec per frame of explosion.png (8-frame strip)

var velocity := Vector2.ZERO
var _age := 0.0
var _exploded := false

@onready var _shape: Shape2D = $CollisionShape2D.shape

func _ready() -> void:
	add_to_group(GROUP)

func _physics_process(delta: float) -> void:
	if _exploded:
		return
	# Sweep this frame's whole path (a fast rocket would otherwise skip over the player).
	var motion := velocity * delta
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _shape
	query.transform = global_transform
	query.motion = motion
	query.collision_mask = collision_mask
	query.collide_with_areas = true
	var space := get_world_2d().direct_space_state
	var hit_at: float = space.cast_motion(query)[1]
	if hit_at < 1.0:
		global_position += motion * hit_at
		query.transform = global_transform
		query.motion = Vector2.ZERO
		for hit in space.intersect_shape(query, 4):
			_hit(hit.collider)
		_explode()
		return
	position += motion
	_age += delta
	if _age > LIFETIME:
		queue_free()

## Something in our path: kill it if it can die (the player's hurtbox).
func _hit(what: Object) -> void:
	var target := (what as Node).get_parent() if what is Area2D else null
	if target and target.has_method("die"):
		target.die()

func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	Sfx.play(&"explosion", -3.0, 0.08)
	$Sprite2D.visible = false
	var boom := $Explosion as Sprite2D
	boom.visible = true
	boom.global_rotation = 0.0
	var tween := create_tween()
	for f in boom.hframes:
		tween.tween_callback(boom.set_frame.bind(f))
		tween.tween_interval(EXPLOSION_FRAME_TIME)
	tween.tween_callback(queue_free)
