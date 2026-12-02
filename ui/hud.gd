extends CanvasLayer
## HUD (GDD): pause button top-left, run timer top-right. Also the pause overlay
## (Esc or the button) and the win screen.
## Keeps running while the game is paused.

@onready var pause_button: TextureButton = $PauseButton
@onready var timer_label: Label = $TimerLabel
@onready var paused_overlay: Control = $PausedOverlay
@onready var win_overlay: Control = $WinOverlay
@onready var win_label: Label = $WinOverlay/Label

## Seconds played this run (not counting pause).
var time := 0.0
var won := false

func _ready() -> void:
	add_to_group(&"hud")
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_button.pressed.connect(toggle_pause)
	paused_overlay.visible = false
	win_overlay.visible = false

func _process(delta: float) -> void:
	if not get_tree().paused: time += delta
	timer_label.text = format_time(time)

func _unhandled_input(event: InputEvent) -> void:
	if won:
		if event.is_action_pressed("restart"):
			get_tree().paused = false
			get_tree().reload_current_scene()
		return
	if event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()

func toggle_pause() -> void:
	if won: return
	get_tree().paused = not get_tree().paused
	paused_overlay.visible = get_tree().paused

## Stop the run and show the win screen.
func show_win() -> void:
	if won: return
	won = true
	Sfx.play(&"win", -2.0, 0.0)
	get_tree().paused = true
	paused_overlay.visible = false
	pause_button.visible = false
	win_label.text = "You escaped!\n\nTime: %s\n\nPress R to play again" % format_time(time)
	win_overlay.visible = true

func is_mouse_on_ui() -> bool:
	return pause_button.visible and pause_button.get_global_rect().has_point(pause_button.get_global_mouse_position())

static func format_time(t: float) -> String:
	var minutes := int(t) / 60
	return "%02d:%05.2f" % [minutes, t - minutes * 60]
