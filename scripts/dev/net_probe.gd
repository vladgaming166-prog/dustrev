extends Node

var role := ""
var armed := false
var started_ms := 0


func _ready() -> void:
	if has_meta("probe_role"):
		_arm(str(get_meta("probe_role")))
		return
	call_deferred("_spawn_watcher")


func _spawn_watcher() -> void:
	var args := OS.get_cmdline_user_args()
	var picked := "host" if args.has("--probe-host") else "join"
	var watcher := Node.new()
	watcher.name = "ProbeWatch"
	watcher.set_script(load("res://scripts/dev/net_probe.gd"))
	watcher.set_meta("probe_role", picked)
	get_tree().root.add_child(watcher)


func _arm(picked: String) -> void:
	role = picked
	armed = true
	started_ms = Time.get_ticks_msec()
	SettingsManager.data["directory_url"] = "http://127.0.0.1:8787"
	ProfileManager.data["username"] = "ProbeHost" if role == "host" else "ProbeJoin"
	NetworkManager.lobby_changed.connect(_on_lobby)
	NetworkManager.status_message.connect(func(text: String) -> void:
		print("PROBE STATUS ", role, " ", text)
	)
	if role == "host":
		NetworkManager.host_session("Probe Match", "public", "duel", "dust", 2, "127.0.0.1")
		NetworkManager.set_ready(true)
		print("PROBE HOST CODE ", NetworkManager.room_code)
	else:
		var timer := Timer.new()
		timer.one_shot = true
		timer.wait_time = 0.8
		timer.timeout.connect(func() -> void:
			if not armed:
				return
			print("PROBE JOIN START")
			NetworkManager.join_game("127.0.0.1", 7777, "")
		)
		add_child(timer)
		timer.start()


func _on_lobby() -> void:
	if not armed:
		return
	print("PROBE LOBBY ", role, " ", NetworkManager.lobby_rows.size())
	if role != "host" and NetworkManager.active and not NetworkManager.match_started:
		NetworkManager.set_ready(true)
	if role != "host" or NetworkManager.lobby_rows.size() < 2:
		return
	for row in NetworkManager.lobby_rows:
		if not (row is Dictionary) or not bool(row.get("ready", false)):
			return
	if NetworkManager.match_started:
		return
	print("PROBE START")
	NetworkManager.start_match()


func _process(_delta: float) -> void:
	if not armed:
		return
	if Time.get_ticks_msec() - started_ms > 25000:
		print("PROBE TIMEOUT ", role)
		_finish(1)
		return
	var matches := get_tree().get_nodes_in_group("match")
	if matches.is_empty():
		return
	var director = matches[0]
	var count := 0
	if director != null and "actors" in director:
		count = director.actors.size()
	if count >= 2:
		print("PROBE MATCH OK ", role, " ", count)
		_finish(0)


func _finish(code: int) -> void:
	if not armed:
		return
	armed = false
	NetworkManager.shutdown()
	get_tree().quit(code)
