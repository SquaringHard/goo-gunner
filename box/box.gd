extends GooBody
## Box: falls under gravity, always solid for the player (like dead robots).
## Always grabbable and pushable (when not glued). Shot by goo: glued in place (see
## GooBody); when carried and dropped it falls normally again.

@export var normal_texture: Texture2D = preload("res://box/box.png")
@export var gooed_texture: Texture2D = preload("res://box/box_gooed.png")

## Has been shot at least once (stays true until the level resets).
var gooed := false

@onready var sprite: Sprite2D = $Sprite2D

func _on_goo_hit() -> void:
	gooed = true
	sprite.texture = gooed_texture

func reset() -> void:
	super()
	gooed = false
	sprite.texture = normal_texture
