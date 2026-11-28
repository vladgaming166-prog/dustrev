class_name MatchManager
extends Node3D

var arena: Node3D
var actors := {}
var player: Player
var bot: Bot
var kills := {}
var deaths := {}
var phase := "wait"
var time_left := 300.0
var countdown_left := 3.0
var overtime := false
var ended := false
var winner_id := -999
var hud: Hud
var pause_menu: PauseMenu
var end_screen: EndScreen
var sync_clock := 0.0
var recorded := false


func start(root: Node3D) -> void:
	add_to_group("match")
	arena = root
	time_left = GameState.MATCH_SECONDS
	if GameState.mode == "net":
		_spawn_roster()
	else:
		_spawn_ai()
	_build_ui()
	NetworkManager.register_match(self)
	var resume = NetworkManager.take_resume()
	if resume != null:
		apply_resume(resume)
	elif GameState.mode == "net":
		NetworkManager.mark_ready()
	else:
		begin_countdown(3.0)
	AudioManager.play_music("arena")
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if ended or ui_blocking():
		return
	if event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if ended:
		_refresh_hud()
		return
	if phase == "countdown":
		countdown_left -= delta
		if hud != null:
			hud.set_countdown(countdown_left)
		if countdown_left <= 0.0:
			phase = "live"
			GameState.combat_enabled = true
			time_left = GameState.MATCH_SECONDS
			if hud != null:
				hud.set_countdown(-1.0)
	elif phase == "live":
		if not overtime:
			time_left = maxf(0.0, time_left - delta)
			if time_left <= 0.0 and _authority():
				_on_time_expired()
		sync_clock += delta
		if GameState.mode == "net" and NetworkManager.i_am_host() and sync_clock >= 0.5:
			sync_clock = 0.0
			NetworkManager.broadcast_scores(_string_map(kills), _string_map(deaths), time_left, overtime, phase)
	_refresh_hud()


func begin_countdown(seconds: float) -> void:
	if phase == "live" or ended:
		return
	phase = "countdown"
	countdown_left = seconds
	GameState.combat_enabled = false
	if hud != null:
		hud.set_countdown(countdown_left)


func apply_resume(payload: Dictionary) -> void:
	kills = _int_map(payload.get("kills", {}))
	deaths = _int_map(payload.get("deaths", {}))
	time_left = float(payload.get("time_left", GameState.MATCH_SECONDS))
	overtime = bool(payload.get("overtime", false))
	phase = str(payload.get("phase", "live"))
	GameState.combat_enabled = phase == "live"
	if hud != null:
		hud.set_countdown(-1.0 if phase != "countdown" else countdown_left)


func apply_remote_state(id: int, pos: Vector3, vel: Vector3, yaw: float, pitch: float, crouch: float, weapon_id: String, firing: bool) -> void:
	if not actors.has(id):
		return
	var actor = actors[id]
	if actor is Player and not actor.local_controlled:
		actor.apply_net_state(pos, vel, yaw, pitch, crouch, weapon_id, firing)


func resolve_remote_shot(peer_id: int, origin: Vector3, dirs: Array, weapon_id: String) -> void:
	if not _authority() or ended or phase != "live":
		return
	var actor = actors.get(peer_id)
	if actor == null or not actor.health.alive:
		return
	if not _allowed_weapon(peer_id, weapon_id):
		return
	if not NetworkManager.allow_shot(peer_id, weapon_id):
		return
	if not NetworkManager.origin_ok(peer_id, origin, actor.global_position):
		return
	var weapon := WeaponCatalog.get_weapon(weapon_id)
	var clean: Array = []
	var limit := weapon.pellets
	for dir_value in dirs:
		if clean.size() >= limit:
			break
		if dir_value is Vector3:
			clean.append((dir_value as Vector3).normalized())
	if clean.is_empty():
		return
	var hits := Combat.resolve(get_world_3d(), origin, clean, weapon, peer_id, Combat.exclude_of(actor))
	apply_hits(actor, weapon, hits, origin)


func apply_hits(attacker, weapon: WeaponData, hits: Array, origin: Vector3) -> void:
	var grouped := {}
	var points: Array = []
	var normals: Array = []
	var surfaces: Array = []
	var any_head := false
	var victim_id := -999
	for hit in hits:
		points.append(hit["point"])
		normals.append(hit["normal"])
		surfaces.append(str(hit["surface"]) if bool(hit["world"]) else "")
		var target = hit["actor"]
		if target == null:
			continue
		var id := int(target.actor_id)
		if not grouped.has(id):
			grouped[id] = {"actor": target, "damage": 0.0, "head": false}
		var amount := Combat.damage_amount(weapon, float(hit["distance"]), bool(hit["headshot"]))
		grouped[id]["damage"] = float(grouped[id]["damage"]) + amount
		if bool(hit["headshot"]):
			grouped[id]["head"] = true
			any_head = true
		victim_id = id
	for id in grouped.keys():
		var info: Dictionary = grouped[id]
		_damage_actor(info["actor"], float(info["damage"]), bool(info["head"]), int(attacker.actor_id), origin)
		if attacker is Player and attacker.local_controlled:
			attacker.weapon_rig.add_damage(float(info["damage"]))
	if GameState.mode == "net" and NetworkManager.i_am_host():
		NetworkManager.broadcast_fx(origin, points, normals, surfaces, int(attacker.actor_id), weapon.id, any_head, victim_id)
	elif attacker is Player and attacker.local_controlled and victim_id != -999:
		if hud != null:
			hud.mark_hit(any_head)
		attacker.weapon_rig.confirm_hit()
		if any_head:
			AudioManager.play_sfx("headshot", -2.0)


func apply_explosion(pos: Vector3, attacker_id: int, source: Node) -> void:
	for node in get_tree().get_nodes_in_group("explosive"):
		if node == source or not is_instance_valid(node):
			continue
		if node.global_position.distance_to(pos) <= 4.2 and node.has_method("take_damage"):
			node.take_damage(50.0, attacker_id)
	if not _authority() and GameState.mode == "net":
		return
	for id in actors.keys():
		var actor = actors[id]
		if not actor.health.alive:
			continue
		var dist: float = (actor as Node3D).global_position.distance_to(pos)
		if dist > 5.6:
			continue
		if not _line_clear(pos, actor.eye_position()):
			continue
		var amount := lerpf(96.0, 16.0, dist / 5.6)
		_damage_actor(actor, amount, false, attacker_id, pos)
		if actor is Player and actor.local_controlled:
			actor.add_trauma(0.75 * (1.0 - dist / 5.6))


func apply_remote_vitals(id: int, hp: float, alive: bool, attacker_id: int, headshot: bool, from_pos: Vector3) -> void:
	var actor = actors.get(id)
	if actor == null:
		return
	actor.health.force_state(hp, alive, attacker_id, headshot, from_pos)


func apply_scores(new_kills: Dictionary, new_deaths: Dictionary, new_time: float, new_overtime: bool, new_phase: String) -> void:
	if NetworkManager.i_am_host():
		return
	kills = _int_map(new_kills)
	deaths = _int_map(new_deaths)
	time_left = new_time
	overtime = new_overtime
	if new_phase == "end" and not ended:
		_finish(_leader_id())
		return
	elif phase != "end":
		phase = new_phase
		GameState.combat_enabled = phase == "live"


func notify_fx(attacker_id: int, headshot: bool, victim_id: int) -> void:
	if player != null and attacker_id == player.actor_id and victim_id != -999:
		if hud != null:
			hud.mark_hit(headshot)
		if player.weapon_rig != null:
			player.weapon_rig.confirm_hit()
		if headshot:
			AudioManager.play_sfx("headshot", -2.0)


func do_respawn(id: int, pos: Vector3, yaw: float) -> void:
	var actor = actors.get(id)
	if actor == null or ended:
		return
	actor.respawn_at(pos, yaw)
	if actor is Player and actor.local_controlled and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func finish_abandoned() -> void:
	if ended or not _authority():
		return
	_finish(_leader_id())


func remove_actor(id: int) -> void:
	var actor = actors.get(id)
	if actor == null:
		return
	actors.erase(id)
	if player == actor:
		player = null
	if is_instance_valid(actor):
		actor.queue_free()


func replace_actor(old_id: int, new_id: int) -> void:
	if not actors.has(old_id):
		return
	var actor = actors[old_id]
	actors.erase(old_id)
	actors[new_id] = actor
	actor.actor_id = new_id
	actor.name = "Actor%d" % new_id
	actor.set_multiplayer_authority(new_id)
	_move_stat(kills, old_id, new_id)
	_move_stat(deaths, old_id, new_id)


func break_named(node_name: String) -> void:
	if arena == null:
		return
	var node := arena.find_child(node_name, true, false)
	if node != null and is_instance_valid(node):
		node.queue_free()


func snapshot() -> Dictionary:
	return {
		"kills": _string_map(kills),
		"deaths": _string_map(deaths),
		"time_left": time_left,
		"overtime": overtime,
		"phase": phase,
	}


func score_for(id: int) -> Vector2:
	return Vector2(float(int(kills.get(id, 0))), float(int(deaths.get(id, 0))))


func _spawn_ai() -> void:
	var spawns_a: Array = arena.get_meta("spawns_a")
	var spawns_b: Array = arena.get_meta("spawns_b")
	player = _make_player(1, ProfileManager.username(), ProfileManager.skin(), true)
	player.global_position = spawns_a[0]
	player.yaw_angle = _yaw(spawns_a[0], spawns_b[0])
	player.rotation.y = player.yaw_angle
	bot = Bot.new()
	bot.actor_id = -2
	bot.display_name = GameState.bot_name
	bot.enemy = player
	bot.graph = arena.get_meta("nav")
	bot.match_director = self
	bot.name = "Bot"
	arena.add_child(bot)
	bot.global_position = spawns_b[0]
	bot.rotation.y = _yaw(spawns_b[0], spawns_a[0])
	actors[player.actor_id] = player
	actors[bot.actor_id] = bot
	_bind(player)
	_bind(bot)
	kills[player.actor_id] = 0
	kills[bot.actor_id] = 0
	deaths[player.actor_id] = 0
	deaths[bot.actor_id] = 0


func _spawn_roster() -> void:
	var roster: Array = GameState.roster
	var spawns_a: Array = arena.get_meta("spawns_a")
	var spawns_b: Array = arena.get_meta("spawns_b")
	var ordered: Array = roster.duplicate()
	ordered.sort_custom(func(a, b): return int(a["id"]) < int(b["id"]))
	for i in ordered.size():
		var entry: Dictionary = ordered[i]
		var id := int(entry["id"])
		var local := id == multiplayer.get_unique_id()
		var spawned := _make_player(id, str(entry.get("username", "PLAYER")), str(entry.get("skin", "night_ops")), local)
		var team := str(entry.get("team", "A"))
		spawned.set_meta("team", team)
		var side_a := team != "B"
		if team == "F" or team == "":
			side_a = i % 2 == 0
		var pool: Array = spawns_a if side_a else spawns_b
		var slot := 0
		for earlier in i:
			var previous: Dictionary = ordered[earlier]
			var previous_team := str(previous.get("team", ""))
			var previous_a := previous_team != "B"
			if previous_team == "F" or previous_team == "":
				previous_a = earlier % 2 == 0
			if previous_a == side_a:
				slot += 1
		var spot: Vector3 = pool[slot % pool.size()]
		var other: Vector3 = spawns_b[0] if side_a else spawns_a[0]
		spawned.global_position = spot
		spawned.yaw_angle = _yaw(spot, other)
		spawned.rotation.y = spawned.yaw_angle
		if local:
			player = spawned
			if spawned.weapon_rig != null:
				spawned.weapon_rig.slots[0]["id"] = str(entry.get("primary", ProfileManager.primary()))
				spawned.weapon_rig.slots[1]["id"] = str(entry.get("secondary", ProfileManager.secondary()))
				spawned.weapon_rig._load_slot(0, true)
		else:
			spawned.visual.attach_weapon(str(entry.get("primary", "ar_mk2")))
		actors[id] = spawned
		_bind(spawned)
		kills[id] = 0
		deaths[id] = 0


func _make_player(id: int, username: String, skin: String, local: bool) -> Player:
	var spawned := Player.new()
	spawned.actor_id = id
	spawned.display_name = username
	spawned.skin_id = skin
	spawned.local_controlled = local
	spawned.match_director = self
	spawned.name = "Actor%d" % id
	arena.add_child(spawned)
	if GameState.mode == "net":
		spawned.set_multiplayer_authority(id)
	return spawned


func _bind(actor) -> void:
	actor.health.died.connect(_on_died.bind(actor.actor_id))
	actor.health.damaged.connect(_on_damaged.bind(actor.actor_id))


func _on_died(attacker_id: int, victim_id: int) -> void:
	_present_death(victim_id, attacker_id)
	if GameState.mode == "net" and not NetworkManager.i_am_host():
		return
	if ended:
		return
	if attacker_id != victim_id and actors.has(attacker_id):
		kills[attacker_id] = int(kills.get(attacker_id, 0)) + 1
	deaths[victim_id] = int(deaths.get(victim_id, 0)) + 1
	AudioManager.play_sfx("elimination", -4.0)
	if hud != null:
		hud.push_kill(_name_of(attacker_id), _name_of(victim_id), attacker_id == player.actor_id if player != null else false)
	_sync_scores()
	if _score_limit_reached() or overtime:
		_finish(_leader_id())
		return
	_schedule_respawn(victim_id)


func _on_damaged(amount: float, headshot: bool, attacker_id: int, from_pos: Vector3, victim_id: int) -> void:
	if player == null or victim_id != player.actor_id:
		return
	player.add_trauma(0.22 if not headshot else 0.34)
	if hud != null:
		hud.show_damage(from_pos, player.global_position, player.yaw_angle)


func _present_death(victim_id: int, _attacker_id: int) -> void:
	var actor = actors.get(victim_id)
	if actor == null:
		return
	actor.set_combat_body(false)
	if actor.visual != null:
		actor.visual.set_motion(0.0, actor.crouch_blend, 0.0, true)
	if actor.nameplate != null:
		actor.nameplate.visible = false
	if actor is Player and actor.local_controlled:
		if actor.viewmodel != null:
			actor.viewmodel.visible = false
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _schedule_respawn(id: int) -> void:
	var timer := get_tree().create_timer(3.0)
	timer.timeout.connect(_respawn_actor.bind(id))


func _respawn_actor(id: int) -> void:
	if ended or not is_inside_tree():
		return
	if GameState.mode == "net":
		if NetworkManager.i_am_host():
			var pos := _spawn_for(id)
			NetworkManager.rpc_respawn.rpc(id, pos, _yaw_for(id, pos))
		return
	var pos := _spawn_for(id)
	do_respawn(id, pos, _yaw_for(id, pos))


func _damage_actor(actor, amount: float, headshot: bool, attacker_id: int, from_pos: Vector3) -> void:
	if actor == null or not actor.health.alive or actor.health.is_invulnerable():
		return
	if _friendly_fire(attacker_id, int(actor.actor_id)):
		return
	var hp := maxf(0.0, actor.health.hp - amount)
	var alive := hp > 0.0
	if GameState.mode == "net":
		if NetworkManager.i_am_host():
			NetworkManager.broadcast_vitals(int(actor.actor_id), hp, alive, attacker_id, headshot, from_pos)
	else:
		actor.health.apply_damage(amount, headshot, attacker_id, from_pos)


func _on_time_expired() -> void:
	var leader := _leader_id()
	var tied := _tied()
	if tied:
		overtime = true
		time_left = 0.0
		if hud != null:
			hud.set_overtime(true)
		_sync_scores()
		return
	_finish(leader)


func _score_limit_reached() -> bool:
	if _team_match():
		return _team_kills("A") >= GameState.SCORE_LIMIT or _team_kills("B") >= GameState.SCORE_LIMIT
	for id in kills.keys():
		if int(kills[id]) >= GameState.SCORE_LIMIT:
			return true
	return false


func _finish(id: int) -> void:
	if ended:
		return
	ended = true
	phase = "end"
	winner_id = id
	GameState.combat_enabled = false
	overtime = false
	_sync_scores()
	_record_profile()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if end_screen != null:
		end_screen.show_result(_result_text(), _result_stats(), id == _local_id())
	if GameState.mode != "net":
		get_tree().paused = true


func _record_profile() -> void:
	if recorded or player == null:
		return
	recorded = true
	var my_kills := int(kills.get(player.actor_id, 0))
	var my_deaths := int(deaths.get(player.actor_id, 0))
	var won := winner_id == player.actor_id
	var draw := winner_id == -999
	var xp := 50 + my_kills * 25
	if won:
		xp += 120
	elif draw:
		xp += 30
	ProfileManager.record_match(won, draw, my_kills, my_deaths, xp)


func _result_text() -> String:
	if winner_id == -999:
		return "DRAW"
	if player != null and winner_id == player.actor_id:
		return "VICTORY"
	return "DEFEAT"


func _result_stats() -> String:
	if player == null:
		return ""
	var my_kills := int(kills.get(player.actor_id, 0))
	var my_deaths := int(deaths.get(player.actor_id, 0))
	var fired := 0
	var hits := 0
	var dealt := 0.0
	if player.weapon_rig != null:
		fired = player.weapon_rig.shots_fired
		hits = player.weapon_rig.shots_hit
		dealt = player.weapon_rig.damage_dealt
	var accuracy := 0.0 if fired == 0 else (float(hits) / float(fired)) * 100.0
	return "Kills %d    Deaths %d\nAccuracy %.0f%%    Damage %.0f\nXP saved to your profile" % [my_kills, my_deaths, accuracy, dealt]


func _sync_scores() -> void:
	if GameState.mode == "net" and NetworkManager.i_am_host():
		NetworkManager.broadcast_scores(_string_map(kills), _string_map(deaths), time_left, overtime, "end" if ended else phase)


func _build_ui() -> void:
	hud = Hud.new()
	hud.name = "HUD"
	add_child(hud)
	if player != null and player.weapon_rig != null:
		player.weapon_rig.ammo_changed.connect(hud.set_ammo)
		player.weapon_rig._emit_ammo()
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	pause_menu.match_director = self
	add_child(pause_menu)
	end_screen = EndScreen.new()
	end_screen.name = "EndScreen"
	end_screen.match_director = self
	add_child(end_screen)


func _refresh_hud() -> void:
	if hud == null or player == null:
		return
	if _team_match():
		hud.set_score("ALPHA", _team_kills("A"), "BRAVO", _team_kills("B"), time_left, overtime)
	elif GameState.mode == "net" and MatchRules.normalize(GameState.ruleset) == "ffa":
		var best := -1
		var best_id := -999
		for id in kills.keys():
			if int(id) == player.actor_id:
				continue
			if int(kills[id]) > best:
				best = int(kills[id])
				best_id = int(id)
		hud.set_score("YOU", int(kills.get(player.actor_id, 0)), _name_of(best_id), maxi(best, 0), time_left, overtime)
	else:
		var enemy_id := _enemy_id()
		hud.set_score(_name_of(player.actor_id), int(kills.get(player.actor_id, 0)), _name_of(enemy_id), int(kills.get(enemy_id, 0)), time_left, overtime)
	hud.set_health(player.health.hp, player.health.max_hp)
	hud.set_spread(player.weapon_rig.spread_deg if player.weapon_rig != null else 0.2)
	hud.set_scope(player.weapon_rig != null and player.weapon_rig.weapon_id() == "sniper_longbow" and player.weapon_rig.ads > 0.82)
	hud.set_protected(player.health.is_invulnerable() and phase == "live")
	hud.show_fps = SettingsManager.b("show_fps")


func ui_blocking() -> bool:
	if pause_menu != null and pause_menu.visible:
		return true
	if end_screen != null and end_screen.visible:
		return true
	return false


func toggle_pause() -> void:
	if ended:
		return
	if GameState.mode == "net":
		pause_menu.toggle(false)
		return
	var paused := not get_tree().paused
	get_tree().paused = paused
	pause_menu.visible = paused
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED


func leave_match() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not ended:
		_abandon()
	NetworkManager.shutdown()
	AudioManager.play_music("menu")
	SceneFlow.goto_menu()


func rematch() -> void:
	get_tree().paused = false
	recorded = true
	if GameState.mode == "net":
		NetworkManager.request_rematch()
		return
	SceneFlow.goto_map()


func _abandon() -> void:
	if recorded or player == null:
		return
	recorded = true
	var my_kills := int(kills.get(player.actor_id, 0))
	var my_deaths := int(deaths.get(player.actor_id, 0))
	ProfileManager.record_match(false, false, my_kills, my_deaths, 20 + my_kills * 10)


func _spawn_for(id: int) -> Vector3:
	var spawns_a: Array = arena.get_meta("spawns_a")
	var spawns_b: Array = arena.get_meta("spawns_b")
	var mine: Array = spawns_a if _is_side_a(id) else spawns_b
	var other := _other_position(id)
	var best: Vector3 = mine[0]
	var best_d := -1.0
	for point in mine:
		var dist: float = (point as Vector3).distance_to(other)
		if dist > best_d:
			best_d = dist
			best = point
	return best + Vector3(0, 0.08, 0)


func _yaw_for(id: int, pos: Vector3) -> float:
	return _yaw(pos, _other_position(id))


func _other_position(id: int) -> Vector3:
	for other_id in actors.keys():
		if int(other_id) == id:
			continue
		var other = actors[other_id]
		if is_instance_valid(other):
			return other.global_position
	return Vector3.ZERO


func _is_side_a(id: int) -> bool:
	var team := _team_of(id)
	if team == "B":
		return false
	if team == "A":
		return true
	if GameState.mode != "net":
		return id == 1
	return id % 2 == 0


func _team_match() -> bool:
	return GameState.mode == "net" and MatchRules.uses_teams(GameState.ruleset)


func _team_of(id: int) -> String:
	var actor = actors.get(id)
	if actor != null and actor.has_meta("team"):
		return str(actor.get_meta("team"))
	for entry in GameState.roster:
		if int(entry.get("id", -1)) == id:
			return str(entry.get("team", ""))
	return ""


func _team_kills(team: String) -> int:
	var total := 0
	for id in kills.keys():
		if _team_of(int(id)) == team:
			total += int(kills[id])
	return total


func _friendly_fire(attacker_id: int, victim_id: int) -> bool:
	if not _team_match() or attacker_id == victim_id or attacker_id < 0:
		return false
	return MatchRules.same_team(_team_of(attacker_id), _team_of(victim_id), GameState.ruleset)


func _enemy_id() -> int:
	for id in actors.keys():
		if player == null or int(id) != player.actor_id:
			return int(id)
	return -999


func _local_id() -> int:
	return player.actor_id if player != null else 1


func _name_of(id: int) -> String:
	if id == -999:
		return ""
	var actor = actors.get(id)
	if actor != null:
		return str(actor.display_name)
	if id == -2:
		return GameState.bot_name
	return "PLAYER"


func _leader_id() -> int:
	if _team_match():
		var alpha := _team_kills("A")
		var bravo := _team_kills("B")
		if alpha == bravo:
			return -999
		var winner := "A" if alpha > bravo else "B"
		if player != null and _team_of(player.actor_id) == winner:
			return player.actor_id
		return -1
	var best := -1
	var best_id := -999
	var tie := false
	for id in kills.keys():
		var value := int(kills[id])
		if value > best:
			best = value
			best_id = int(id)
			tie = false
		elif value == best:
			tie = true
	if tie:
		return -999
	return best_id


func _tied() -> bool:
	return _leader_id() == -999


func _authority() -> bool:
	return GameState.mode != "net" or NetworkManager.i_am_host()


func _allowed_weapon(peer_id: int, weapon_id: String) -> bool:
	for entry in GameState.roster:
		if int(entry.get("id", -1)) == peer_id:
			return weapon_id == str(entry.get("primary", "")) or weapon_id == str(entry.get("secondary", ""))
	return WeaponCatalog.get_weapon(weapon_id) != null


func _line_clear(from: Vector3, to: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1
	return space.intersect_ray(query).is_empty()


func _string_map(source: Dictionary) -> Dictionary:
	var out := {}
	for key in source.keys():
		out[str(key)] = int(source[key])
	return out


func _int_map(source: Dictionary) -> Dictionary:
	var out := {}
	for key in source.keys():
		out[int(str(key))] = int(source[key])
	return out


func _move_stat(source: Dictionary, old_id: int, new_id: int) -> void:
	if source.has(old_id):
		source[new_id] = source[old_id]
		source.erase(old_id)


func _yaw(from: Vector3, to: Vector3) -> float:
	var dir := to - from
	return atan2(-dir.x, -dir.z)
