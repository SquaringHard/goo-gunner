extends Node2D
## Tracks which level the player is in.
## - Camera: centered on the level the player is in (slides when it changes). Switches to
##   the next level as soon as the player touches its entry (the 3rd shared column).
## - Checkpoint: the Spawn of the furthest level reached (levels ordered as children of
##   "Levels"). On respawn only that level is reset.

const CAMERA_SLIDE_TIME := 0.35
const FLASH_ALPHA := 0.8       # death flash: starting opacity of the white screen
const FLASH_TIME := 0.35       # sec to fade out

var levels: Array[Level] = []
@onready var camera: Camera2D = $Camera2D
@onready var bg: ColorRect = $Background
@onready var bg2: ColorRect = $Background2

var _view := -1          # level the camera shows
var _checkpoint := -1    # furthest level reached
var _tween: Tween
var _flash_rect: ColorRect
var _flash_tween: Tween
var _player: Node2D                 # looked up once
var _player_box: CollisionShape2D

func _ready() -> void:
	add_to_group(&"world")
	var layer := CanvasLayer.new()
	layer.layer = 90
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_flash_rect)
	add_child(layer)
	for child in $Levels.get_children():
		if child is Level: levels.append(child)

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node2D
		if _player == null: return
		_player_box = _player.get_node("CollisionBox")
	var player := _player
	var i := _level_for(GooBody.box_rect(_player_box), player.global_position)
	if i == -1: return
	if i != _view:
		var first := _view == -1
		_move_backgrounds(_view, i)
		_view = i
		_move_camera(levels[i].bounds().get_center(), first)
	if i > _checkpoint:
		_checkpoint = i
		player.set_checkpoint(levels[i].spawn_point())

## Brief white screen flash (on death / restart).
func flash() -> void:
	if _flash_tween: _flash_tween.kill()
	_flash_rect.color.a = FLASH_ALPHA
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash_rect, "color:a", 0.0, FLASH_TIME)

## Called by the player on respawn: reset the checkpoint level.
func reset_checkpoint_level() -> void:
	if _checkpoint >= 0: levels[_checkpoint].reset()

## Which level the camera should show: a later level as soon as the player touches its
## entry; back to an earlier one only once they've completely left the current one.
func _level_for(rect: Rect2, point: Vector2) -> int:
	for i in range(levels.size() - 1, _view, -1):
		if levels[i].entry_rect().intersects(rect): return i
	if _view >= 0 and levels[_view].bounds().intersects(rect): return _view
	return _level_at(point)

func _level_at(point: Vector2) -> int:
	for i in levels.size():
		if levels[i].bounds().has_point(point): return i
	return -1

## Snap the 2 backgrounds: one on the level being left, one on the level being entered
## (so the camera slide is covered). On the first level: that level and the one to its right.
func _move_backgrounds(from: int, to: int) -> void:
	if from < 0:   # first level
		from = to
		to = mini(to + 1, levels.size() - 1)
	bg.global_position = levels[from].bounds().position
	bg2.global_position = levels[to].bounds().position

func _move_camera(target: Vector2, instant: bool) -> void:
	if _tween: _tween.kill()
	if instant:
		camera.global_position = target
		camera.reset_smoothing()
		return
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(camera, "global_position", target, CAMERA_SLIDE_TIME)
