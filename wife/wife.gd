@tool
extends GooBody
## Jerkin's wife (finale). Stands where placed (falls under gravity); the player can
## grab and carry her like a dead robot. Carrying her into a WinZone wins the game.
## Not affected by goo shots (not on the entity layer).

const GROUP := &"wife"

func _ready() -> void:
	super()
	if Engine.is_editor_hint(): return
	add_to_group(GROUP)
