@tool
class_name Level
extends Node2D
## One level (room) of the world. The node's position is the level's top-left corner.
## Children: a Marker2D named "Spawn" (the checkpoint: where the player respawns) and
## the level's entities (robots, boxes, ...). Blocks are painted in the shared world
## tilemap. The bounds are outlined in the editor.
## Layout: levels are joined by 3 shared columns (c1 c2 c3, each with a 3-block gap).
## The bounds are exactly the camera view: the last 2 shared columns before the level,
## its inside, and the first 2 shared columns after it. So the next level starts
## 29 blocks to the right (they overlap on c2).

const BLOCK := 32.0

## Level size in blocks (the view: 960x540 px = 30x17 blocks, 2 px cut off).
@export var size_blocks := Vector2i(30, 17):
	set(v):
		size_blocks = v
		queue_redraw()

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
