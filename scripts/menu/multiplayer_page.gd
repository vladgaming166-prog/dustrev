class_name MultiplayerPage
extends VBoxContainer

var status_label: Label
var browser_box: VBoxContainer
var create_box: VBoxContainer
var code_box: VBoxContainer
var lobby_box: VBoxContainer
var direct_box: VBoxContainer
var list_box: VBoxContainer
var search_edit: LineEdit
var mode_filter: OptionButton
var name_edit: LineEdit
var address_edit: LineEdit
var max_edit: LineEdit
var code_edit: LineEdit
var ip_edit: LineEdit
var port_edit: LineEdit
var direct_code: LineEdit
var lobby_body: VBoxContainer
var start_button: Button
var delete_button: Button
var map_hint: Label
var map_row: HBoxContainer
var connect_box: VBoxContainer
var connect_label: Label
var visibility := "private"
var ruleset := "duel"
var map_id := "dust"
var mode_buttons := {}
var vis_buttons := {}
var map_buttons := {}


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build()
	if not NetworkManager.lobby_changed.is_connected(_refresh):
		NetworkManager.lobby_changed.connect(_refresh)
	if not NetworkManager.status_message.is_connected(_set_status):
		NetworkManager.status_message.connect(_set_status)
	var directory := NetworkManager.directory
	if directory != null:
		if not directory.listed.is_connected(_on_listed):
			directory.listed.connect(_on_listed)
		if not directory.registered.is_connected(_on_registered):
			directory.registered.connect(_on_registered)
		if not directory.looked_up.is_connected(_on_lookup):
			directory.looked_up.connect(_on_lookup)
	_show_view("browser")
	_refresh()


func _build() -> void:
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 6)
	add_child(nav)
	for entry in [["SERVER BROWSER", "browser"], ["CREATE SERVER", "create"], ["JOIN WITH ROOM CODE", "code"]]:
		var button := Button.new()
		button.text = str(entry[0])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_show_view.bind(str(entry[1])))
		nav.add_child(button)
	var refresh := Button.new()
	refresh.text = "REFRESH"
	refresh.pressed.connect(_refresh_browser)
	nav.add_child(refresh)
	var back := Button.new()
	back.text = "BACK"
	back.pressed.connect(func() -> void:
		AudioManager.play_ui("ui_back")
		var shell := get_parent()
		while shell != null and not shell.has_method("_show_page"):
			shell = shell.get_parent()
		if shell != null:
			shell._show_page("main")
	)
	nav.add_child(back)
	status_label = UiKit.muted("")
	add_child(status_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 420)
	add_child(scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 8)
	scroll.add_child(stack)
	browser_box = _browser()
	create_box = _create()
	code_box = _code()
	lobby_box = _lobby()
	direct_box = _direct()
	connect_box = _connecting()
	for box in [browser_box, create_box, code_box, lobby_box, direct_box, connect_box]:
		stack.add_child(box)


func _browser() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(UiKit.section("PUBLIC SERVERS"))
	search_edit = LineEdit.new()
	search_edit.placeholder_text = "Search by server name"
	search_edit.text_changed.connect(func(_t: String) -> void: _refresh_browser())
	box.add_child(search_edit)
	mode_filter = OptionButton.new()
	for entry in [["any", "All modes"], ["duel", "1v1"], ["duo", "2v2"], ["stack", "2v1"], ["ffa", "Free For All"]]:
		mode_filter.add_item(str(entry[1]))
		mode_filter.set_item_metadata(mode_filter.item_count - 1, str(entry[0]))
	mode_filter.item_selected.connect(func(_i: int) -> void: _refresh_browser())
	box.add_child(mode_filter)
	list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 6)
	box.add_child(list_box)
	return box


func _create() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(UiKit.section("CREATE SERVER"))
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Server name"
	name_edit.max_length = 24
	box.add_child(name_edit)
	box.add_child(UiKit.muted("Visibility"))
	var vis := HBoxContainer.new()
	box.add_child(vis)
	for id in ["public", "private"]:
		var button := Button.new()
		button.text = id.to_upper()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_pick_visibility.bind(id))
		vis.add_child(button)
		vis_buttons[id] = button
	box.add_child(UiKit.muted("Game mode"))
	var modes := HBoxContainer.new()
	box.add_child(modes)
	for entry in [["duel", "1v1"], ["duo", "2v2"], ["stack", "2v1"], ["ffa", "FREE FOR ALL"]]:
		var button := Button.new()
		button.text = str(entry[1])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_pick_ruleset.bind(str(entry[0])))
		modes.add_child(button)
		mode_buttons[str(entry[0])] = button
	box.add_child(UiKit.muted("Arena"))
	var maps := HBoxContainer.new()
	box.add_child(maps)
	for entry in [["dust", "DUST ARENA"], ["neon", "NEON FACILITY"]]:
		var button := Button.new()
		button.text = str(entry[1])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_pick_map.bind(str(entry[0])))
		maps.add_child(button)
		map_buttons[str(entry[0])] = button
	max_edit = LineEdit.new()
	max_edit.placeholder_text = "Max players for Free For All (2-8)"
	max_edit.text = "8"
	box.add_child(max_edit)
	address_edit = LineEdit.new()
	address_edit.placeholder_text = "Address players use to reach this PC"
	var addresses := NetworkManager.local_ipv4s()
	if addresses.size() > 0:
		address_edit.text = addresses[0]
	box.add_child(address_edit)
	box.add_child(UiKit.muted("Public listing needs a Directory URL. The match still uses UDP 7777. Private servers stay out of the browser and use a room code."))
	var create := UiKit.button("CREATE SERVER")
	create.pressed.connect(_create_server)
	box.add_child(create)
	_paint_picks()
	return box


func _code() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(UiKit.section("PRIVATE ROOM"))
	code_edit = LineEdit.new()
	code_edit.placeholder_text = "6-character room code"
	code_edit.max_length = 6
	box.add_child(code_edit)
	var join := UiKit.button("JOIN")
	join.pressed.connect(_join_code)
	box.add_child(join)
	return box


func _lobby() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(UiKit.section("LOBBY"))
	lobby_body = VBoxContainer.new()
	lobby_body.add_theme_constant_override("separation", 4)
	box.add_child(lobby_body)
	var ready := UiKit.button("READY")
	ready.pressed.connect(func() -> void: NetworkManager.set_ready(true))
	box.add_child(ready)
	start_button = UiKit.button("START MATCH")
	start_button.pressed.connect(func() -> void: NetworkManager.start_match())
	box.add_child(start_button)
	delete_button = UiKit.button("DELETE SERVER")
	delete_button.pressed.connect(func() -> void: NetworkManager.delete_server())
	box.add_child(delete_button)
	var leave := UiKit.button("LEAVE")
	leave.pressed.connect(func() -> void:
		NetworkManager.shutdown()
		_show_view("browser")
		_set_status("Left the server.")
	)
	box.add_child(leave)
	map_hint = UiKit.muted("Change the arena before the match starts.")
	box.add_child(map_hint)
	map_row = HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 6)
	box.add_child(map_row)
	for entry in [["dust", "DUST ARENA"], ["neon", "NEON FACILITY"]]:
		var button := Button.new()
		button.text = str(entry[1])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(NetworkManager.set_lobby_map.bind(str(entry[0])))
		map_row.add_child(button)
	return box


func _connecting() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.add_child(UiKit.section("CONNECTING"))
	connect_label = UiKit.muted("Contacting the host.")
	box.add_child(connect_label)
	box.add_child(UiKit.muted("The match uses the host's UDP port. This screen stays up until the lobby accepts the join or the connection fails."))
	return box


func _direct() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(UiKit.section("DIRECT CONNECT"))
	box.add_child(UiKit.muted("Use this for LAN, or when you already know the host address. A room code is required for private servers. Leave it blank for a public server."))
	ip_edit = LineEdit.new()
	ip_edit.placeholder_text = "IP address"
	port_edit = LineEdit.new()
	port_edit.placeholder_text = "Port"
	port_edit.text = "7777"
	direct_code = LineEdit.new()
	direct_code.placeholder_text = "Room code"
	direct_code.max_length = 6
	box.add_child(ip_edit)
	box.add_child(port_edit)
	box.add_child(direct_code)
	var join := UiKit.button("JOIN MATCH")
	join.pressed.connect(_join_direct)
	box.add_child(join)
	return box


func _show_view(id: String) -> void:
	if NetworkManager.active and not NetworkManager.match_started and id != "lobby":
		id = "lobby"
	browser_box.visible = id == "browser"
	create_box.visible = id == "create"
	code_box.visible = id == "code"
	lobby_box.visible = id == "lobby"
	direct_box.visible = id == "browser" or id == "code"
	if connect_box != null:
		connect_box.visible = false
	if start_button != null:
		start_button.visible = NetworkManager.i_am_host()
	if delete_button != null:
		delete_button.visible = NetworkManager.i_am_host()
	if map_row != null:
		map_row.visible = NetworkManager.i_am_host()
	if map_hint != null:
		map_hint.visible = NetworkManager.i_am_host()
	if id == "browser":
		_refresh_browser()
	if id == "lobby":
		_fill_lobby()


func _refresh() -> void:
	if _is_connecting():
		return
	if NetworkManager.active and not NetworkManager.match_started:
		_show_view("lobby")
	elif lobby_box.visible:
		_fill_lobby()


func _refresh_browser() -> void:
	if list_box == null:
		return
	for child in list_box.get_children():
		child.queue_free()
	var note := DirectoryClient.offline_message()
	if note != "":
		list_box.add_child(UiKit.muted(note))
		return
	var mode := "any"
	if mode_filter != null and mode_filter.selected >= 0:
		mode = str(mode_filter.get_item_metadata(mode_filter.selected))
	var query := "" if search_edit == null else search_edit.text
	NetworkManager.directory.list_public(query, mode)


func _on_listed(rows: Array, error: String) -> void:
	if list_box == null or not browser_box.visible:
		return
	for child in list_box.get_children():
		child.queue_free()
	if error != "":
		list_box.add_child(UiKit.muted(error))
		return
	var mode := "any"
	if mode_filter != null and mode_filter.selected >= 0:
		mode = str(mode_filter.get_item_metadata(mode_filter.selected))
	var query := "" if search_edit == null else search_edit.text
	var shown: Array = DirectoryClient.visible_public(rows, query, mode)
	if shown.is_empty():
		list_box.add_child(UiKit.muted("No public servers are online."))
		return
	for row in shown:
		list_box.add_child(_server_row(row))


func _server_row(row: Dictionary) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	var players := int(row.get("players", 0))
	var maximum := int(row.get("max_players", 0))
	var state := str(row.get("status", "online")).to_upper()
	if maximum > 0 and players >= maximum:
		state = "FULL"
	var text := "%s    %s    %d/%d    %s    %s" % [str(row.get("name", "SERVER")), MatchRules.label(str(row.get("mode", "duel"))), players, maximum, state, str(row.get("host", ""))]
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	var join := Button.new()
	var allowed := DirectoryClient.join_allowed(row)
	join.text = "JOIN" if allowed else "FULL"
	join.disabled = not allowed
	join.pressed.connect(_join_listed.bind(row))
	line.add_child(join)
	return line


func _join_listed(row: Dictionary) -> void:
	if not DirectoryClient.join_allowed(row):
		_set_status("That server is full or offline.")
		return
	_set_status("Connecting to %s..." % str(row.get("name", "server")))
	NetworkManager.join_game(str(row.get("host", "")), int(row.get("port", 7777)), "")


func _create_server() -> void:
	var server_name := name_edit.text.strip_edges()
	if server_name.length() < 3:
		_set_status("Server name must be 3 to 24 characters.")
		return
	var maximum := MatchRules.maximum(ruleset)
	if ruleset == "ffa":
		maximum = clampi(int(max_edit.text), 2, 8)
	var host := address_edit.text.strip_edges()
	if host == "":
		_set_status("Enter the address other players should use.")
		return
	NetworkManager.host_session(server_name, visibility, ruleset, map_id, maximum, host)


func _on_registered(ok: bool, _info: Dictionary, error: String) -> void:
	if ok:
		_set_status(NetworkManager.status if NetworkManager.status != "" else "Server registered.")
	elif error != "":
		_set_status(error)
	_refresh()


func _join_code() -> void:
	var code := code_edit.text.strip_edges().to_upper()
	if code.length() != 6:
		_set_status("Enter the 6-character room code.")
		return
	if DirectoryClient.offline_message() != "":
		_set_status(DirectoryClient.offline_message())
		return
	_set_status("Looking up room %s..." % code)
	NetworkManager.directory.lookup(code)


func _on_lookup(ok: bool, info: Dictionary, error: String) -> void:
	if not ok:
		_set_status(error if error != "" else "That room code is not online.")
		return
	if str(info.get("visibility", "")) == "public":
		_set_status("That code belongs to a public server. Join it from the browser.")
		return
	NetworkManager.join_game(str(info.get("host", "")), int(info.get("port", 7777)), str(info.get("code", code_edit.text)))


func _join_direct() -> void:
	var ip := ip_edit.text.strip_edges()
	var port := int(port_edit.text)
	var code := direct_code.text.strip_edges().to_upper()
	if ip == "" or port < 1 or port > 65535:
		_set_status("Enter an IP address and a port.")
		return
	if code != "" and code.length() != 6:
		_set_status("A room code is 6 characters, or blank for a public server.")
		return
	NetworkManager.join_game(ip, port, code)


func _fill_lobby() -> void:
	if lobby_body == null:
		return
	for child in lobby_body.get_children():
		child.queue_free()
	var code := NetworkManager.room_code if GameState.visibility != "public" else "Public, no code"
	lobby_body.add_child(UiKit.muted("%s    %s    %s" % [GameState.server_name, MatchRules.label(GameState.ruleset), code]))
	lobby_body.add_child(UiKit.muted("Map %s    %d/%d players" % [GameState.map_id.to_upper(), NetworkManager.lobby_rows.size(), GameState.max_players]))
	for row in NetworkManager.lobby_rows:
		if not (row is Dictionary):
			continue
		var info: Dictionary = row
		var line := HBoxContainer.new()
		var host_mark := "  HOST" if bool(info.get("host_player", false)) else ""
		var ready := "READY" if bool(info.get("ready", false)) else "NOT READY"
		var team := str(info.get("team", ""))
		var label := Label.new()
		label.text = "%s    %s    %s%s" % [str(info.get("username", "PLAYER")), team, ready, host_mark]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		var peer_id := int(info.get("id", 0))
		if NetworkManager.i_am_host() and peer_id != multiplayer.get_unique_id():
			var kick := Button.new()
			kick.text = "REMOVE"
			kick.pressed.connect(NetworkManager.kick_peer.bind(peer_id))
			line.add_child(kick)
		lobby_body.add_child(line)


func _pick_visibility(id: String) -> void:
	visibility = id
	_paint_picks()


func _pick_ruleset(id: String) -> void:
	ruleset = id
	_paint_picks()


func _pick_map(id: String) -> void:
	map_id = id
	_paint_picks()


func _paint_picks() -> void:
	for id in vis_buttons.keys():
		vis_buttons[id].modulate = Color(0.7, 1.0, 0.84) if id == visibility else Color(0.7, 0.74, 0.72)
	for id in mode_buttons.keys():
		mode_buttons[id].modulate = Color(0.7, 1.0, 0.84) if id == ruleset else Color(0.7, 0.74, 0.72)
	for id in map_buttons.keys():
		map_buttons[id].modulate = Color(0.7, 1.0, 0.84) if id == map_id else Color(0.7, 0.74, 0.72)
	if max_edit != null:
		max_edit.editable = ruleset == "ffa"


func _set_status(text: String) -> void:
	if status_label != null:
		status_label.text = text
	if connect_box == null:
		return
	if _is_connecting():
		browser_box.visible = false
		create_box.visible = false
		code_box.visible = false
		lobby_box.visible = false
		direct_box.visible = false
		connect_box.visible = true
		if connect_label != null:
			connect_label.text = text
		return
	if connect_box.visible:
		connect_box.visible = false
		if NetworkManager.active and not NetworkManager.match_started:
			_show_view("lobby")
		else:
			_show_view("browser")


func _is_connecting() -> bool:
	if status_label == null:
		return false
	var text := status_label.text
	return text.begins_with("Connecting") or text.begins_with("Checking room") or text.begins_with("Looking up")
