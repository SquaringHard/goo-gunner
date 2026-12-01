extends Area2D
## Escape point (finale). The player entering it while carrying the wife wins the game.

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _physics_process(_delta: float) -> void:
	# Also catch the case where the player is already inside and picks her up there.
	for body in get_overlapping_bodies():
		_on_body_entered(body)

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group(&"player"):
		return
	var carried = body.get("carried")
	if carried and carried.is_in_group(&"wife"):
		var hud := get_tree().get_first_node_in_group(&"hud")
		if hud:
			hud.show_win()
