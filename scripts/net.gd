extends Node
## Tarmoq: host / ulaniş, mahalliy tarmoqda öyin qidiriş, xabarlar.
## Host (peer 1) barça qoidalarni hisoblaydi, boşqalar faqat buyruq yuboradi.

signal peer_joined(id: int)
signal peer_left(id: int)
signal joined_ok
signal join_failed(reason: String)
signal server_lost
signal lobby_received(data: Dictionary)
signal start_received(snap: PackedByteArray, my_tribe: int, names: Dictionary)
signal sync_received(snap: PackedByteArray, events: Array, meta: Dictionary)
signal action_received(peer: int, action: Dictionary)
signal games_changed

const PORT := 47700
const DISC_PORT := 47701
const VERSION := "0.4.2"
const MAGIC := "SOQQ"

var online := false
var is_host := false
var my_name := "Öyinçi"
var peer_names := {}            # host: peer id -> ism
var found := {}                 # ip -> {name, players, state, t}
var host_info := {"name": "", "players": 1, "state": "lobby"}

var _bc: PacketPeerUDP
var _listen: PacketPeerUDP
var _bc_t := 0.0

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): join_failed.emit("Ulanib bölmadi"); leave())
	multiplayer.server_disconnected.connect(func(): leave(); server_lost.emit())

# ------------------------------------------------------------------ host / client

func host_game(name: String) -> int:
	leave()
	my_name = name
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(PORT, 8)
	if err != OK:
		return err
	p.get_host().compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = p
	online = true
	is_host = true
	peer_names = {1: name}
	host_info = {"name": name, "players": 1, "state": "lobby"}
	_bc = PacketPeerUDP.new()
	_bc.set_broadcast_enabled(true)
	_bc.set_dest_address("255.255.255.255", DISC_PORT)
	return OK

func join_game(ip: String, name: String) -> int:
	leave()
	my_name = name
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(ip, PORT)
	if err != OK:
		return err
	p.get_host().compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = p
	online = true
	is_host = false
	return OK

func leave() -> void:
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	is_host = false
	peer_names.clear()
	if _bc:
		_bc.close()
		_bc = null

func my_id() -> int:
	return multiplayer.get_unique_id() if online else 1

func local_ips() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."):
			out.append(a)
	if out.is_empty():
		for a in IP.get_local_addresses():
			if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
				out.append(a)
	return out

# ------------------------------------------------------------------ qidiriş

func start_discovery() -> void:
	stop_discovery()
	_listen = PacketPeerUDP.new()
	if _listen.bind(DISC_PORT) != OK:
		_listen = null
	found.clear()

func stop_discovery() -> void:
	if _listen:
		_listen.close()
		_listen = null

func _process(delta: float) -> void:
	if _bc and is_host:
		_bc_t -= delta
		if _bc_t <= 0:
			_bc_t = 1.0
			host_info["players"] = peer_names.size()
			var msg := JSON.stringify({"m": MAGIC, "v": VERSION, "name": host_info["name"], "players": host_info["players"], "state": host_info["state"]})
			_bc.put_packet(msg.to_utf8_buffer())
	if _listen:
		var changed := false
		while _listen.get_available_packet_count() > 0:
			var pkt := _listen.get_packet()
			var ip := _listen.get_packet_ip()
			var d = JSON.parse_string(pkt.get_string_from_utf8())
			if typeof(d) == TYPE_DICTIONARY and d.get("m", "") == MAGIC:
				d["t"] = Time.get_ticks_msec()
				d["ip"] = ip
				found[ip] = d
				changed = true
		var now := Time.get_ticks_msec()
		for ip in found.keys():
			if now - found[ip]["t"] > 4000:
				found.erase(ip)
				changed = true
		if changed:
			games_changed.emit()

# ------------------------------------------------------------------ hodisalar

func _on_peer_connected(id: int) -> void:
	pass

func _on_peer_disconnected(id: int) -> void:
	if is_host:
		peer_names.erase(id)
		peer_left.emit(id)

func _on_connected() -> void:
	hello.rpc_id(1, my_name, VERSION)

# ------------------------------------------------------------------ RPC

@rpc("any_peer", "reliable")
func hello(name: String, ver: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if ver != VERSION:
		rejected.rpc_id(id, "Versiya mos emas: host %s, sizda %s" % [VERSION, ver])
		return
	var nm := name.strip_edges()
	if nm == "":
		nm = "Öyinçi %d" % (peer_names.size() + 1)
	peer_names[id] = nm
	welcome.rpc_id(id)
	peer_joined.emit(id)

@rpc("authority", "reliable")
func welcome() -> void:
	joined_ok.emit()

@rpc("authority", "reliable")
func rejected(reason: String) -> void:
	join_failed.emit(reason)
	leave()

@rpc("authority", "reliable")
func lobby(data: Dictionary) -> void:
	lobby_received.emit(data)

@rpc("any_peer", "reliable")
func act(action: Dictionary) -> void:
	if is_host:
		action_received.emit(multiplayer.get_remote_sender_id(), action)

@rpc("authority", "reliable")
func start(snap: PackedByteArray, my_tribe: int, names: Dictionary) -> void:
	start_received.emit(snap, my_tribe, names)

@rpc("authority", "reliable")
func sync(snap: PackedByteArray, events: Array, meta: Dictionary) -> void:
	sync_received.emit(snap, events, meta)

## Host: hammaga yuboriş
func send_lobby(data: Dictionary) -> void:
	if is_host and online:
		lobby.rpc(data)

func send_sync(snap: PackedByteArray, events: Array, meta: Dictionary) -> void:
	if is_host and online and peer_names.size() > 1:
		sync.rpc(snap, events, meta)
