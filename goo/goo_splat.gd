class_name GooSplat
extends Area2D
## A sticky goo patch covering one face of a block.
## Centered on the block; rotated so the sprite's top edge is the gooed face
## (floor hit = no rotation, wall = 90°, ceiling = 180°).

const LAYER := 32                      # physics layer 6 "goo"
const GROUP := &"goo_splat"
const BLOCK := 32.0
const LIFETIME := 8.0                  # sec before the goo patch despawns
const FADE_TIME := 1.0                 # sec fade-out at the end of LIFETIME
## One is picked at random per splat. Drawn with its top row on the gooed face,
## centered on the block, cropped to its visible pixels. The sprite is wider than a
## block; on a side where the neighbouring block (along the face) is air, it's
## clipped at the block's edge instead of hanging over.
const TEXTURES: Array[Texture2D] = [
	preload("res://goo/goo1.png"),
	preload("res://goo/goo2.png"),
	preload("res://goo/goo3.png"),
]

## Outward normal of the gooed face, snapped to an axis.
var normal := Vector2.UP
var _despawn_tween: Tween

static var _scene: PackedScene
static var _used_rects := {}   # Texture2D -> Rect2i of visible pixels

func _ready() -> void:
	add_to_group(GROUP)
	refresh()

## Start (or restart) the despawn timer for this goo patch.
func refresh() -> void:
	if _despawn_tween: _despawn_tween.kill()
	modulate.a = 1.0
	_despawn_tween = create_tween()
	_despawn_tween.tween_interval(maxf(LIFETIME - FADE_TIME, 0.0))
	_despawn_tween.tween_property(self, "modulate:a", 0.0, FADE_TIME).set_ease(Tween.EASE_IN)
	_despawn_tween.tween_callback(queue_free)

## Goo the face of the block at `point` hit by a shot travelling along `shot_dir`.
## Returns the new splat, or null if that face is already gooed.
static func spawn(parent: Node, surface: Object, point: Vector2, surface_normal: Vector2, shot_dir: Vector2) -> GooSplat:
	var n := GooBody.snap_axis(surface_normal)
	var center: Vector2
	var clip_left := false    # in the splat's own frame (+x = along the face)
	var clip_right := false
	if surface is TileMapLayer:
		var tm := surface as TileMapLayer
		var cell := tm.local_to_map(tm.to_local(point + shot_dir * 2.0))
		if tm.get_cell_source_id(cell) == -1:
			cell = tm.local_to_map(tm.to_local(point - n * 2.0))
		# The physics normal is unreliable on seams between tiles, so pick the
		# exposed face (empty neighbour) whose edge is closest to the hit point.
		n = _exposed_face(tm, cell, point, shot_dir, n)
		center = tm.to_global(tm.map_to_local(cell))  # snap to the grid
		var along := Vector2i(roundi(-n.y), roundi(n.x))  # splat's +x, in cells
		clip_left = tm.get_cell_source_id(cell - along) == -1
		clip_right = tm.get_cell_source_id(cell + along) == -1
	else:
		center = point - n * BLOCK * 0.5

	for existing: GooSplat in parent.get_tree().get_nodes_in_group(GROUP):
		if existing.normal == n and existing.global_position.distance_to(center) < 1.0:
			existing.refresh()
			return null

	if _scene == null: _scene = load("res://goo/goo_splat.tscn")
	var splat: GooSplat = _scene.instantiate()
	splat.normal = n
	splat.position = center
	splat.rotation = n.angle() + PI / 2.0
	parent.add_child(splat)
	splat._set_look(TEXTURES.pick_random(), clip_left, clip_right)
	return splat

func _set_look(tex: Texture2D, clip_left: bool, clip_right: bool) -> void:
	var sprite := $Sprite2D as Sprite2D
	if not _used_rects.has(tex): _used_rects[tex] = tex.get_image().get_used_rect()
	var used: Rect2i = _used_rects[tex]
	sprite.texture = tex
	sprite.centered = false
	sprite.region_enabled = true
	# Texture x of the block's center and edges.
	var mid := float(used.position.x + used.size.x / 2)   # whole pixel, keeps clips crisp
	var half := BLOCK * 0.5 / sprite.scale.x
	var x0 := float(used.position.x)
	var x1 := float(used.end.x)
	if clip_left: x0 = maxf(x0, mid - half)
	if clip_right: x1 = minf(x1, mid + half)
	sprite.region_rect = Rect2(x0, used.position.y, x1 - x0, used.size.y)
	sprite.position = Vector2((x0 - mid) * sprite.scale.x, -BLOCK * 0.5)

## Returns the goo splat `body` is touching (shape grown by `grow` px), or null.
## If several are touched, returns the one closest to the shape's center.
static func find_touching(body: CollisionObject2D, shape_node: CollisionShape2D, grow := 0.5) -> GooSplat:
	var rect := shape_node.shape as RectangleShape2D
	if rect == null: return null
	var probe := RectangleShape2D.new()
	probe.size = rect.size + Vector2(grow, grow) * 2.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = probe
	query.transform = shape_node.global_transform
	query.collision_mask = LAYER
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hits := body.get_world_2d().direct_space_state.intersect_shape(query, 8)
	var best: GooSplat = null
	var best_dist := INF
	for hit in hits:
		var splat := hit.collider as GooSplat
		if splat == null: continue
		var d := splat.global_position.distance_squared_to(shape_node.global_position)
		if d < best_dist:
			best = splat
			best_dist = d
	return best

static func _exposed_face(tm: TileMapLayer, cell: Vector2i, point: Vector2, shot_dir: Vector2, fallback: Vector2) -> Vector2:
	var center := tm.to_global(tm.map_to_local(cell))
	var best := fallback
	var best_score := INF
	for face: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		if tm.get_cell_source_id(cell + Vector2i(face)) != -1:
			continue  # covered by another tile, can't be hit
		if face.dot(shot_dir) >= 0.0:
			continue  # shot can't hit a face pointing away from it
		var dist_to_face := absf((point - center).dot(face) - BLOCK * 0.5)
		if dist_to_face < best_score:
			best_score = dist_to_face
			best = face
	return best
