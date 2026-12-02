@tool
extends Node2D
## Draws the parent TileMapLayer's blocks from 4 quarters each (quarter-tile autotiling).
##
## `quarters` holds 4 quarter images left to right, all drawn as a TOP-LEFT quarter:
##   0 out-corner, 1 side (border on top), 2 in-corner, 3 fill.
## Each quarter of a block looks at the 3 neighbours on its corner (beside, above/below,
## diagonal), picks a type, and is mirrored/turned to face the right way.
## `background` (one full block) is drawn under every block first; the quarters are
## the front decoration on top.
## The parent's own tiles are hidden (self_modulate), they're only used for collision.

@export var background: Texture2D = preload("res://levels/block_bg.png"):
	set(v):
		background = v
		queue_redraw()
@export var quarters: Texture2D = preload("res://levels/blocks.png"):
	set(v):
		quarters = v
		queue_redraw()

enum { OUT_CORNER, SIDE, IN_CORNER, FILL }

var _cells_hash := 0

func _ready() -> void:
	queue_redraw()

## In the editor, redraw whenever the painted cells change. (The tilemap's `changed`
## signal isn't enough: erasing cells doesn't emit it.)
func _process(_delta: float) -> void:
	if not Engine.is_editor_hint(): return
	var tm := get_parent() as TileMapLayer
	if tm == null: return
	var h := tm.get_used_cells().hash()
	if h == _cells_hash: return
	_cells_hash = h
	queue_redraw()

func _draw() -> void:
	var tm := get_parent() as TileMapLayer
	if tm == null or tm.tile_set == null or quarters == null:
		return
	var size := Vector2(tm.tile_set.tile_size)
	var q := size * 0.5   # quarter size
	if background:
		for cell: Vector2i in tm.get_used_cells():
			draw_texture_rect(background, Rect2(tm.map_to_local(cell) - q, size), false)
	for cell: Vector2i in tm.get_used_cells():
		var center := tm.map_to_local(cell)
		for sy: int in [-1, 1]:
			for sx: int in [-1, 1]:
				var h := _solid(tm, cell + Vector2i(sx, 0))
				var v := _solid(tm, cell + Vector2i(0, sy))
				var d := _solid(tm, cell + Vector2i(sx, sy))
				var kind := FILL
				var transpose := false
				if not h and not v:
					kind = OUT_CORNER
				elif h and not v:
					kind = SIDE                    # border along the top/bottom
				elif v and not h:
					kind = SIDE                    # border along the left/right
					transpose = true
				elif not d:
					kind = IN_CORNER
				# Map image (u, v) with (0, 0) at the block's outer corner onto this quarter.
				var origin := center + Vector2(sx * q.x, sy * q.y)
				var ax := Vector2(-sx, 0)
				var ay := Vector2(0, -sy)
				if transpose:
					ax = Vector2(0, -sy)
					ay = Vector2(-sx, 0)
				draw_set_transform_matrix(Transform2D(ax, ay, origin))
				draw_texture_rect_region(quarters, Rect2(Vector2.ZERO, q), Rect2(Vector2(kind * q.x, 0), q))
	draw_set_transform_matrix(Transform2D.IDENTITY)

static func _solid(tm: TileMapLayer, cell: Vector2i) -> bool:
	return tm.get_cell_source_id(cell) != -1
