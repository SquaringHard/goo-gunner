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
	Sfx.play(&"robot_die", -4.0, 0.06)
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

func _player() -> Node2D:
	return get_tree().get_first_node_in_group(&"player") as Node2D

## The player is within `max_dist` px with nothing of the level in between.
func _sees(player: Node2D, max_dist: float) -> bool:
	if global_position.distance_to(player.global_position) > max_dist: return false
	var query := PhysicsRayQueryParameters2D.create(global_position, player.global_position, 1, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()
