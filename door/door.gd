extends AnimatableBody2D
## Door. Blocks everything like a wall. `open()` (called by a button) slides it up
## into the wall/ceiling, keeps it open for OPEN_TIME, then it slides shut again.
## It won't close on the player or an entity standing in the doorway (waits instead).
## Rotate it to make the door slide another way (it always slides toward its "up").
## `closes_behind`: a level-transition door instead (put it in the gap of the first
## shared column, as a child of the level on its left): starts open, slides shut once
## the player has fully left its column to the right, and reopens on that level's reset.

## Same in every level (GDD).
const OPEN_TIME := 3.0       # sec
const SLIDE_TIME := 0.2      # sec to fully open/close
const BLOCKERS := 16 | 8     # player, entities (robots, boxes)

@export var closes_behind := false

## 0 = closed, 1 = fully open.
var amount := 0.0
var _timer := 0.0
var _closed_pos: Vector2
var _height := 0.0
var _gate_open := true   # closes_behind: still open (player hasn't passed yet)

@onready var sprite: Sprite2D = $Sprite2D
@onready var shape_node: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	add_to_group(GooGun.NO_GOO_GROUP)
	add_to_group(GooBody.RESET_GROUP)
	_closed_pos = position
	_height = (shape_node.shape as RectangleShape2D).size.y
	sprite.centered = false
	sprite.region_enabled = true
	reset()

## Open now (or keep open for another OPEN_TIME if already open).
func open() -> void:
	if not is_open(): Sfx.play(&"door_open", -6.0, 0.04)
	_timer = OPEN_TIME

func is_open() -> bool:
	return _timer > 0.0

func _physics_process(delta: float) -> void:
	if closes_behind and _gate_open and _player_passed():
		_gate_open = false
		Sfx.play(&"door_open", -7.0, 0.04)
	var target := 1.0 if closes_behind and _gate_open else 0.0
	if _timer > 0.0:
		_timer -= delta
		target = 1.0
	elif amount > target and _doorway_blocked():
		target = amount   # someone in the way: wait
	if amount == target:
		return
	amount = move_toward(amount, target, delta / SLIDE_TIME)
	_place()

func _place() -> void:
	position = _closed_pos + Vector2.UP.rotated(rotation) * _height * amount
	_update_visual()

## The player is fully to the right of our (block-wide) column.
func _player_passed() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player == null: return false
	var column_right := (get_parent() as Node2D).to_global(_closed_pos).x + Level.BLOCK * 0.5
	return GooBody.box_rect(player.get_node("CollisionBox")).position.x >= column_right

## Only the part of the door still in the doorway is drawn (the rest is "in the wall").
func _update_visual() -> void:
	var tex := sprite.texture
	if tex == null:
		return
	var size := tex.get_size()
	sprite.region_rect = Rect2(0.0, size.y * amount, size.x, size.y * (1.0 - amount))
	sprite.position = Vector2(-size.x * sprite.scale.x * 0.5, -_height * 0.5 + _height * amount)

func _doorway_blocked() -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape_node.shape
	query.transform = get_parent().get_global_transform() * Transform2D(rotation, _closed_pos)
	query.collision_mask = BLOCKERS
	query.exclude = [get_rid()]
	return not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()

func reset() -> void:
	_timer = 0.0
	_gate_open = true
	amount = 1.0 if closes_behind else 0.0
	_place()
