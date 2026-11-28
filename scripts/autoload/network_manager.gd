extends Node

signal lobby_changed
signal status_message(text: String)

var peer: ENetMultiplayerPeer
var active := false
var hosting := false
var dedicated := false
var room_code := ""
var port := 7777
var status := ""
var roster := {}
var disconnected := {}
var ready_peers := {}
var countdown_sent := false
var match_started := false
var expect_disconnect := false
var match_node = null
var pending_countdown := -1.0
var resume_payload = null
var last_origin := {}
var net_ammo := {}
var _next_fire := {}


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func consume_command_line() -> bool:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args()
	if not args.has("--server"):
		return false
	var listen_port := 7777
	var map_name := "dust"
	var code := ""
	var i := 0
	while i < args.size():
		var token := str(args[i])
		if token == "--port" and i + 1 < args.size():
			listen_port = int(args[i + 1])
			i += 2
			continue
		if token == "--map" and i + 1 < args.size():
			map_name = str(args[i + 1])
			i += 2
			continue
		if token == "--code" and i + 1 < args.size():
			code = str(args[i + 1]).to_upper()
			i += 2
			continue
		i += 1
	start_dedicated(listen_port, map_name, code)
	return true


func local_ipv4s() -> PackedStringArray:
	var found := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.contains(":"):
			continue
		if address.begins_with("127."):
			continue
		found.append(address)
	return found


func host_listen() -> void:
	shutdown()
	dedicated = false
	room_code = _make_code()
	var err := _listen(7777, 1)
	if err != OK:
		status = "Could not open UDP port 7777."
		status_message.emit(status)
		lobby_changed.emit()
		return
	active = true
	hosting = true
	GameState.mode = "net"
	roster[1] = _entry(ProfileManager.username(), ProfileManager.skin(), ProfileManager.primary(), ProfileManager.secondary())
	status = "Waiting for an opponent."
	lobby_changed.emit()
	status_message.emit(status)


func start_dedicated(listen_port: int, map_name: String, code: String) -> void:
	shutdown()
	dedicated = true
	hosting = true
	room_code = code if code.length() == 6 else _make_code()
	port = listen_port
	GameState.map_id = map_name if map_name == "neon" or map_name == "dust" else "dust"
	GameState.mode = "net"
	var err := _listen(listen_port, 2)
	if err != OK:
		push_error("Dedicated server failed to bind UDP %d" % listen_port)
		return
	active = true
	status = "Dedicated server online."
	print("DustRev server listening on UDP %d  code %s  map %s" % [listen_port, room_code, GameState.map_id])


func join_game(ip: String, port_num: int, code: String) -> void:
	shutdown()
	room_code = code.strip_edges().to_upper()
	port = port_num
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_client(ip.strip_edges(), port_num)
	if err != OK:
		peer = null
		status = "Could not start the connection."
		status_message.emit(status)
		return
	multiplayer.multiplayer_peer = peer
	status = "Connecting to %s:%d..." % [ip.strip_edges(), port_num]
	status_message.emit(status)
	lobby_changed.emit()


func shutdown() -> void:
	expect_disconnect = true
	active = false
	hosting = false
	dedicated = false
	match_started = false
	countdown_sent = false
	roster.clear()
	ready_peers.clear()
	last_origin.clear()
	net_ammo.clear()
	_next_fire.clear()
	match_node = null
	pending_countdown = -1.0
	if peer != null:
		peer.close()
	peer = null
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer = null
	expect_disconnect = false
	status = ""


func i_am_host() -> bool:
	return active and multiplayer.multiplayer_peer != null and multiplayer.is_server()


func register_match(node) -> void:
	match_node = node
	if pending_countdown >= 0.0 and match_node != null:
		match_node.begin_countdown(pending_countdown)
		pending_countdown = -1.0


func request_rematch() -> void:
	if not active or not i_am_host():
		if active:
			rpc_request_rematch.rpc_id(1)
		return
	countdown_sent = false
	ready_peers.clear()
	match_started = false
	rpc_load_match.rpc(GameState.map_id, _roster_array())


func mark_ready() -> void:
	if not active:
		return
	if i_am_host():
		ready_peers[multiplayer.get_unique_id()] = true
		_try_countdown()
	else:
		rpc_client_ready.rpc_id(1)


func take_resume():
	var payload = resume_payload
	resume_payload = null
	return payload


func submit_shot(origin: Vector3, dirs: Array, weapon_id: String, attacker_id: int) -> void:
	if not active:
		return
	if i_am_host():
		if match_node != null:
			match_node.resolve_remote_shot(attacker_id, origin, dirs, weapon_id)
	else:
		rpc_shot.rpc_id(1, origin, dirs, weapon_id)


func send_state(pos: Vector3, vel: Vector3, yaw: float, pitch: float, crouch: float, weapon_id: String, firing: bool) -> void:
	if not active:
		return
	rpc_state.rpc(pos, vel, yaw, pitch, crouch, weapon_id, firing)


func broadcast_scores(kills: Dictionary, deaths: Dictionary, time_left: float, overtime: bool, phase: String) -> void:
	if not i_am_host():
		return
	rpc_scores.rpc(kills, deaths, time_left, overtime, phase)


func broadcast_vitals(id: int, hp: float, alive: bool, attacker: int, headshot: bool, from_pos: Vector3) -> void:
	if not i_am_host():
		return
	rpc_vitals.rpc(id, hp, alive, attacker, headshot, from_pos)


func broadcast_fx(origin: Vector3, points: Array, normals: Array, surfaces: Array, attacker_id: int, weapon_id: String, headshot: bool, victim_id: int) -> void:
	if not i_am_host():
		return
	rpc_fx.rpc(origin, points, normals, surfaces, attacker_id, weapon_id, headshot, victim_id)


func _listen(listen_port: int, clients: int) -> Error:
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_server(listen_port, clients)
	if err != OK:
		peer = null
		return err
	multiplayer.multiplayer_peer = peer
	port = listen_port
	return OK


func _make_code() -> String:
	var alphabet := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var out := ""
	for i in 6:
		out += alphabet[randi() % alphabet.length()]
	return out


func _entry(username: String, skin: String, primary: String, secondary: String) -> Dictionary:
	return {
		"username": username,
		"skin": skin,
		"primary": primary,
		"secondary": secondary,
	}


func _roster_array() -> Array:
	var ids: Array = roster.keys()
	ids.sort()
	var out: Array = []
	for id in ids:
		var entry: Dictionary = roster[id]
		out.append({
			"id": int(id),
			"username": str(entry.get("username", "PLAYER")),
			"skin": str(entry.get("skin", "night_ops")),
			"primary": str(entry.get("primary", "ar_mk2")),
			"secondary": str(entry.get("secondary", "pistol_viper")),
		})
	return out


func _on_connected() -> void:
	active = true
	rpc_auth.rpc_id(1, room_code, ProfileManager.username(), ProfileManager.skin(), ProfileManager.primary(), ProfileManager.secondary())
	status = "Checking room code..."
	status_message.emit(status)


func _on_failed() -> void:
	status = "Connection failed."
	active = false
	status_message.emit(status)
	lobby_changed.emit()


func _on_server_disconnected() -> void:
	if expect_disconnect or dedicated:
		return
	active = false
	hosting = false
	status = "Disconnected from the host."
	status_message.emit(status)
	if in_match_scene():
		call_deferred("_return_to_menu")


func _return_to_menu() -> void:
	shutdown()
	SceneFlow.goto_menu()


func in_match_scene() -> bool:
	return SceneFlow.in_match


func _on_peer_disconnected(id: int) -> void:
	if not i_am_host() or not roster.has(id):
		return
	var entry: Dictionary = roster[id]
	var kills := 0
	var deaths := 0
	if match_node != null and match_node.has_method("score_for"):
		var score = match_node.score_for(id)
		kills = int(score.x)
		deaths = int(score.y)
	disconnected[str(entry.get("username", ""))] = {
		"until": Time.get_unix_time_from_system() + 25.0,
		"id": id,
		"kills": kills,
		"deaths": deaths,
	}
	status = "%s disconnected. 25 seconds to reconnect." % str(entry.get("username", "Player"))
	status_message.emit(status)
	lobby_changed.emit()


func _try_countdown() -> void:
	if countdown_sent or not i_am_host():
		return
	if not ready_peers.has(1):
		return
	for id in roster.keys():
		if not ready_peers.has(int(id)):
			return
	countdown_sent = true
	rpc_countdown.rpc(3.0)


func _begin_match() -> void:
	match_started = true
	GameState.mode = "net"
	GameState.roster = _roster_array()
	rpc_load_match.rpc(GameState.map_id, GameState.roster)


func _resume_peer(new_id: int, username: String) -> void:
	var saved: Dictionary = disconnected[username]
	var old_id := int(saved.get("id", new_id))
	var old_entry: Dictionary = roster.get(old_id, _entry(username, "night_ops", "ar_mk2", "pistol_viper"))
	if old_id != new_id:
		roster.erase(old_id)
	roster[new_id] = old_entry
	disconnected.erase(username)
	rpc_replace_actor.rpc(old_id, new_id)
	var kills := {}
	var deaths := {}
	var time_left := GameState.MATCH_SECONDS
	var overtime := false
	var phase := "live"
	if match_node != null and match_node.has_method("snapshot"):
		var snap = match_node.snapshot()
		kills = snap.get("kills", {})
		deaths = snap.get("deaths", {})
		time_left = float(snap.get("time_left", time_left))
		overtime = bool(snap.get("overtime", false))
		phase = str(snap.get("phase", "live"))
		if old_id != new_id and kills.has(str(old_id)):
			kills[str(new_id)] = kills[str(old_id)]
			kills.erase(str(old_id))
		if old_id != new_id and deaths.has(str(old_id)):
			deaths[str(new_id)] = deaths[str(old_id)]
			deaths.erase(str(old_id))
	rpc_resume_state.rpc_id(new_id, GameState.map_id, _roster_array(), kills, deaths, time_left, overtime, phase)
	status = "%s reconnected." % username
	status_message.emit(status)


@rpc("any_peer", "reliable")
func rpc_auth(code: String, username: String, skin: String, primary: String, secondary: String) -> void:
	if not i_am_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if code.strip_edges().to_upper() != room_code:
		rpc_auth_result.rpc_id(id, false, "Invalid room code.")
		if peer != null:
			peer.disconnect_peer(id)
		return
	if not ProfileManager.valid_username(username):
		rpc_auth_result.rpc_id(id, false, "Username was rejected.")
		if peer != null:
			peer.disconnect_peer(id)
		return
	var now := Time.get_unix_time_from_system()
	if disconnected.has(username) and float(disconnected[username].get("until", 0)) >= now and match_started:
		roster[id] = _entry(username, skin, primary, secondary)
		rpc_auth_result.rpc_id(id, true, "Reconnected.")
		_resume_peer(id, username)
		return
	if match_started:
		rpc_auth_result.rpc_id(id, false, "That match has already started.")
		if peer != null:
			peer.disconnect_peer(id)
		return
	if roster.size() >= (2 if not dedicated else 2) and not roster.has(id):
		if (dedicated and roster.size() >= 2) or (not dedicated and roster.size() >= 2):
			rpc_auth_result.rpc_id(id, false, "The lobby is full.")
			if peer != null:
				peer.disconnect_peer(id)
			return
	roster[id] = _entry(username, skin, primary, secondary)
	rpc_auth_result.rpc_id(id, true, "Joined the lobby.")
	status = "%s joined." % username
	status_message.emit(status)
	lobby_changed.emit()
	if roster.size() >= 2:
		_begin_match()


@rpc("authority", "reliable")
func rpc_auth_result(ok: bool, message: String) -> void:
	status = message
	status_message.emit(status)
	lobby_changed.emit()
	if not ok:
		shutdown()


@rpc("authority", "reliable")
func rpc_load_match(map_name: String, roster_array: Array) -> void:
	GameState.mode = "net"
	GameState.map_id = map_name
	GameState.roster = roster_array
	match_started = true
	SceneFlow.goto_map()


@rpc("any_peer", "reliable")
func rpc_request_rematch() -> void:
	if i_am_host():
		request_rematch()


@rpc("any_peer", "reliable")
func rpc_client_ready() -> void:
	if not i_am_host():
		return
	ready_peers[multiplayer.get_remote_sender_id()] = true
	_try_countdown()


@rpc("authority", "reliable")
func rpc_countdown(seconds: float) -> void:
	if match_node != null and is_instance_valid(match_node):
		match_node.begin_countdown(seconds)
	else:
		pending_countdown = seconds


@rpc("any_peer", "unreliable_ordered")
func rpc_state(pos: Vector3, vel: Vector3, yaw: float, pitch: float, crouch: float, weapon_id: String, firing: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if id == 0:
		return
	last_origin[id] = pos
	if match_node != null and is_instance_valid(match_node):
		match_node.apply_remote_state(id, pos, vel, yaw, pitch, crouch, weapon_id, firing)


@rpc("any_peer", "reliable")
func rpc_shot(origin: Vector3, dirs: Array, weapon_id: String) -> void:
	if not i_am_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if match_node != null and is_instance_valid(match_node):
		match_node.resolve_remote_shot(id, origin, dirs, weapon_id)


@rpc("authority", "reliable")
func rpc_vitals(id: int, hp: float, alive: bool, attacker: int, headshot: bool, from_pos: Vector3) -> void:
	if match_node != null and is_instance_valid(match_node):
		match_node.apply_remote_vitals(id, hp, alive, attacker, headshot, from_pos)


@rpc("authority", "reliable")
func rpc_scores(kills: Dictionary, deaths: Dictionary, time_left: float, overtime: bool, phase: String) -> void:
	if match_node != null and is_instance_valid(match_node):
		match_node.apply_scores(kills, deaths, time_left, overtime, phase)


@rpc("authority", "reliable")
func rpc_fx(origin: Vector3, points: Array, normals: Array, surfaces: Array, attacker_id: int, weapon_id: String, headshot: bool, victim_id: int) -> void:
	ShotFX.play_arrays(origin, points, normals, surfaces, weapon_id)
	if match_node != null and is_instance_valid(match_node):
		match_node.notify_fx(attacker_id, headshot, victim_id)


@rpc("authority", "reliable")
func rpc_break(node_name: String) -> void:
	if match_node != null and is_instance_valid(match_node):
		match_node.break_named(node_name)


@rpc("authority", "reliable")
func rpc_respawn(id: int, pos: Vector3, yaw: float) -> void:
	if match_node != null and is_instance_valid(match_node):
		match_node.do_respawn(id, pos, yaw)


@rpc("authority", "reliable")
func rpc_replace_actor(old_id: int, new_id: int) -> void:
	if match_node != null and is_instance_valid(match_node):
		match_node.replace_actor(old_id, new_id)


@rpc("authority", "reliable")
func rpc_resume_state(map_name: String, roster_array: Array, kills: Dictionary, deaths: Dictionary, time_left: float, overtime: bool, phase: String) -> void:
	resume_payload = {
		"kills": kills,
		"deaths": deaths,
		"time_left": time_left,
		"overtime": overtime,
		"phase": phase,
	}
	GameState.mode = "net"
	GameState.map_id = map_name
	GameState.roster = roster_array
	match_started = true
	countdown_sent = true
	if not SceneFlow.in_match:
		SceneFlow.goto_map()
	elif match_node != null and is_instance_valid(match_node):
		match_node.apply_resume(resume_payload)
		resume_payload = null


func allow_shot(peer_id: int, weapon_id: String) -> bool:
	var weapon := WeaponCatalog.get_weapon(weapon_id)
	var key := "%d:%s" % [peer_id, weapon_id]
	var now := Time.get_ticks_msec() / 1000.0
	var earliest := float(_next_fire.get(key, 0.0))
	if now < earliest:
		return false
	_next_fire[key] = now + (60.0 / weapon.rpm) * 0.85
	return _consume_ammo(peer_id, weapon)


func _consume_ammo(peer_id: int, weapon: WeaponData) -> bool:
	if not net_ammo.has(peer_id):
		net_ammo[peer_id] = {}
	var table: Dictionary = net_ammo[peer_id]
	if not table.has(weapon.id):
		table[weapon.id] = {"mag": weapon.mag_size, "reserve": weapon.reserve_ammo}
	var mag := int(table[weapon.id]["mag"])
	if mag <= 0:
		return false
	table[weapon.id]["mag"] = mag - 1
	return true


func origin_ok(peer_id: int, origin: Vector3, fallback: Vector3) -> bool:
	var known: Vector3 = last_origin.get(peer_id, fallback)
	return origin.distance_to(known) <= 3.2 and origin.distance_to(fallback) <= 3.2
