extends CanvasLayer
## HUD (GDD): pause button top-left, run timer top-right. Also the pause overlay
## (Esc or the button) and the win screen.
## Online race: 3-2-1 countdown at the start (game frozen, timer starts at GO), no pause.
## Keeps running while the game is paused.

@onready var pause_button: TextureButton = $PauseButton
@onready var timer_label: Label = $TimerLabel
@onready var paused_overlay: Control = $PausedOverlay
@onready var win_overlay: Control = $WinOverlay
@onready var win_label: Label = $WinOverlay/Label
@onready var countdown_label: Label = $Countdown
@onready var notice_label: Label = $Notice

const COUNTDOWN := 3.0   # sec
const GO_SHOWN := 0.6    # sec "GO!" stays up
const NOTICE_TIME := 3.0 # sec a notice (e.g. "Opponent left") stays up

## Seconds played this run (not counting pause).
var time := 0.0
var won := false
var _countdown := -INF   # sec left of the start countdown (online race)
var _online := false     # this run is an online race (stays true if the opponent leaves)
var _notice_left := 0.0

func _ready() -> void:
	add_to_group(&"hud")
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_button.pressed.connect(toggle_pause)
	paused_overlay.visible = false
	win_overlay.visible = false
	countdown_label.visible = false
	notice_label.visible = false
	_online = Net.racing
	if _online:
		Net.opponent_finished.connect(_on_opponent_finished)
		Net.disconnected.connect(_on_disconnected)
		pause_button.visible = false
		_countdown = COUNTDOWN
		get_tree().paused = true

func _process(delta: float) -> void:
	_update_countdown(delta)
	_notice_left -= delta
	notice_label.visible = _notice_left > 0.0
	if not get_tree().paused: time += delta
	timer_label.text = format_time(time)

func _update_countdown(delta: float) -> void:
	if _countdown <= -GO_SHOWN: return
	var was_running := _countdown > 0.0
	_countdown -= delta
	countdown_label.visible = _countdown > -GO_SHOWN
	countdown_label.text = str(ceili(_countdown)) if _countdown > 0.0 else "GO!"
	if was_running and _countdown <= 0.0: get_tree().paused = false

func _unhandled_input(event: InputEvent) -> void:
	if won:
		if event.is_action_pressed("restart"):
			get_tree().paused = false
			if _online:
				Net.leave()
				get_tree().change_scene_to_file(Net.MENU_SCENE)
			else: get_tree().reload_current_scene()
		return
	if event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		_toggle_invincible()

## Cheat (F1): player can't die.
func _toggle_invincible() -> void:
	var player := get_tree().get_first_node_in_group(&"player")
	if player == null: return
	player.invincible = not player.invincible
	_notice("Invincible: " + ("ON" if player.invincible else "OFF"))

func _notice(text: String) -> void:
	notice_label.text = text
	_notice_left = NOTICE_TIME

func toggle_pause() -> void:
	if won or Net.racing: return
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
	win_overlay.visible = true
	if _online:
		Net.finish(time)
		_show_race_result()
	else: win_label.text = "You escaped!\n\nTime: %s\n\nPress R to play again" % format_time(time)

## Online race result: first to finish wins (each player's own timer, started together).
func _show_race_result() -> void:
	var opp := Net.opponent_time
	var first := opp < 0.0 or time <= opp
	var opp_text := format_time(opp) if opp >= 0.0 else ("left the race" if Net.opponent_left else "still racing...")
	win_label.text = "%s\n\nYou: %s\nOpponent: %s\n\nPress R to go back" % ["You win!" if first else "You lose!", format_time(time), opp_text]

func _on_opponent_finished() -> void:
	if won: _show_race_result()

## Opponent gone mid-race: say so; keep playing alone.
func _on_disconnected(reason: String) -> void:
	_notice(reason)
	if won: _show_race_result()

func is_mouse_on_ui() -> bool:
	return pause_button.visible and pause_button.get_global_rect().has_point(pause_button.get_global_mouse_position())

static func format_time(t: float) -> String:
	var minutes := int(t) / 60
	return "%02d:%05.2f" % [minutes, t - minutes * 60]
