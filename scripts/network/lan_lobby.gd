class_name LanLobby
extends Node

signal rooms_changed(rooms: Array)
signal lobby_changed(state: Dictionary)
signal connection_message(text: String)
signal match_started(config: Dictionary, local_role: String)

const GAME_PORT := 8910
const DISCOVERY_PORT := 8911
const ANNOUNCE_INTERVAL := 0.8
const ROOM_TIMEOUT := 2.8
const PROTOCOL_ID := "defence_hero_reborn_lan_v1"
const COMPETITIVE_RULES := {
	"initial_supply": 1000,
	"initial_supply_cap": 1000,
	"initial_population_limit": 25,
	"initial_gold": 0,
	"initial_gems": 0,
	"initial_buffs": [],
	"inherit_meta_upgrades": false,
	"cross_hero_cards": false,
	"hero_content_policy": "selected_hero_only",
	"hero_stat_policy": "original_like_per_hero",
	"unit_stat_policy": "original_like_per_unit",
	"normalize_hero_or_unit_stats": false,
	"fixed_factions": {"slot1": "alliance", "slot2": "undead"},
	"mirrored_structures": {
		"castle": {"hp": 200000.0, "shield": 50000.0, "armor": 0.0, "magic_resistance": 0.0},
		"tower": {"hp": 200000.0, "shield": 50000.0, "armor": 0.0, "magic_resistance": 0.0, "damage": 190.0, "range": 275.0, "interval": 2.0, "projectile": "mortar_shell", "splash_radius": 110.0, "splash_ratio": 0.65},
		"barracks": {"hp": 500.0, "shield": 0.0, "armor": 0.0, "magic_resistance": 0.0, "respawn_seconds": 60.0}
	}
}

var player_name := "Player"
var room_name := "LAN Room"
var local_hero_id := "dark_paladin"
var local_ready := false
var local_role := "offline"
var is_hosting := false
var room_state: Dictionary = {}
var discovered_rooms: Dictionary = {}

var _peer: ENetMultiplayerPeer
var _listener: PacketPeerUDP
var _broadcaster: PacketPeerUDP
var _announce_remaining := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	_poll_discovery()
	_expire_rooms()
	if is_hosting:
		_announce_remaining -= delta
		if _announce_remaining <= 0.0:
			_announce_remaining = ANNOUNCE_INTERVAL
			_broadcast_room()


func refresh_rooms() -> void:
	_ensure_discovery_listener()
	discovered_rooms.clear()
	rooms_changed.emit([])
	connection_message.emit("Searching the local network…")


func create_room(new_room_name: String, new_player_name: String) -> Error:
	leave_lobby(false)
	room_name = new_room_name.strip_edges()
	if room_name.is_empty():
		room_name = "LAN Room"
	player_name = new_player_name.strip_edges()
	if player_name.is_empty():
		player_name = "Player 1"
	_peer = ENetMultiplayerPeer.new()
	var error := _peer.create_server(GAME_PORT, 32)
	if error != OK:
		_peer = null
		if error == ERR_CANT_CREATE:
			connection_message.emit("Could not create room (error 20). Check Android network permission or whether UDP port %d is already occupied." % GAME_PORT)
		else:
			connection_message.emit("Could not create room (error %d)." % error)
		return error
	multiplayer.multiplayer_peer = _peer
	is_hosting = true
	local_role = "slot1"
	local_ready = false
	room_state = _empty_room_state()
	room_state["slots"]["1"] = _make_player(1, player_name, "alliance", local_hero_id, false)
	_broadcaster = PacketPeerUDP.new()
	_broadcaster.set_broadcast_enabled(true)
	_announce_remaining = 0.0
	_emit_and_broadcast_lobby()
	connection_message.emit("Room created at %s:%d." % [_best_local_address(), GAME_PORT])
	return OK


func join_room(address: String, new_player_name: String) -> Error:
	leave_lobby(false)
	player_name = new_player_name.strip_edges()
	if player_name.is_empty():
		player_name = "Player 2"
	_peer = ENetMultiplayerPeer.new()
	var error := _peer.create_client(address, GAME_PORT)
	if error != OK:
		connection_message.emit("Could not join room (error %d)." % error)
		return error
	multiplayer.multiplayer_peer = _peer
	is_hosting = false
	local_role = "connecting"
	connection_message.emit("Connecting to %s:%d…" % [address, GAME_PORT])
	return OK


func leave_lobby(emit_update := true) -> void:
	if _peer != null:
		_peer.close()
	_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	is_hosting = false
	local_role = "offline"
	local_ready = false
	room_state.clear()
	_broadcaster = null
	if emit_update:
		lobby_changed.emit({})


func set_local_hero(hero_id: String) -> void:
	if hero_id not in ["dark_paladin", "holy_archer"]:
		return
	local_hero_id = hero_id
	if is_hosting:
		_update_server_player(1, hero_id, local_ready)
	elif multiplayer.has_multiplayer_peer() and multiplayer.get_unique_id() > 1:
		_request_player_update.rpc_id(1, hero_id, local_ready)


func set_local_ready(value: bool) -> void:
	local_ready = value
	if is_hosting:
		_update_server_player(1, local_hero_id, value)
	elif multiplayer.has_multiplayer_peer() and multiplayer.get_unique_id() > 1:
		_request_player_update.rpc_id(1, local_hero_id, value)


func can_host_start() -> bool:
	if not is_hosting or room_state.is_empty():
		return false
	var slot1: Dictionary = room_state.get("slots", {}).get("1", {})
	var slot2: Dictionary = room_state.get("slots", {}).get("2", {})
	return int(slot1.get("peer_id", 0)) > 0 and int(slot2.get("peer_id", 0)) > 0 and bool(slot1.get("ready", false)) and bool(slot2.get("ready", false))


func start_match() -> bool:
	if not can_host_start():
		connection_message.emit("Both battle slots must connect and confirm a hero.")
		return false
	var config := build_match_config()
	_receive_match_start.rpc(config)
	_emit_match_start(config)
	return true


func build_match_config() -> Dictionary:
	return {
		"mode": "lan_1v1",
		"authoritative_peer": 1,
		"inherit_meta_upgrades": false,
		"symmetric_start": true,
		"rules": COMPETITIVE_RULES.duplicate(true),
		"slots": room_state["slots"].duplicate(true),
		"spectators": room_state.get("spectators", []).duplicate(true)
	}


func _empty_room_state() -> Dictionary:
	return {
		"room_name": room_name,
		"address": _best_local_address(),
		"port": GAME_PORT,
		"slots": {
			"1": _make_player(0, "Waiting", "alliance", "dark_paladin", false),
			"2": _make_player(0, "Waiting", "undead", "dark_paladin", false)
		},
		"spectators": []
	}


func _make_player(peer_id: int, display_name: String, faction: String, hero_id: String, ready: bool) -> Dictionary:
	return {"peer_id": peer_id, "name": display_name, "faction": faction, "hero_id": hero_id, "ready": ready}


func _on_peer_connected(peer_id: int) -> void:
	if not is_hosting:
		return
	var slot2: Dictionary = room_state["slots"]["2"]
	if int(slot2.get("peer_id", 0)) == 0:
		room_state["slots"]["2"] = _make_player(peer_id, "Player 2", "undead", "dark_paladin", false)
	else:
		room_state["spectators"].append({"peer_id": peer_id, "name": "Spectator %d" % peer_id, "role": "spectator"})
	_emit_and_broadcast_lobby()


func _on_peer_disconnected(peer_id: int) -> void:
	if not is_hosting:
		return
	if int(room_state.get("slots", {}).get("2", {}).get("peer_id", 0)) == peer_id:
		room_state["slots"]["2"] = _make_player(0, "Waiting", "undead", "dark_paladin", false)
	var remaining_spectators: Array = []
	for spectator in room_state.get("spectators", []):
		if int(spectator.get("peer_id", 0)) != peer_id:
			remaining_spectators.append(spectator)
	room_state["spectators"] = remaining_spectators
	_emit_and_broadcast_lobby()


func _on_connected_to_server() -> void:
	_register_player.rpc_id(1, player_name, local_hero_id)
	connection_message.emit("Connected. Waiting for a battle slot assignment…")


func _on_connection_failed() -> void:
	connection_message.emit("Connection failed.")
	leave_lobby(false)


func _on_server_disconnected() -> void:
	connection_message.emit("The host closed the room.")
	leave_lobby()


@rpc("any_peer", "call_remote", "reliable")
func _register_player(remote_name: String, hero_id: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if int(room_state["slots"]["2"].get("peer_id", 0)) == peer_id:
		room_state["slots"]["2"]["name"] = remote_name
		room_state["slots"]["2"]["hero_id"] = hero_id
	else:
		for spectator in room_state.get("spectators", []):
			if int(spectator.get("peer_id", 0)) == peer_id:
				spectator["name"] = remote_name
	_emit_and_broadcast_lobby()


@rpc("any_peer", "call_remote", "reliable")
func _request_player_update(hero_id: String, ready: bool) -> void:
	if not multiplayer.is_server():
		return
	_update_server_player(multiplayer.get_remote_sender_id(), hero_id, ready)


func _update_server_player(peer_id: int, hero_id: String, ready: bool) -> void:
	for slot_id in ["1", "2"]:
		if int(room_state.get("slots", {}).get(slot_id, {}).get("peer_id", 0)) == peer_id:
			room_state["slots"][slot_id]["hero_id"] = hero_id
			room_state["slots"][slot_id]["ready"] = ready
			break
	_emit_and_broadcast_lobby()


func _emit_and_broadcast_lobby() -> void:
	lobby_changed.emit(room_state.duplicate(true))
	if is_hosting:
		_receive_lobby_state.rpc(room_state)


@rpc("authority", "call_remote", "reliable")
func _receive_lobby_state(state: Dictionary) -> void:
	room_state = state.duplicate(true)
	var own_id := multiplayer.get_unique_id()
	local_role = "spectator"
	for slot_id in ["1", "2"]:
		if int(room_state.get("slots", {}).get(slot_id, {}).get("peer_id", 0)) == own_id:
			local_role = "slot" + slot_id
			local_ready = bool(room_state["slots"][slot_id].get("ready", false))
			local_hero_id = str(room_state["slots"][slot_id].get("hero_id", "dark_paladin"))
			break
	lobby_changed.emit(room_state.duplicate(true))


@rpc("authority", "call_remote", "reliable")
func _receive_match_start(config: Dictionary) -> void:
	_emit_match_start(config)


func _emit_match_start(config: Dictionary) -> void:
	match_started.emit(config, local_role)


func _ensure_discovery_listener() -> void:
	if _listener != null:
		return
	_listener = PacketPeerUDP.new()
	var error := _listener.bind(DISCOVERY_PORT, "*", 65536)
	if error != OK:
		_listener = null
		connection_message.emit("LAN discovery port %d is unavailable." % DISCOVERY_PORT)


func _broadcast_room() -> void:
	if _broadcaster == null or room_state.is_empty():
		return
	var sent_destinations: Dictionary = {}
	var local_addresses := _candidate_local_addresses()
	for address_index in local_addresses.size():
		var local_address: String = local_addresses[address_index]
		var packet := {
			"protocol": PROTOCOL_ID,
			"room_name": room_name,
			"address": local_address,
			"port": GAME_PORT,
			"battle_slots": 2,
			"connected_players": _connected_player_count(),
			"spectators": room_state.get("spectators", []).size()
		}
		# 255.255.255.255 is often routed through the wrong adapter on Windows.
		# Send a directed /24 broadcast for every usable LAN interface as well.
		var destinations: Array[String] = [_ipv4_broadcast_address(local_address)]
		if address_index == 0:
			destinations.append("255.255.255.255")
		for destination in destinations:
			var send_key := destination
			if destination.is_empty() or sent_destinations.has(send_key):
				continue
			sent_destinations[send_key] = true
			_broadcaster.set_dest_address(destination, DISCOVERY_PORT)
			_broadcaster.put_packet(JSON.stringify(packet).to_utf8_buffer())


func _poll_discovery() -> void:
	if _listener == null:
		return
	var changed := false
	while _listener.get_available_packet_count() > 0:
		var packet := _listener.get_packet().get_string_from_utf8()
		var parsed = JSON.parse_string(packet)
		if not parsed is Dictionary or str(parsed.get("protocol", "")) != PROTOCOL_ID:
			continue
		var address := str(parsed.get("address", ""))
		if address.is_empty() or address == "0.0.0.0":
			address = _listener.get_packet_ip()
		parsed["address"] = address
		parsed["last_seen_ms"] = Time.get_ticks_msec()
		discovered_rooms["%s:%d" % [address, int(parsed.get("port", GAME_PORT))]] = parsed
		changed = true
	if changed:
		rooms_changed.emit(discovered_rooms.values())


func _expire_rooms() -> void:
	if discovered_rooms.is_empty():
		return
	var now := Time.get_ticks_msec()
	var changed := false
	for key in discovered_rooms.keys():
		if now - int(discovered_rooms[key].get("last_seen_ms", 0)) > int(ROOM_TIMEOUT * 1000.0):
			discovered_rooms.erase(key)
			changed = true
	if changed:
		rooms_changed.emit(discovered_rooms.values())


func _connected_player_count() -> int:
	var count := 0
	for slot_id in ["1", "2"]:
		if int(room_state.get("slots", {}).get(slot_id, {}).get("peer_id", 0)) > 0:
			count += 1
	return count


func _best_local_address() -> String:
	var candidates := _candidate_local_addresses()
	if not candidates.is_empty():
		return candidates[0]
	return "127.0.0.1"


func _candidate_local_addresses() -> Array[String]:
	var private_addresses: Array[String] = []
	var other_addresses: Array[String] = []
	for raw_address in IP.get_local_addresses():
		var address := str(raw_address)
		if address.contains(":") or address.begins_with("127.") or address.begins_with("169.254."):
			continue
		if address.begins_with("192.168.") or address.begins_with("10.") or _is_private_172(address):
			private_addresses.append(address)
		else:
			other_addresses.append(address)
	private_addresses.sort()
	other_addresses.sort()
	private_addresses.append_array(other_addresses)
	return private_addresses


func _is_private_172(address: String) -> bool:
	var parts := address.split(".")
	if parts.size() != 4 or parts[0] != "172":
		return false
	var second_octet := int(parts[1])
	return second_octet >= 16 and second_octet <= 31


func _ipv4_broadcast_address(address: String) -> String:
	var parts := address.split(".")
	if parts.size() != 4:
		return ""
	return "%s.%s.%s.255" % [parts[0], parts[1], parts[2]]
