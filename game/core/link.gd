class_name Link
extends Node
## Direct connection of two computers. Only plain data travels: the starting
## board once and then small commands; both sides run the same rules.

signal joined
signal lost(why: String)
signal got(message: Dictionary)

const PORT := 47350
const VERSION := 4
const PATIENCE := 10.0
var hosting := false
var live := false
var closed := false
var peer := ENetMultiplayerPeer.new()

func _ready() -> void:
	multiplayer.peer_connected.connect(func(_id): send({"t": "hello", "v": VERSION}))
	multiplayer.peer_disconnected.connect(func(_id): fail("Soupeř se odpojil."))
	multiplayer.connection_failed.connect(func(): fail("Na téhle adrese nikdo nečeká."))
	multiplayer.server_disconnected.connect(func(): fail("Soupeř se odpojil."))

func host() -> bool:
	hosting = true
	if peer.create_server(PORT, 1) != OK: return false
	multiplayer.multiplayer_peer = peer
	return true

func join(address: String) -> bool:
	if peer.create_client(address, PORT) != OK: return false
	multiplayer.multiplayer_peer = peer
	get_tree().create_timer(PATIENCE).timeout.connect(func():
		if not live: fail("Na téhle adrese nikdo nečeká."))
	return true

func send(message: Dictionary) -> void:
	if not closed and not multiplayer.get_peers().is_empty(): take.rpc(message)

@rpc("any_peer", "call_remote", "reliable")
func take(message: Dictionary) -> void:
	if closed or not message.get("t") is String: return
	if message.t == "hello":
		if not message.get("v") is int or message.v != VERSION:
			fail("Soupeř má jinou verzi hry.")
		elif not live:
			live = true
			joined.emit()
	elif live:
		got.emit(message)

func fail(why: String) -> void:
	if closed: return
	close()
	lost.emit(why)

func close() -> void:
	if closed: return
	closed = true
	live = false
	peer.close()
	multiplayer.multiplayer_peer = null

func _exit_tree() -> void: close()

## Addresses a friend on the same network can type in.
static func addresses() -> Array:
	var result := []
	for address in IP.get_local_addresses():
		if address.begins_with("192.168.") or address.begins_with("10.") or (address.begins_with("172.") and int(address.get_slice(".", 1)) in range(16, 32)):
			result.append(address)
	return result
