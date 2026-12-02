@tool
class_name Level
extends Node2D
## One level (room) of the world. The node's position is the level's top-left corner.
## Children: a TileMapLayer named "Tiles", a Marker2D named "Spawn" (the checkpoint:
## where the player respawns), and the level's entities (robots, boxes, ...).
## Can be instanced inside main.tscn OR run directly (F6) as a standalone test scene.
## Layout: levels are joined by 3 shared columns (c1 c2 c3, each with a 3-block gap).
## The bounds are exactly the camera view: the last 2 shared columns before the level,
## its inside, and the first 2 shared columns after it. So the next level starts
## 29 blocks to the right (they overlap on c2).

const BLOCK := 32.0
const BG_COLOR := Color(0.53, 0.75, 0.92, 1.0)
const FLASH_ALPHA := 0.8
const FLASH_TIME := 0.35

const PLAYER_SCENE := preload("res://player/player.tscn")
const CROSSHAIR_SCENE := preload("res://crosshair/crosshair.tscn")
const HUD_SCENE := preload("res://ui/hud.tscn")

## Level size in blocks (the view: 960x540 px = 30x17 blocks, 2 px cut off).
@export var size_blocks := Vector2i(30, 17):
	set(v):
		size_blocks = v
		queue_redraw()

var _flash_rect: ColorRect
var _flash_tween: Tween

func _ready() -> void:
	if Engine.is_editor_hint(): return
	if get_tree().current_scene == self:
		_setup_standalone()

## When running a single level scene directly (F6), spawn background, camera, player,
## crosshair, HUD, and flash overlay so it plays identically to main.tscn.
func _setup_standalone() -> void:
	add_to_group(&"world")

	var bg := ColorRect.new()
	bg.color = BG_COLOR
	bg.z_index = -100
	var bg_rect := bounds().grow(128.0)
	bg.position = bg_rect.position - global_position
	bg.size = bg_rect.size
	add_child(bg)
	move_child(bg, 0)

	var cam := Camera2D.new()
	cam.position = bounds().get_center() - global_position
	add_child(cam)

	var player := PLAYER_SCENE.instantiate() as Node2D
	player.position = spawn_point() - global_position
	add_child(player)

	add_child(CROSSHAIR_SCENE.instantiate())
	add_child(HUD_SCENE.instantiate())

	var layer := CanvasLayer.new()
	layer.layer = 90
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_flash_rect)
	add_child(layer)

## Brief white screen flash (standalone mode; world.gd handles this in main.tscn).
func flash() -> void:
	if _flash_rect == null: return
	if _flash_tween: _flash_tween.kill()
	_flash_rect.color.a = FLASH_ALPHA
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash_rect, "color:a", 0.0, FLASH_TIME)

## Called by the player on respawn in standalone mode.
func reset_checkpoint_level() -> void:
	reset()

func bounds() -> Rect2:
	return Rect2(global_position, Vector2(size_blocks) * BLOCK)

## Touching this switches the camera to us from the previous level: our bounds minus
## the first column (the shared c2), i.e. from c3 on.
func entry_rect() -> Rect2:
	return bounds().grow_individual(-BLOCK, 0.0, 0.0, 0.0)

func spawn_point() -> Vector2:
	var spawn := get_node_or_null("Spawn") as Node2D
	return spawn.global_position if spawn else bounds().get_center()

## Back to a clean state: this level's entities return to their start, its goo is cleared.
func reset() -> void:
	var rect := bounds()
	for splat: Node2D in get_tree().get_nodes_in_group(GooSplat.GROUP):
		if rect.has_point(splat.global_position):
			splat.queue_free()
	for body: Node in get_tree().get_nodes_in_group(GooBody.RESET_GROUP):
		if is_ancestor_of(body):
			body.reset()

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(Rect2(Vector2.ZERO, Vector2(size_blocks) * BLOCK), Color(1, 0.8, 0.2), false, 2.0)
