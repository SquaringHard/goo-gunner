extends Node2D
## Tracks which level the player is in.
## - Camera: centered on the level the player is in (slides when it changes). Switches to
##   the next level as soon as the player touches its entry (the 3rd shared column).
## - Checkpoint: the Spawn of the furthest level reached (levels ordered as children of
##   "Levels"). On respawn only that level is reset.

const CAMERA_SLIDE_TIME := 0.35
const FLASH_ALPHA := 0.8       # death flash: starting opacity of the white screen
const FLASH_TIME := 0.35       # sec to fade out
const BLOCK_TILESET := preload("res://levels/block_tileset.tres")
const BLOCK_DRAWER := preload("res://levels/block_drawer.gd")

var levels: Array[Level] = []
@onready var camera: Camera2D = $Camera2D

var _view := -1          # level the camera shows
var _checkpoint := -1    # furthest level reached
var _tween: Tween
var _flash_rect: ColorRect
var _flash_tween: Tween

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
	_merge_level_tiles()

## Merge each level scene's Tiles into one shared runtime TileMapLayer so boundaries
## autotile seamlessly, SurfaceGraph spans continuously, and shared columns don't double up.
func _merge_level_tiles() -> void:
	var merged := get_node_or_null("Tiles") as TileMapLayer
	if merged == null:
		merged = TileMapLayer.new()
		merged.name = "Tiles"
		merged.self_modulate = Color(1, 1, 1, 0)
		merged.position = Vector2(-32, 0)
		merged.scale = Vector2(2, 2)
		merged.tile_set = BLOCK_TILESET
		var blocks := Node2D.new()
		blocks.name = "Blocks"
		blocks.set_script(BLOCK_DRAWER)
		merged.add_child(blocks)
		add_child(merged)
		move_child(merged, 1)
	for lvl in levels:
		var tm := lvl.get_node_or_null("Tiles") as TileMapLayer
		if tm == null: continue
		for cell: Vector2i in tm.get_used_cells():
			var world_pos := tm.to_global(tm.map_to_local(cell))
			var target_cell := merged.local_to_map(merged.to_local(world_pos))
			merged.set_cell(target_cell, tm.get_cell_source_id(cell), tm.get_cell_atlas_coords(cell), tm.get_cell_alternative_tile(cell))
		tm.get_parent().remove_child(tm)
		tm.queue_free()
	var drawer := merged.get_node_or_null("Blocks") as Node2D
	if drawer: drawer.queue_redraw()

func _physics_process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player == null: return
	var i := _level_for(GooBody.box_rect(player.get_node("CollisionBox")), player.global_position)
	if i == -1: return
	if i != _view:
		var first := _view == -1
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

func _move_camera(target: Vector2, instant: bool) -> void:
	if _tween: _tween.kill()
	if instant:
		camera.global_position = target
		camera.reset_smoothing()
		return
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(camera, "global_position", target, CAMERA_SLIDE_TIME)
