extends Area2D
## Rocket: flies straight, kills the player on contact (hurtbox), explodes on the level.

const LIFETIME := 6.0
const GROUP := &"rocket"
const EXPLOSION_TIME := 0.25

var velocity := Vector2.ZERO
var _age := 0.0
var _exploded := false

func _ready() -> void:
	add_to_group(GROUP)
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if _exploded:
		return
	position += velocity * delta
	_age += delta
	if _age > LIFETIME:
		queue_free()

func _on_area_entered(area: Area2D) -> void:
	var target := area.get_parent()
	if target.has_method("die"):
		target.die()
	_explode()

func _on_body_entered(_body: Node) -> void:
	_explode()

func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	set_deferred("monitoring", false)
	$Sprite2D.visible = false
	var boom := $Explosion as Sprite2D
	boom.visible = true
	boom.global_rotation = 0.0
	var tween := create_tween()
	tween.tween_property(boom, "modulate:a", 0.0, EXPLOSION_TIME)
	tween.tween_callback(queue_free)

## Remove every rocket in flight (on respawn).
static func clear_all(tree: SceneTree) -> void:
	tree.call_group(GROUP, "queue_free")
