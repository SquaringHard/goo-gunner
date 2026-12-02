extends Control
## Main menu. Start: straight into the level. Multiplayer: not implemented yet.

const GAME_SCENE := "res://levels/main.tscn"

func _ready() -> void:
	$Buttons/Start.pressed.connect(_on_start)
	$Buttons/Multiplayer.pressed.connect(_on_multiplayer)
	$Buttons/Start.grab_focus()

func _on_start() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)

func _on_multiplayer() -> void:
	pass   # TODO
