extends Node

var failures: Array[String] = []


func _ready() -> void:
	_check("username rejects spaces", not ProfileManager.valid_username("no spaces"))
	_check("username rejects short", not ProfileManager.valid_username("ab"))
	_check("username accepts callsign", ProfileManager.valid_username("Dust_Rev-1"))
	var backup: Dictionary = SettingsManager.data.duplicate(true)
	SettingsManager.set_value("fov", 101.0)
	SettingsManager.load_settings()
	_check("settings roundtrip", absf(SettingsManager.f("fov") - 101.0) < 0.01)
	SettingsManager.data = backup
	SettingsManager.save_settings()
	SettingsManager.apply_runtime()
	var code := NetworkManager._make_code()
	_check("room code length", code.length() == 6)
	for id in WeaponCatalog.ids():
		var mesh := WeaponMeshFactory.build(id)
		var parts: Dictionary = mesh.get_meta("parts")
		_check(id + " has mag", parts.has("mag"))
		_check(id + " has action", parts.has("action"))
		_check(id + " has muzzle", mesh.has_meta("muzzle"))
		mesh.free()
	await _nav_case("dust")
	await _nav_case("neon")
	await _combat_case()
	await _movement_case()
	await _menu_case()
	await _match_smoke()
	if failures.is_empty():
		print("DUSTREV VALIDATE OK")
		get_tree().quit(0)
	else:
		for line in failures:
			push_error(line)
		print("DUSTREV VALIDATE FAILED %d" % failures.size())
		get_tree().quit(1)


func _nav_case(which: String) -> void:
	var root := Node3D.new()
	add_child(root)
	if which == "neon":
		NeonFacility.build(root)
	else:
		DustArena.build(root)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var graph := NavGraph.build_from_space(root.get_world_3d().direct_space_state, root.get_meta("nav_bounds_min"), root.get_meta("nav_bounds_max"), 4.0)
	var links := 0
	for row in graph.links:
		links += row.size()
	_check(which + " nav points", graph.points.size() >= 8)
	_check(which + " nav links", links > 0)
	var spawns_a: Array = root.get_meta("spawns_a")
	var spawns_b: Array = root.get_meta("spawns_b")
	_check(which + " spawns", spawns_a.size() >= 2 and spawns_b.size() >= 2)
	root.queue_free()
	await get_tree().process_frame


func _combat_case() -> void:
	var root := Node3D.new()
	add_child(root)
	LevelKit.box(root, Vector3(0, -0.5, 0), Vector3(30, 1, 30), Materials.concrete(), "concrete")
	var dummy := Actor.new()
	dummy.actor_id = 9
	dummy.display_name = "TARGET"
	root.add_child(dummy)
	dummy.global_position = Vector3(0, 0.05, -3)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var weapon := WeaponCatalog.get_weapon("ar_mk2")
	var hits := Combat.resolve(root.get_world_3d(), Vector3(0, 1.5, 1.2), [Vector3(0, 0, -1)], weapon, 1, [])
	var struck := false
	for hit in hits:
		if hit["actor"] == dummy:
			struck = true
	_check("hitscan finds hurtbox", struck)
	var before := dummy.health.hp
	dummy.health.apply_damage(40.0, true, 1, Vector3(0, 1.5, 1.2))
	_check("damage lowers hp", dummy.health.hp < before)
	root.queue_free()
	await get_tree().process_frame


func _movement_case() -> void:
	var root := Node3D.new()
	add_child(root)
	LevelKit.box(root, Vector3(0, -0.5, 0), Vector3(40, 1, 40), Materials.concrete(), "concrete")
	await get_tree().physics_frame
	var player := Player.new()
	player.actor_id = 3
	player.use_forced_wish = true
	player.forced_wish = Vector3(0, 0, -1)
	player.local_controlled = true
	root.add_child(player)
	player.global_position = Vector3(0, 0.1, 0)
	await get_tree().physics_frame
	var start := player.global_position
	for _i in 25:
		await get_tree().physics_frame
	_check("player moves", start.distance_to(player.global_position) > 0.45)
	GameState.difficulty = "normal"
	GameState.combat_enabled = true
	var bot := Bot.new()
	bot.actor_id = -2
	bot.enemy = player
	root.add_child(bot)
	bot.global_position = Vector3(0, 0.1, 8)
	await get_tree().physics_frame
	var bot_start := bot.global_position
	for _i in 40:
		await get_tree().physics_frame
	_check("bot moves", bot_start.distance_to(bot.global_position) > 0.2)
	GameState.combat_enabled = false
	root.queue_free()
	await get_tree().process_frame


func _menu_case() -> void:
	var packed: PackedScene = load("res://scenes/menu/menu_shell.tscn")
	var menu: Node = packed.instantiate()
	add_child(menu)
	await get_tree().process_frame
	var needed := ["PLAY", "MULTIPLAYER", "LOCKER", "SETTINGS", "PROFILE", "QUIT"]
	_check("duel cap", MatchRules.maximum("duel") == 2 and MatchRules.minimum("duel") == 2)
	_check("duo size", MatchRules.maximum("duo") == 4 and MatchRules.minimum("duo") == 4)
	_check("stack size", MatchRules.maximum("stack") == 3 and MatchRules.minimum("stack") == 3)
	_check("ffa cap", MatchRules.maximum("ffa") == 8 and MatchRules.minimum("ffa") == 2)
	var counts := {"A": 0, "B": 0}
	var first := MatchRules.assign_team("stack", counts)
	counts[first] = int(counts[first]) + 1
	var second := MatchRules.assign_team("stack", counts)
	counts[second] = int(counts[second]) + 1
	var third := MatchRules.assign_team("stack", counts)
	_check("2v1 teams", first == "A" and second == "A" and third == "B")
	_check("ffa team", MatchRules.assign_team("ffa", counts) == "F")
	var hidden: Array = DirectoryClient.visible_public([{"name": "Secret", "visibility": "private", "mode": "duel", "status": "online", "players": 1, "max_players": 2, "last_seen": 0}], "", "any")
	_check("private hidden", hidden.is_empty())
	var full: Dictionary = {"visibility": "public", "status": "online", "players": 2, "max_players": 2, "host": "127.0.0.1", "port": 7777, "last_seen": 0}
	_check("full server blocked", not DirectoryClient.join_allowed(full))
	_check("directory offline message", DirectoryClient.offline_message() != "")
	for text in needed:
		var found := false
		for node in menu.find_children("*", "Button", true, false):
			if str(node.text).strip_edges() == text:
				found = true
		_check("menu " + text, found)
	menu.queue_free()


func _match_smoke() -> void:
	GameState.mode = "ai"
	GameState.difficulty = "normal"
	GameState.map_id = "dust"
	GameState.reset_combat()
	var packed: PackedScene = load("res://scenes/maps/dust_arena.tscn")
	var arena: Node = packed.instantiate()
	add_child(arena)
	var director: Node = null
	for _i in 400:
		await get_tree().physics_frame
		director = arena.get_node_or_null("Match")
		if director != null and GameState.combat_enabled:
			break
	_check("match starts", director != null and GameState.combat_enabled)
	var player := arena.find_child("Actor1", true, false) as Node3D
	var bot := arena.find_child("Bot", true, false) as Node3D
	_check("match actors", player != null and bot != null)
	for _i in 90:
		await get_tree().physics_frame
	var moved := false
	if player != null and bot != null:
		moved = player.global_position.distance_to(Vector3(-20, 0.08, -6)) > 0.05 or bot.global_position.distance_to(Vector3(20, 0.08, 6)) > 0.3
	_check("arena fight moves", moved)
	get_tree().paused = false
	arena.queue_free()
	await get_tree().process_frame


func _check(name: String, ok: bool) -> void:
	if ok:
		print("OK  ", name)
	else:
		failures.append("FAIL " + name)
		print("FAIL  ", name)
