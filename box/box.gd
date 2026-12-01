extends GooBody
## Box: falls under gravity, the player can always stand on it (one-way platform on top),
## the player walks through its sides (like dead robots).
## Shot by goo: glued in place (see GooBody) and from then on grabbable; when carried
## and dropped it falls normally again.

@export var normal_texture: Texture2D = preload("res://box/box.png")
@export var gooed_texture: Texture2D = preload("res://box/box_gooed.png")

## Has been shot at least once (stays true until the level resets).
var gooed := false

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	set_standable(true)

func _on_goo_hit() -> void:
	gooed = true
	sprite.texture = gooed_texture

## Only boxes that have been shot can be picked up.
func can_be_grabbed() -> bool:
	return gooed

func reset() -> void:
	super()
	gooed = false
	sprite.texture = normal_texture
	set_standable(true)
