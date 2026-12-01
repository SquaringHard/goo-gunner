@tool
class_name Level
extends Node2D
## One level (room) of the world. The node's position is the level's top-left corner.
## Children: a Marker2D named "Spawn" (the checkpoint: where the player respawns) and
## the level's entities (robots, boxes, ...). Blocks are painted in the shared world
## tilemap. The bounds are outlined in the editor.

const BLOCK := 32.0

## Level size in blocks.
@export var size_blocks := Vector2i(32, 19):
	set(v):
		size_blocks = v
		queue_redraw()

func bounds() -> Rect2:
	return Rect2(global_position, Vector2(size_blocks) * BLOCK)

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
