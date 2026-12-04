@tool
class_name Robot
extends GooBody
## What all robots share.
## Alive: touching its Hitbox kills the player (while the Hitbox is monitoring).
## Shot by goo: dead -> harmless, glued, solid for the player, grabbable;
## falls normally when dropped. Snaps onto the surface under its feet in the editor.
## Needs children Sprite2D and Hitbox (Area2D, area_entered -> _on_hitbox_area_entered).

var dead := false

@onready var sprite: Sprite2D = $Sprite2D
@onready var hitbox: Area2D = $Hitbox

func goo_hit(direction: Vector2) -> void:
	_die()
	super(direction)

## Dies (once): harmless from now on. React in _on_die().
func _die() -> void:
	if dead: return
	dead = true
	hitbox.set_deferred("monitoring", false)
	set_solid(true)   # dead robots are solid (for the player and other solid bodies)
	Sfx.play(&"robot_die")
	_on_die()

## Hook: just died (e.g. show the dead texture).
func _on_die() -> void:
	pass

func _on_hitbox_area_entered(area: Area2D) -> void:
	if dead: return
	var target := area.get_parent()
	if target.has_method("die"): target.die()

func _snaps_in_editor() -> bool:
	return true

## Only dead robots can be picked up.
func can_be_grabbed() -> bool:
	return dead

func reset() -> void:
	super()
	dead = false
	hitbox.set_deferred("monitoring", true)

var _ray: PhysicsRayQueryParameters2D

## The living player within `max_dist` px (walls don't matter), or null.
func _target(max_dist: float) -> Node2D:
	var player := _player()
	if player == null or player.get("dead"): return null
	if global_position.distance_to(player.global_position) > max_dist: return null
	return player

## Nothing of the level between us and `player`.
func _sees(player: Node2D) -> bool:
	if _ray == null: _ray = PhysicsRayQueryParameters2D.create(Vector2.ZERO, Vector2.ZERO, 1, [get_rid()])
	_ray.from = global_position
	_ray.to = player.global_position
	return get_world_2d().direct_space_state.intersect_ray(_ray).is_empty()
