extends AnimatableBody2D
## Door. Blocks everything like a wall. `open()` (called by a button) slides it up
## into the wall/ceiling, keeps it open for OPEN_TIME, then it slides shut again.
## It won't close on the player or an entity standing in the doorway (waits instead).
## Rotate it to make the door slide another way (it always slides toward its "up").
## `closes_behind`: a level-transition door instead (put it in the gap of the first
## shared column, as a child of the level on its left): starts open, slides shut once
## the player has fully crossed its column (any rotation: left->right, or falling
## through a door lying in the ceiling), and reopens on that level's reset.

## Same in every level (GDD).
const OPEN_TIME := 3.0       # sec
const SLIDE_TIME := 0.2      # sec to fully open/close
const BLOCKERS := 16 | GooBody.ENTITY_LAYER   # player, entities (robots, boxes)

@export var closes_behind := false

## 0 = closed, 1 = fully open.
var amount := 0.0
var _timer := 0.0
var _closed_pos: Vector2
var _height := 0.0
var _gate_open := true   # closes_behind: still open (player hasn't passed yet)
var _player_box: CollisionShape2D   # the player's, looked up once
var _start_side := 0     # closes_behind: side of the column the player was first seen on (-1/1); kept on reset

@onready var sprite: Sprite2D = $Sprite2D
@onready var shape_node: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	add_to_group(GooGun.NO_GOO_GROUP)
	add_to_group(GooBody.RESET_GROUP)
	_closed_pos = position
	_height = (shape_node.shape as RectangleShape2D).size.y
	# Upright gate doors are always crossed left -> right (even if the player starts
	# past them, e.g. placed in a later level for testing). Lying ones (in a ceiling or
	# floor) take the side the player is first seen on.
	if _upright(): _start_side = -1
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
	position = _closed_pos + Vector2.UP.rotated(rotation) * _height * _shown()
	_update_visual()

## `amount` snapped to whole texture rows, so the door moves and is cut in whole
## pixels (no flickering half-rows while sliding).
func _shown() -> float:
	var rows := sprite.texture.get_size().y if sprite.texture else 0.0
	return roundf(amount * rows) / rows if rows > 0.0 else amount

## The player has fully crossed our (block-wide) column: they're now completely on the
## other side of it from where they were first seen.
func _player_passed() -> bool:
	var side := _player_side()
	if side == 0: return false
	if _start_side == 0: _start_side = side
	return side != _start_side

## Which side of our column the player is fully on, across the doorway (-1 = left/above,
## 1 = right/below), or 0 while overlapping it.
func _player_side() -> int:
	if not is_instance_valid(_player_box):
		var player := get_tree().get_first_node_in_group(&"player")
		if player == null: return 0
		_player_box = player.get_node("CollisionBox")
	var rect := GooBody.box_rect(_player_box)
	var center := (get_parent() as Node2D).to_global(_closed_pos)
	var half := Level.BLOCK * 0.5
	if _upright():                                      # upright door: crossed sideways
		if rect.end.x <= center.x - half: return -1
		if rect.position.x >= center.x + half: return 1
	else:                                               # lying door: crossed vertically
		if rect.end.y <= center.y - half: return -1
		if rect.position.y >= center.y + half: return 1
	return 0

## Standing in a wall gap (slides vertically), not lying in a ceiling/floor.
func _upright() -> bool:
	return absf(Vector2.RIGHT.rotated(rotation).x) > 0.5

## Only the part of the door still in the doorway is drawn (the rest is "in the wall").
func _update_visual() -> void:
	var tex := sprite.texture
	if tex == null:
		return
	var size := tex.get_size()
	var shown := _shown()
	sprite.region_rect = Rect2(0.0, size.y * shown, size.x, size.y * (1.0 - shown))
	sprite.position = Vector2(-size.x * sprite.scale.x * 0.5, -_height * 0.5 + _height * shown)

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
