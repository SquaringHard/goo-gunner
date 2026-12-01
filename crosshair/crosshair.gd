extends CanvasLayer
## Crosshair sprite that follows the mouse (replaces the OS cursor).
## On a CanvasLayer, so it stays in screen space regardless of the camera.

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _process(_delta: float) -> void:
	sprite.position = get_viewport().get_mouse_position()
