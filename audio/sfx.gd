class_name Sfx
extends RefCounted
## Lightweight static SFX player (no autoload required; works in main.tscn and
## standalone level scenes alike).

const SOUNDS := {
	&"goo_shot": preload("res://audio/goo_shot.wav"),
	&"goo_stick": preload("res://audio/goo_stick.wav"),
	&"jump": preload("res://audio/jump.wav"),
	&"footstep": preload("res://audio/footstep.wav"),
	&"bounce": preload("res://audio/bounce.wav"),
	&"grab": preload("res://audio/grab.wav"),
	&"drop": preload("res://audio/drop.wav"),
	&"button": preload("res://audio/button.wav"),
	&"door_open": preload("res://audio/door_open.wav"),
	&"robot_wake": preload("res://audio/robot_wake.wav"),
	&"robot_die": preload("res://audio/robot_die.wav"),
	&"rocket_fire": preload("res://audio/rocket_fire.wav"),
	&"explosion": preload("res://audio/explosion.wav"),
	&"player_death": preload("res://audio/player_death.wav"),
	&"window_break": preload("res://audio/window_break.wav"),
	&"win": preload("res://audio/win.wav"),
}

const MIN_GAP_MS := 40

static var _last_played: Dictionary = {}

## Play a sound effect by name with optional volume adjustment (dB) and pitch jitter.
static func play(id: StringName, volume_db := -4.0, pitch_jitter := 0.06) -> void:
	if Engine.is_editor_hint(): return
	var stream: AudioStream = SOUNDS.get(id)
	if stream == null: return
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(id, -MIN_GAP_MS)) < MIN_GAP_MS: return
	_last_played[id] = now

	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null: return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.finished.connect(player.queue_free)
	tree.root.add_child(player)
	player.play()
