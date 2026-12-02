extends StaticBody2D
## Breakable window (finale). Solid like a wall until a goo shot hits it, then it
## shatters and can be passed through. Restored when its level resets.

@export var whole_texture: Texture2D = preload("res://levels/window.png")
@export var broken_texture: Texture2D = preload("res://levels/window_broken.png")

var broken := false

func _ready() -> void:
	add_to_group(GooBody.RESET_GROUP)

## Called by the goo gun when a shot hits it.
func goo_hit(_direction: Vector2) -> void:
	if not broken: Sfx.play(&"window_break", -2.0, 0.04)
	broken = true
	$Sprite2D.texture = broken_texture
	$CollisionShape2D.set_deferred("disabled", true)

func reset() -> void:
	broken = false
	$Sprite2D.texture = whole_texture
	$CollisionShape2D.set_deferred("disabled", false)
