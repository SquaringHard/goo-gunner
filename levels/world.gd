extends Node2D
## Tracks which level the player is in.
## - Camera: centered on the level the player is currently in (slides when it changes).
## - Checkpoint: the Spawn of the furthest level reached (levels ordered as children of
##   "Levels"). On respawn only that level is reset.

const CAMERA_SLIDE_TIME := 0.35

var levels: Array[Level] = []
@onready var camera: Camera2D = $Camera2D

var _view := -1          # level the camera shows
var _checkpoint := -1    # furthest level reached
var _tween: Tween

func _ready() -> void:
	add_to_group(&"world")
	for child in $Levels.get_children():
		if child is Level:
			levels.append(child)

func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player == null:
		return
	var i := _level_at(player.global_position)
	if i == -1:
		return
	if i != _view:
		var first := _view == -1
		_view = i
		_move_camera(levels[i].bounds().get_center(), first)
	if i > _checkpoint:
		_checkpoint = i
		player.set_checkpoint(levels[i].spawn_point())

## Called by the player on respawn: reset the checkpoint level.
func reset_checkpoint_level() -> void:
	if _checkpoint >= 0:
		levels[_checkpoint].reset()

func _level_at(point: Vector2) -> int:
	for i in levels.size():
		if levels[i].bounds().has_point(point):
			return i
	return -1

func _move_camera(target: Vector2, instant: bool) -> void:
	if _tween:
		_tween.kill()
	if instant:
		camera.global_position = target
		camera.reset_smoothing()
		return
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(camera, "global_position", target, CAMERA_SLIDE_TIME)
