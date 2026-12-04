extends Node
## Online 2-player race: connection (autoload "Net"). One player hosts, the other joins
## by IP. Only small messages go over the network; each player runs their own world.

signal connected                 # both players are in
signal disconnected(reason: String)
signal opponent_finished          # opponent_time is now set

const PORT := 7777
const JOIN_TIMEOUT := 5000   # ms, give up joining when nobody answers
const GAME_SCENE := "res://levels/main.tscn"
const MENU_SCENE := "res://ui/menu.tscn"

const GHOST_SEND_TIME := 0.05   # sec between our player's state updates to the opponent
const GHOST_ALPHA := 0.5
const GHOST_SMOOTH := 15.0      # how fast the ghost catches up to the latest update
const GHOST_SNAP := 200.0       # px, farther than this: jump there (e.g. respawn)

## In an online race (set for both players when the host starts it).
var racing := false

## The opponent's finish time this race (sec), or -1 while they're still racing.
var opponent_time := -1.0
## The opponent disconnected during this race.
var opponent_left := false

var _send_left := 0.0
## The opponent, drawn in our world (no collision); created on the first update.
var _ghost: Sprite2D
var _ghost_target := Vector2.ZERO

func _ready() -> void:
	multiplayer.peer_connected.connect(func(_id: int) -> void: connected.emit())
	multiplayer.peer_disconnected.connect(func(_id: int) -> void: _drop("Opponent left"))
	multiplayer.connection_failed.connect(func() -> void: _drop("Couldn't connect"))
	multiplayer.server_disconnected.connect(func() -> void: _drop("Host left"))

## Start hosting. Returns an error message, or "" on success.
func host() -> String:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, 1) != OK: return "Couldn't host on port %d" % PORT
	multiplayer.multiplayer_peer = peer
	return ""

## Start joining `ip`. Returns an error message, or "" if the attempt started.
func join(ip: String) -> String:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, PORT) != OK: return "Couldn't join %s" % ip
	peer.get_peer(1).set_timeout(0, JOIN_TIMEOUT, JOIN_TIMEOUT)
	multiplayer.multiplayer_peer = peer
	return ""

func _process(delta: float) -> void:
	if not racing or not is_online(): return
	if is_instance_valid(_ghost):
		var to := _ghost_target
		_ghost.global_position = to if _ghost.global_position.distance_to(to) > GHOST_SNAP else _ghost.global_position.lerp(to, minf(1.0, delta * GHOST_SMOOTH))
	_send_left -= delta
	if _send_left > 0.0: return
	_send_left = GHOST_SEND_TIME
	var player := get_tree().get_first_node_in_group(&"player")
	if player == null: return
	var sprite: Sprite2D = player.sprite
	_ghost_state.rpc(sprite.global_position, sprite.frame, sprite.flip_h, sprite.visible)

## The opponent's player sprite this moment.
@rpc("any_peer", "unreliable_ordered")
func _ghost_state(pos: Vector2, frame: int, flip: bool, shown: bool) -> void:
	if not racing: return
	if not is_instance_valid(_ghost) and not _make_ghost(pos): return
	_ghost_target = pos
	_ghost.frame = frame
	_ghost.flip_h = flip
	_ghost.visible = shown

## A see-through copy of our player's sprite, drawn just behind our player.
func _make_ghost(pos: Vector2) -> bool:
	var player := get_tree().get_first_node_in_group(&"player")
	if player == null: return false
	var mine: Sprite2D = player.sprite
	_ghost = Sprite2D.new()
	_ghost.texture = mine.texture
	_ghost.hframes = mine.hframes
	_ghost.texture_filter = mine.texture_filter
	_ghost.scale = mine.scale
	_ghost.modulate.a = GHOST_ALPHA
	var scene := player.get_parent()
	scene.add_child(_ghost)
	scene.move_child(_ghost, player.get_index())
	_ghost.global_position = pos
	return true

## Host only: start the race for both players.
func start_race() -> void:
	_start_race.rpc()

@rpc("authority", "call_local", "reliable")
func _start_race() -> void:
	racing = true
	opponent_time = -1.0
	opponent_left = false
	get_tree().change_scene_to_file(GAME_SCENE)

## We reached the end in `time` sec: tell the opponent.
func finish(time: float) -> void:
	if is_online(): _finished.rpc(time)

@rpc("any_peer", "reliable")
func _finished(time: float) -> void:
	opponent_time = time
	opponent_finished.emit()

## Disconnect (back to offline).
func leave() -> void:
	racing = false
	multiplayer.multiplayer_peer = null

func is_online() -> bool:
	return multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer

func _drop(reason: String) -> void:
	if racing: opponent_left = true
	if is_instance_valid(_ghost): _ghost.queue_free()
	leave.call_deferred()   # not inside the peer's own signal (crashes Godot)
	disconnected.emit(reason)
