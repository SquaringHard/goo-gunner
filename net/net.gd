extends Node
## Online 2-player race: connection (autoload "Net"). One player hosts, the other joins
## by IP. Only small messages go over the network; each player runs their own world.

signal connected                 # both players are in
signal disconnected(reason: String)

const PORT := 7777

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
	multiplayer.multiplayer_peer = peer
	return ""

## Disconnect (back to offline).
func leave() -> void:
	multiplayer.multiplayer_peer = null

func is_online() -> bool:
	return multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer

func _drop(reason: String) -> void:
	leave.call_deferred()   # not inside the peer's own signal (crashes Godot)
	disconnected.emit(reason)
