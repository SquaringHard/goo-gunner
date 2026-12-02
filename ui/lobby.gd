extends Control
## Multiplayer lobby: host, or join the host's IP.

const MENU_SCENE := "res://ui/menu.tscn"

@onready var ip_edit: LineEdit = $Box/IP
@onready var status: Label = $Box/Status

func _ready() -> void:
	$Box/Host.pressed.connect(_on_host)
	$Box/Join.pressed.connect(_on_join)
	$Box/Back.pressed.connect(_on_back)
	Net.connected.connect(func() -> void: _set_status("Connected!"))
	Net.disconnected.connect(_on_disconnected)

func _on_host() -> void:
	var err := Net.host()
	_set_status(err if err else "Hosting. Waiting for opponent...")
	_lock(err == "")

func _on_join() -> void:
	var err := Net.join(ip_edit.text.strip_edges())
	_set_status(err if err else "Joining...")
	_lock(err == "")

func _on_back() -> void:
	Net.leave()
	get_tree().change_scene_to_file(MENU_SCENE)

func _on_disconnected(reason: String) -> void:
	_set_status(reason)
	_lock(false)

## While hosting/joining, Host/Join can't be pressed again.
func _lock(on: bool) -> void:
	$Box/Host.disabled = on
	$Box/Join.disabled = on
	ip_edit.editable = not on

func _set_status(text: String) -> void:
	status.text = text
