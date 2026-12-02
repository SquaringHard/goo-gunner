@tool
extends StaticBody2D
## Wall button that opens `door`. Pressed by touching it or shooting it with goo.
## Lit while the door is open. A dotted line connects it to its door (GDD).
## In the editor it sticks live onto the surface under its bottom, like robots: rotate it
## so its top faces out of the wall.

@export var door: NodePath:
	set(v):
		door = v
		queue_redraw()
@export var off_texture: Texture2D = preload("res://door/button_off.png")
@export var on_texture: Texture2D = preload("res://door/button_on.png")
@export var line_color := Color(0.55, 0.1, 0.1, 0.8)

const DOT := 3.0
const DOT_GAP := 8.0

var _snapping := false

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	if Engine.is_editor_hint():
		set_notify_transform(true)
		return
	$PressArea.body_entered.connect(func(_b: Node) -> void: press())

func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSFORM_CHANGED: return
	queue_redraw()
	if Engine.is_editor_hint() and not _snapping:
		_snapping = true
		GooBody.snap_to_surface(self, ($CollisionShape2D.shape as RectangleShape2D).size.y * 0.5)
		_snapping = false

func press() -> void:
	var d := _door()
	if d:
		d.open()

## Goo shots passing through press it.
func goo_hit(_direction: Vector2) -> void:
	press()

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()   # follow the door while editing
		return
	var d := _door()
	sprite.texture = on_texture if d and d.is_open() else off_texture

func _door() -> Node2D:
	return get_node_or_null(door) as Node2D

func _draw() -> void:
	var d := _door()
	if d == null:
		return
	var to := to_local(d.global_position)
	var length := to.length()
	var dir := to / maxf(length, 0.001)
	var s := 0.0
	while s < length:
		draw_rect(Rect2(dir * s - Vector2(DOT, DOT) * 0.5, Vector2(DOT, DOT)), line_color)
		s += DOT_GAP
