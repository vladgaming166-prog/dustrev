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
var directory: DirectoryClient
var lobby_rows: Array = []
var directory_id := ""
var directory_token := ""
var advertise_host := ""
var _heartbeat := 0.0
var _expire_clock := 0.0
var _code_retry := false


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	directory = DirectoryClient.new()
	directory.name = "DirectoryClient"
	add_child(directory)
	directory.registered.connect(_on_registered)


func _process(delta: float) -> void:
	if not active or not hosting:
		return
	_heartbeat += delta
	if directory_id != "" and _heartbeat >= 5.0:
		_heartbeat = 0.0
		directory.heartbeat(directory_id, directory_token, roster.size())
	if not match_started:
		return
	_expire_clock += delta
	if _expire_clock < 1.0:
		return
	_expire_clock = 0.0
	_expire_disconnects()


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
		if token == "--mode" and i + 1 < args.size():
			GameState.ruleset = MatchRules.normalize(str(args[i + 1]))
			i += 2
			continue
		if token == "--public":
			GameState.visibility = "public"
			i += 1
			continue
		i += 1
	start_dedicated(listen_port, map_name, code, GameState.ruleset, GameState.visibility == "public")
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
	var host_ip := ""
	var addresses := local_ipv4s()
	if addresses.size() > 0:
		host_ip = addresses[0]
	host_session(ProfileManager.username() + " match", "private", "duel", GameState.map_id, 2, host_ip)


func host_session(server_name: String, visibility: String, ruleset: String, map_name: String, max_players: int, advertise: String) -> void:
	if not _valid_server_name(server_name):
		status = "Server name must be 3 to 24 characters: letters, numbers, spaces, _ or -."
		status_message.emit(status)
		lobby_changed.emit()
		return
	shutdown()
	dedicated = false
	_code_retry = false
	GameState.server_name = server_name.strip_edges()
	GameState.visibility = "public" if visibility == "public" else "private"
	GameState.ruleset = MatchRules.normalize(ruleset)
	GameState.map_id = map_name if map_name == "neon" else "dust"
	var cap := clampi(max_players, MatchRules.minimum(GameState.ruleset), MatchRules.maximum(GameState.ruleset))
	if MatchRules.uses_teams(GameState.ruleset):
		cap = MatchRules.maximum(GameState.ruleset)
	GameState.max_players = cap
	room_code = _make_code()
	advertise_host = advertise.strip_edges()
	var err := _listen(7777, maxi(cap - 1, 1))
	if err != OK:
		status = "Could not open UDP port 7777."
		status_message.emit(status)
		lobby_changed.emit()
		return
	active = true
	hosting = true
	GameState.mode = "net"
	var entry := _entry(ProfileManager.username(), ProfileManager.skin(), ProfileManager.primary(), ProfileManager.secondary())
	entry["team"] = "A" if MatchRules.uses_teams(GameState.ruleset) else "F"
	entry["ready"] = false
	entry["host_player"] = true
	roster[1] = entry
	_push_roster()
	_publish_directory()


func start_dedicated(listen_port: int, map_name: String, code: String, ruleset: String = "duel", is_public: bool = false) -> void:
	shutdown()
	dedicated = true
	hosting = true
	GameState.ruleset = MatchRules.normalize(ruleset)
	GameState.visibility = "public" if is_public else "private"
	GameState.max_players = MatchRules.maximum(GameState.ruleset)
	GameState.server_name = "Dedicated"
	GameState.map_id = map_name if map_name == "neon" or map_name == "dust" else "dust"
	GameState.mode = "net"
	room_code = code if code.length() == 6 else _make_code()
	var addresses := local_ipv4s()
	advertise_host = addresses[0] if addresses.size() > 0 else ""
	port = listen_port
	var err := _listen(listen_port, GameState.max_players)
	if err != OK:
		push_error("Dedicated server failed to bind UDP %d" % listen_port)
		return
	active = true
	status = "Dedicated server online."
	print("DustRev server listening on UDP %d  code %s  map %s  mode %s" % [listen_port, room_code, GameState.map_id, GameState.ruleset])
	_publish_directory()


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
	var drop_id := directory_id
	var drop_token := directory_token
	directory_id = ""
	directory_token = ""
	if directory != null and drop_id != "":
		directory.remove(drop_id, drop_token)
	active = false
	hosting = false
	dedicated = false
	match_started = false
	countdown_sent = false
	roster.clear()
	ready_peers.clear()
	lobby_rows.clear()
	last_origin.clear()
	net_ammo.clear()
	_next_fire.clear()
	match_node = null
	pending_countdown = -1.0
	_heartbeat = 0.0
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
	rpc_load_match.rpc(GameState.map_id, _roster_array(), GameState.ruleset)


func start_match() -> void:
	if not i_am_host() or match_started:
		return
	if roster.size() < MatchRules.minimum(GameState.ruleset):
		status = "This mode needs %d players." % MatchRules.minimum(GameState.ruleset)
		status_message.emit(status)
		return
	for id in roster.keys():
		if not bool(roster[id].get("ready", false)):
			status = "Every player must be ready."
			status_message.emit(status)
			return
	_begin_match()


func set_ready(value: bool) -> void:
	if not active or match_started:
		return
	if i_am_host():
		if roster.has(1):
			roster[1]["ready"] = value
		_push_roster()
		return
	rpc_set_ready.rpc_id(1, value)


func set_lobby_map(map_name: String) -> void:
	if not i_am_host() or match_started:
		return
	GameState.map_id = "neon" if map_name == "neon" else "dust"
	_push_roster()
	status = "Arena set to %s." % GameState.map_id.to_upper()
	status_message.emit(status)


func kick_peer(id: int) -> void:
	if not i_am_host() or match_started or id == multiplayer.get_unique_id():
		return
	if not roster.has(id):
		return
	roster.erase(id)
	ready_peers.erase(id)
	if peer != null:
		rpc_kicked.rpc_id(id, "The host removed you from the lobby.")
		peer.disconnect_peer(id)
	_push_roster()
	status = "Removed a player."
	status_message.emit(status)


func delete_server() -> void:
	if not hosting:
		return
	var message := "Server deleted."
	if peer != null:
		for id in roster.keys():
			if int(id) == multiplayer.get_unique_id():
				continue
			rpc_kicked.rpc_id(int(id), "The host deleted the server.")
	shutdown()
	status = message
	status_message.emit(status)
	lobby_changed.emit()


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
		"team": "F",
		"ready": false,
		"host_player": false,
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
			"team": str(entry.get("team", "F")),
			"ready": bool(entry.get("ready", false)),
			"host_player": bool(entry.get("host_player", false)),
		})
	return out


func _push_roster() -> void:
	lobby_rows = _roster_array()
	if i_am_host() and active:
		rpc_roster.rpc(lobby_rows)
		rpc_session.rpc(_session_info())
	lobby_changed.emit()


func _session_info() -> Dictionary:
	return {
		"name": GameState.server_name,
		"ruleset": GameState.ruleset,
		"visibility": GameState.visibility,
		"code": room_code,
		"map": GameState.map_id,
		"max_players": GameState.max_players,
	}


func _publish_directory() -> void:
	if DirectoryClient.base_url() == "" or advertise_host == "":
		if GameState.visibility == "public":
			status = "The server is online on UDP %d, but it is not in the public browser. %s" % [port, DirectoryClient.offline_message()]
		else:
			status = "Private server online. Room code %s. Share that code with your address." % room_code
		status_message.emit(status)
		lobby_changed.emit()
		return
	status = "Registering the server..."
	status_message.emit(status)
	directory.register({
		"name": GameState.server_name,
		"mode": GameState.ruleset,
		"map": GameState.map_id,
		"visibility": GameState.visibility,
		"code": room_code,
		"host": advertise_host,
		"port": port,
		"players": roster.size(),
		"max_players": GameState.max_players,
	})


func _on_registered(ok: bool, info: Dictionary, error: String) -> void:
	if not hosting:
		return
	if not ok:
		if not _code_retry and error.to_lower().contains("room code"):
			_code_retry = true
			room_code = _make_code()
			_publish_directory()
			return
		status = error if error != "" else "The directory rejected this server. Direct connect still works."
		status_message.emit(status)
		lobby_changed.emit()
		return
	directory_id = str(info.get("id", ""))
	directory_token = str(info.get("token", ""))
	if GameState.visibility == "public":
		status = "Public server listed. Players can join from the browser."
	else:
		status = "Private room registered. Code %s. It is hidden from the browser." % room_code
	status_message.emit(status)
	lobby_changed.emit()


func _valid_server_name(value: String) -> bool:
	var trimmed := value.strip_edges()
	if trimmed.length() < 3 or trimmed.length() > 24:
		return false
	for i in trimmed.length():
		var ch := trimmed.unicode_at(i)
		var digit := ch >= 48 and ch <= 57
		var upper := ch >= 65 and ch <= 90
		var lower := ch >= 97 and ch <= 122
		if not (digit or upper or lower or ch == 32 or ch == 45 or ch == 95):
			return false
	return true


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
	var username := str(entry.get("username", "Player"))
	if not match_started:
		roster.erase(id)
		ready_peers.erase(id)
		_push_roster()
		status = "%s left the lobby." % username
		status_message.emit(status)
		return
	var kills := 0
	var deaths := 0
	if match_node != null and match_node.has_method("score_for"):
		var score = match_node.score_for(id)
		kills = int(score.x)
		deaths = int(score.y)
	disconnected[username] = {
		"until": Time.get_unix_time_from_system() + 25.0,
		"id": id,
		"kills": kills,
		"deaths": deaths,
	}
	status = "%s disconnected. 25 seconds to reconnect." % username
	status_message.emit(status)
	lobby_changed.emit()


func _expire_disconnects() -> void:
	var now := Time.get_unix_time_from_system()
	var gone: Array[int] = []
	var names: Array = disconnected.keys()
	for username in names:
		var saved: Dictionary = disconnected[username]
		if float(saved.get("until", 0.0)) > now:
			continue
		gone.append(int(saved.get("id", 0)))
		disconnected.erase(username)
	if gone.is_empty():
		return
	var end_match := not _contested_without(gone)
	if end_match and match_node != null and match_node.has_method("finish_abandoned"):
		match_node.finish_abandoned()
	for id in gone:
		roster.erase(id)
		ready_peers.erase(id)
		rpc_remove_actor.rpc(id)
	_push_roster()
	status = "A disconnected player was removed."
	status_message.emit(status)


func _contested_without(drop_ids: Array) -> bool:
	var rows: Array = []
	for id in roster.keys():
		if drop_ids.has(int(id)):
			continue
		var entry: Dictionary = roster[id].duplicate()
		entry["id"] = int(id)
		rows.append(entry)
	if not MatchRules.uses_teams(GameState.ruleset):
		return rows.size() >= 2
	var counts := MatchRules.counts_from(rows)
	return int(counts.get("A", 0)) > 0 and int(counts.get("B", 0)) > 0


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
	rpc_load_match.rpc(GameState.map_id, GameState.roster, GameState.ruleset)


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
	rpc_resume_state.rpc_id(new_id, GameState.map_id, _roster_array(), kills, deaths, time_left, overtime, phase, GameState.ruleset)
	status = "%s reconnected." % username
	status_message.emit(status)


@rpc("any_peer", "reliable")
func rpc_auth(code: String, username: String, skin: String, primary: String, secondary: String) -> void:
	if not i_am_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if GameState.visibility != "public" and code.strip_edges().to_upper() != room_code:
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
	if roster.size() >= GameState.max_players and not roster.has(id):
		rpc_auth_result.rpc_id(id, false, "The lobby is full.")
		if peer != null:
			peer.disconnect_peer(id)
		return
	var entry := _entry(username, skin, primary, secondary)
	entry["team"] = MatchRules.assign_team(GameState.ruleset, MatchRules.counts_from(_roster_array()))
	entry["ready"] = false
	entry["host_player"] = false
	roster[id] = entry
	rpc_auth_result.rpc_id(id, true, "Joined the lobby.")
	status = "%s joined." % username
	status_message.emit(status)
	_push_roster()
	if dedicated and not match_started and roster.size() >= MatchRules.minimum(GameState.ruleset):
		_begin_match()


@rpc("authority", "reliable")
func rpc_auth_result(ok: bool, message: String) -> void:
	status = message
	status_message.emit(status)
	if ok:
		active = true
		GameState.mode = "net"
	else:
		shutdown()
	lobby_changed.emit()


@rpc("authority", "call_local", "reliable")
func rpc_load_match(map_name: String, roster_array: Array, ruleset: String) -> void:
	GameState.mode = "net"
	GameState.map_id = map_name
	GameState.ruleset = MatchRules.normalize(ruleset)
	GameState.roster = roster_array
	match_started = true
	SceneFlow.goto_map()


@rpc("authority", "reliable")
func rpc_roster(rows: Array) -> void:
	if i_am_host():
		return
	lobby_rows = rows
	lobby_changed.emit()


@rpc("authority", "reliable")
func rpc_session(info: Dictionary) -> void:
	if i_am_host():
		return
	GameState.server_name = str(info.get("name", ""))
	GameState.ruleset = MatchRules.normalize(str(info.get("ruleset", "duel")))
	GameState.visibility = str(info.get("visibility", "private"))
	GameState.map_id = str(info.get("map", "dust"))
	GameState.max_players = int(info.get("max_players", 2))
	room_code = str(info.get("code", ""))
	lobby_changed.emit()


@rpc("any_peer", "reliable")
func rpc_set_ready(value: bool) -> void:
	if not i_am_host() or match_started:
		return
	var id := multiplayer.get_remote_sender_id()
	if roster.has(id):
		roster[id]["ready"] = value
		_push_roster()


@rpc("authority", "call_local", "reliable")
func rpc_remove_actor(id: int) -> void:
	if match_node != null and is_instance_valid(match_node) and match_node.has_method("remove_actor"):
		match_node.remove_actor(id)


@rpc("authority", "reliable")
func rpc_kicked(message: String) -> void:
	status = message
	status_message.emit(status)
	shutdown()
	lobby_changed.emit()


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


@rpc("authority", "call_local", "reliable")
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


@rpc("authority", "call_local", "reliable")
func rpc_vitals(id: int, hp: float, alive: bool, attacker: int, headshot: bool, from_pos: Vector3) -> void:
	if match_node != null and is_instance_valid(match_node):
		match_node.apply_remote_vitals(id, hp, alive, attacker, headshot, from_pos)


@rpc("authority", "call_local", "reliable")
func rpc_scores(kills: Dictionary, deaths: Dictionary, time_left: float, overtime: bool, phase: String) -> void:
	if match_node != null and is_instance_valid(match_node):
		match_node.apply_scores(kills, deaths, time_left, overtime, phase)


@rpc("authority", "call_local", "reliable")
func rpc_fx(origin: Vector3, points: Array, normals: Array, surfaces: Array, attacker_id: int, weapon_id: String, headshot: bool, victim_id: int) -> void:
	ShotFX.play_arrays(origin, points, normals, surfaces, weapon_id)
	if match_node != null and is_instance_valid(match_node):
		match_node.notify_fx(attacker_id, headshot, victim_id)


@rpc("authority", "call_local", "reliable")
func rpc_break(node_name: String) -> void:
	if match_node != null and is_instance_valid(match_node):
		match_node.break_named(node_name)


@rpc("authority", "call_local", "reliable")
func rpc_respawn(id: int, pos: Vector3, yaw: float) -> void:
	if match_node != null and is_instance_valid(match_node):
		match_node.do_respawn(id, pos, yaw)


@rpc("authority", "call_local", "reliable")
func rpc_replace_actor(old_id: int, new_id: int) -> void:
	if match_node != null and is_instance_valid(match_node):
		match_node.replace_actor(old_id, new_id)


@rpc("authority", "reliable")
func rpc_resume_state(map_name: String, roster_array: Array, kills: Dictionary, deaths: Dictionary, time_left: float, overtime: bool, phase: String, ruleset: String) -> void:
	resume_payload = {
		"kills": kills,
		"deaths": deaths,
		"time_left": time_left,
		"overtime": overtime,
		"phase": phase,
	}
	GameState.mode = "net"
	GameState.map_id = map_name
	GameState.ruleset = MatchRules.normalize(ruleset)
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
