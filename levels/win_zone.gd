extends Area2D
## Escape point (finale). The player entering it while carrying the wife wins the game.

func _physics_process(_delta: float) -> void:
	# Checked every frame (not on enter): the player may pick her up while already inside.
	for body in get_overlapping_bodies(): _check(body)

func _check(body: Node) -> void:
	if not body.is_in_group(&"player"): return
	var carried = body.get("carried")
	if carried and carried.is_in_group(&"wife"):
		var hud := get_tree().get_first_node_in_group(&"hud")
		if hud: hud.show_win()
