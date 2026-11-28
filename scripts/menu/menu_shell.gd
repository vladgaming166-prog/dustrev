extends Node3D

var pages := {}
var current := ""
var card: PanelContainer
var difficulty := "normal"
var chosen_map := "dust"
var preview_pivot: Node3D
var preview_character: CharacterVisual
var preview_viewport: SubViewport
var dragging := false
var showcase: Node3D
var showcase_time := 0.0
var showcase_index := 0
var camera: Camera3D
var status_label: Label
var code_label: Label
var address_label: Label
var ip_edit: LineEdit
var port_edit: LineEdit
var room_edit: LineEdit
var user_edit: LineEdit
var user_error: Label
var profile_body: Label
var diff_buttons := {}
var map_buttons := {}
var skin_buttons := {}
var weapon_rows := {}


func _ready() -> void:
	_build_world()
	_build_ui()
	AudioManager.play_music("menu")
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	NetworkManager.lobby_changed.connect(_refresh_lobby)
	NetworkManager.status_message.connect(_set_status)
	if ProfileManager.has_username():
		_show_page("main")
	else:
		_show_page("username")


func _process(delta: float) -> void:
	showcase_time += delta
	if showcase != null:
		showcase.rotation.y += delta * 0.45
		showcase.position.y = 1.05 + sin(showcase_time * 1.2) * 0.04
	if showcase_time > 7.0:
		showcase_time = 0.0
		var ids := WeaponCatalog.ids()
		showcase_index = (showcase_index + 1) % ids.size()
		_set_showcase(str(ids[showcase_index]))
	if camera != null:
		var t := Time.get_ticks_msec() / 1000.0
		camera.position = Vector3(sin(t * 0.13) * 1.55, 1.42 + sin(t * 0.21) * 0.06, 3.25)
		camera.look_at(Vector3(0, 1.05, 0))


func _build_world() -> void:
	EnvironmentSetup.build(self, "menu")
	LevelKit.box(self, Vector3(0, -0.5, 0), Vector3(24, 1, 18), Materials.panel(Color(0.35, 0.38, 0.37)), "metal")
	LevelKit.box(self, Vector3(0, 0.15, 0), Vector3(1.4, 0.3, 1.4), Materials.metal(Color(0.2, 0.22, 0.21)), "metal")
	LevelKit.neon_strip(self, Vector3(0, 0.32, 0), Vector3(1.5, 0.03, 0.04))
	LevelKit.omni(self, Vector3(-1.4, 1.8, 1.2), Color(0.3, 1.0, 0.6), 3.0, 6.0)
	LevelKit.omni(self, Vector3(1.6, 1.5, -0.8), Color(0.75, 0.9, 0.85), 1.6, 5.0)
	LevelKit.dust(self, Vector3(0, 1.6, 0))
	showcase = Node3D.new()
	showcase.position = Vector3(0, 1.05, 0)
	add_child(showcase)
	_set_showcase("ar_mk2")
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 48.0
	add_child(camera)
	if SettingsManager.b("cinematic_dof"):
		var attributes := CameraAttributesPractical.new()
		attributes.dof_blur_far_enabled = true
		attributes.dof_blur_far_distance = 7.5
		attributes.dof_blur_far_transition = 4.0
		attributes.dof_blur_amount = 0.06
		camera.attributes = attributes


func _set_showcase(id: String) -> void:
	if showcase == null:
		return
	for child in showcase.get_children():
		child.queue_free()
	var mesh := WeaponMeshFactory.build(id, 1.35)
	mesh.rotation.y = PI
	showcase.add_child(mesh)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var full := Control.new()
	full.set_anchors_preset(Control.PRESET_FULL_RECT)
	full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full.theme = UiKit.theme()
	layer.add_child(full)
	card = PanelContainer.new()
	card.anchor_left = 0.0
	card.anchor_top = 0.0
	card.anchor_right = 0.0
	card.anchor_bottom = 1.0
	card.offset_left = 36.0
	card.offset_top = 36.0
	card.offset_right = 560.0
	card.offset_bottom = -36.0
	card.add_theme_stylebox_override("panel", UiKit.panel())
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	full.add_child(card)
	var margin := MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(margin)
	var stack := VBoxContainer.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 10)
	margin.add_child(stack)
	stack.add_child(UiKit.title("DUSTREV", 46))
	stack.add_child(UiKit.muted("1v1 arena. First to 10."))
	pages["username"] = _page_username()
	pages["main"] = _page_main()
	pages["play"] = _page_play()
	pages["locker"] = _page_locker()
	pages["settings"] = _page_settings()
	pages["profile"] = _page_profile()
	for page in pages.values():
		page.visible = false
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stack.add_child(page)
	call_deferred("_finish_preview")


func _finish_preview() -> void:
	if preview_character == null:
		return
	preview_character.apply_skin(ProfileManager.skin())
	preview_character.attach_weapon(ProfileManager.primary())


func _page_username() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.add_child(UiKit.section("CHOOSE A USERNAME"))
	box.add_child(UiKit.muted("3 to 16 characters. Letters, numbers, underscore, and hyphen."))
	user_edit = LineEdit.new()
	user_edit.placeholder_text = "OPERATIVE"
	user_edit.max_length = 16
	user_edit.text_submitted.connect(func(_text: String) -> void: _save_username())
	box.add_child(user_edit)
	user_error = UiKit.muted("")
	user_error.add_theme_color_override("font_color", Color("ff8d98"))
	box.add_child(user_error)
	var go := UiKit.button("CONTINUE")
	go.pressed.connect(_save_username)
	box.add_child(go)
	return box


func _page_main() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	for entry in [["PLAY", "play"], ["LOCKER", "locker"], ["SETTINGS", "settings"], ["PROFILE", "profile"]]:
		var button := UiKit.button(str(entry[0]))
		button.pressed.connect(_show_page.bind(str(entry[1])))
		box.add_child(button)
	var quit := UiKit.button("QUIT")
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)
	return box


func _page_play() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.add_child(UiKit.section("DIFFICULTY"))
	var diffs := HBoxContainer.new()
	box.add_child(diffs)
	for id in ["easy", "normal", "hard", "insane"]:
		var button := Button.new()
		button.text = id.to_upper()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_pick_difficulty.bind(id))
		diffs.add_child(button)
		diff_buttons[id] = button
	box.add_child(UiKit.section("ARENA"))
	var maps := HBoxContainer.new()
	box.add_child(maps)
	for entry in [["dust", "DUST ARENA"], ["neon", "NEON FACILITY"]]:
		var button := Button.new()
		button.text = str(entry[1])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_pick_map.bind(str(entry[0])))
		maps.add_child(button)
		map_buttons[str(entry[0])] = button
	var start := UiKit.button("START MATCH")
	start.pressed.connect(_start_ai)
	box.add_child(start)
	box.add_child(UiKit.section("LAN 1V1"))
	var host := UiKit.button("HOST MATCH")
	host.pressed.connect(_host)
	box.add_child(host)
	code_label = UiKit.muted("Room code  —")
	address_label = UiKit.muted("Address  —")
	box.add_child(code_label)
	box.add_child(address_label)
	ip_edit = LineEdit.new()
	ip_edit.placeholder_text = "IP address"
	port_edit = LineEdit.new()
	port_edit.placeholder_text = "Port"
	port_edit.text = "7777"
	room_edit = LineEdit.new()
	room_edit.placeholder_text = "Room code"
	room_edit.max_length = 6
	box.add_child(ip_edit)
	box.add_child(port_edit)
	box.add_child(room_edit)
	var join := UiKit.button("JOIN MATCH")
	join.pressed.connect(_join)
	box.add_child(join)
	status_label = UiKit.muted("AI matches run on this PC. LAN uses UDP port 7777.")
	box.add_child(status_label)
	box.add_child(_back())
	_paint_picks()
	return box


func _page_locker() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var view_holder := SubViewportContainer.new()
	view_holder.custom_minimum_size = Vector2(240, 320)
	view_holder.stretch = true
	view_holder.gui_input.connect(_preview_input)
	row.add_child(view_holder)
	preview_viewport = SubViewport.new()
	preview_viewport.own_world_3d = true
	preview_viewport.transparent_bg = true
	preview_viewport.size = Vector2i(480, 640)
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view_holder.add_child(preview_viewport)
	var world := Node3D.new()
	preview_viewport.add_child(world)
	EnvironmentSetup.build(world, "menu")
	LevelKit.box(world, Vector3(0, -0.5, 0), Vector3(8, 1, 8), Materials.metal(Color(0.16, 0.17, 0.17)), "metal")
	preview_pivot = Node3D.new()
	world.add_child(preview_pivot)
	preview_character = CharacterVisual.new()
	preview_character.skin_id = ProfileManager.skin()
	preview_pivot.add_child(preview_character)
	preview_character.attach_weapon(ProfileManager.primary())
	var view_cam := Camera3D.new()
	view_cam.current = true
	view_cam.look_at_from_position(Vector3(1.15, 1.25, 2.35), Vector3(0, 0.95, 0))
	world.add_child(view_cam)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	row.add_child(list)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(220, 280)
	list.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)
	inner.add_child(UiKit.section("OPERATOR"))
	for skin in SkinCatalog.all():
		var button := Button.new()
		button.text = str(skin["name"])
		button.tooltip_text = str(skin["blurb"])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_equip_skin.bind(str(skin["id"])))
		inner.add_child(button)
		skin_buttons[str(skin["id"])] = button
	inner.add_child(UiKit.section("WEAPONS"))
	for weapon in WeaponCatalog.all():
		var weapon_row := HBoxContainer.new()
		var name := Label.new()
		name.text = "%s" % weapon.display_name
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		weapon_row.add_child(name)
		var primary := Button.new()
		primary.text = "1"
		primary.tooltip_text = "Equip as primary"
		primary.pressed.connect(_equip_weapon.bind(weapon.id, true))
		var secondary := Button.new()
		secondary.text = "2"
		secondary.tooltip_text = "Equip as secondary"
		secondary.pressed.connect(_equip_weapon.bind(weapon.id, false))
		weapon_row.add_child(primary)
		weapon_row.add_child(secondary)
		inner.add_child(weapon_row)
		weapon_rows[weapon.id] = {"primary": primary, "secondary": secondary, "label": name}
	var inspect := UiKit.button("INSPECT")
	inspect.pressed.connect(_inspect)
	list.add_child(inspect)
	list.add_child(UiKit.muted("Drag the figure to turn it. 1 equips primary, 2 equips secondary."))
	box.add_child(_back())
	_paint_loadout()
	return box


func _page_settings() -> Control:
	var box := VBoxContainer.new()
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel := SettingsPanel.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(panel)
	box.add_child(_back())
	return box


func _page_profile() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.add_child(UiKit.section("PROFILE"))
	profile_body = UiKit.muted("")
	profile_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(profile_body)
	box.add_child(_back())
	return box


func _back() -> Button:
	var button := UiKit.button("BACK")
	button.pressed.connect(func() -> void:
		AudioManager.play_ui("ui_back")
		_show_page("main")
	)
	return button


func _show_page(id: String) -> void:
	current = id
	for key in pages.keys():
		pages[key].visible = key == id
	if id == "locker":
		card.offset_right = 980
		if preview_viewport != null:
			preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_paint_loadout()
	else:
		card.offset_right = 560
		if preview_viewport != null:
			preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if id == "profile":
		_fill_profile()
	if id == "play":
		_refresh_lobby()
	var page: Control = pages[id]
	page.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(page, "modulate:a", 1.0, 0.22)


func _save_username() -> void:
	var value := user_edit.text.strip_edges()
	if not ProfileManager.set_username(value):
		user_error.text = "Use 3–16 letters, numbers, _ or -."
		return
	user_error.text = ""
	_show_page("main")


func _pick_difficulty(id: String) -> void:
	difficulty = id
	_paint_picks()


func _pick_map(id: String) -> void:
	chosen_map = id
	_paint_picks()


func _paint_picks() -> void:
	for id in diff_buttons.keys():
		diff_buttons[id].modulate = Color(0.7, 1.0, 0.84) if id == difficulty else Color(0.7, 0.74, 0.72)
	for id in map_buttons.keys():
		map_buttons[id].modulate = Color(0.7, 1.0, 0.84) if id == chosen_map else Color(0.7, 0.74, 0.72)


func _start_ai() -> void:
	NetworkManager.shutdown()
	GameState.mode = "ai"
	GameState.difficulty = difficulty
	GameState.map_id = chosen_map
	GameState.reset_combat()
	SceneFlow.goto_map()


func _host() -> void:
	if not ProfileManager.has_username():
		_show_page("username")
		return
	GameState.map_id = chosen_map
	NetworkManager.host_listen()
	_refresh_lobby()


func _join() -> void:
	if not ProfileManager.has_username():
		_show_page("username")
		return
	var ip := ip_edit.text.strip_edges()
	var port := int(port_edit.text)
	var code := room_edit.text.strip_edges()
	if ip == "" or port < 1 or port > 65535 or code.length() != 6:
		_set_status("Enter an IP, a port, and a 6-character room code.")
		return
	NetworkManager.join_game(ip, port, code)


func _refresh_lobby() -> void:
	if code_label == null:
		return
	var code := NetworkManager.room_code
	code_label.text = "Room code  %s" % (code if code != "" else "—")
	var addresses := NetworkManager.local_ipv4s()
	address_label.text = "Your address  %s" % (", ".join(addresses) if addresses.size() > 0 else "this PC")
	if NetworkManager.status != "":
		status_label.text = NetworkManager.status


func _set_status(text: String) -> void:
	if status_label != null:
		status_label.text = text


func _equip_skin(id: String) -> void:
	ProfileManager.set_skin(id)
	if preview_character != null:
		preview_character.apply_skin(id)
	_paint_loadout()


func _equip_weapon(id: String, primary: bool) -> void:
	if primary:
		ProfileManager.set_primary(id)
		if preview_character != null:
			preview_character.attach_weapon(id)
	else:
		ProfileManager.set_secondary(id)
	_paint_loadout()


func _paint_loadout() -> void:
	var skin := ProfileManager.skin()
	for id in skin_buttons.keys():
		skin_buttons[id].modulate = Color(0.7, 1.0, 0.84) if id == skin else Color.WHITE
	for id in weapon_rows.keys():
		var row: Dictionary = weapon_rows[id]
		row["primary"].modulate = Color(0.55, 1.0, 0.75) if id == ProfileManager.primary() else Color.WHITE
		row["secondary"].modulate = Color(0.55, 1.0, 0.75) if id == ProfileManager.secondary() else Color.WHITE


func _inspect() -> void:
	if preview_character != null:
		preview_character.set_motion(0.0, 0.0, 1.0, false)
		preview_character.kick_weapon()
	if showcase != null:
		showcase.rotation.x = -0.25


func _preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
	elif event is InputEventMouseMotion and dragging and preview_pivot != null:
		preview_pivot.rotation.y -= event.relative.x * 0.012
		preview_pivot.rotation.x = clampf(preview_pivot.rotation.x - event.relative.y * 0.006, -0.45, 0.35)


func _fill_profile() -> void:
	if profile_body == null:
		return
	var kd := ProfileManager.kd()
	profile_body.text = "Username    %s\nLevel    %d     XP    %d\nMatches    %d\nWins    %d     Losses    %d\nKills    %d     Deaths    %d\nK/D    %.2f\nPlaytime    %s" % [
		ProfileManager.username(),
		ProfileManager.level(),
		int(ProfileManager.data["xp"]),
		int(ProfileManager.data["matches"]),
		int(ProfileManager.data["wins"]),
		int(ProfileManager.data["losses"]),
		int(ProfileManager.data["kills"]),
		int(ProfileManager.data["deaths"]),
		kd,
		ProfileManager.playtime_text(),
	]
