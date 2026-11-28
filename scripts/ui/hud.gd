class_name Hud
extends CanvasLayer

var root: Control
var score_label: Label
var health_bar: ColorRect
var health_fill: ColorRect
var health_label: Label
var ammo_label: Label
var weapon_label: Label
var status_label: Label
var countdown_label: Label
var feed: VBoxContainer
var crosshair: Control
var damage_mark: Control
var hit_mark: Control
var scope: ColorRect
var scope_mat: ShaderMaterial
var fps_label: Label
var spread := 0.2
var damage_angle := 0.0
var damage_alpha := 0.0
var hit_alpha := 0.0
var hit_head := false
var show_fps := false
var lines: Array = []


func _ready() -> void:
	layer = 8
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build()


func _process(delta: float) -> void:
	damage_alpha = maxf(0.0, damage_alpha - delta * 1.4)
	hit_alpha = maxf(0.0, hit_alpha - delta * 3.2)
	if damage_mark != null:
		damage_mark.queue_redraw()
	if hit_mark != null:
		hit_mark.queue_redraw()
	if crosshair != null:
		crosshair.queue_redraw()
	if scope != null and scope.visible and scope_mat != null:
		var view := root.size
		scope_mat.set_shader_parameter("center_px", view * 0.5)
		scope_mat.set_shader_parameter("radius_px", minf(view.x, view.y) * 0.27)
	if fps_label != null:
		fps_label.visible = show_fps
		if show_fps:
			fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	var kept: Array = []
	for line in lines:
		line["life"] = float(line["life"]) - delta
		if float(line["life"]) > 0.0:
			kept.append(line)
	if kept.size() != lines.size():
		lines = kept
		_refresh_feed()


func set_score(left_name: String, left_score: int, right_name: String, right_score: int, time_left: float, overtime: bool) -> void:
	var clock := "OVERTIME" if overtime else _clock(time_left)
	score_label.text = "%s   %d     %s     %d   %s" % [left_name, left_score, clock, right_score, right_name]


func set_health(hp: float, max_hp: float) -> void:
	var ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	health_fill.anchor_right = ratio
	health_fill.color = Color("3dff8a") if ratio > 0.35 else Color("ff5d6c")
	health_label.text = "%d" % int(ceil(hp))


func set_ammo(mag: int, reserve: int, weapon_name: String, reloading: bool, reload_ratio: float) -> void:
	if reloading:
		ammo_label.text = "RELOAD  %d%%" % int(reload_ratio * 100.0)
	else:
		ammo_label.text = "%d  /  %d" % [mag, reserve]
	weapon_label.text = weapon_name


func set_countdown(seconds: float) -> void:
	if seconds < 0.0:
		countdown_label.visible = false
		return
	countdown_label.visible = true
	var shown := int(ceil(seconds))
	countdown_label.text = "GET READY" if shown > 3 else str(maxi(shown, 1))


func set_overtime(on: bool) -> void:
	status_label.visible = on
	if on:
		status_label.text = "OVERTIME  —  NEXT ELIMINATION WINS"


func set_spread(degrees: float) -> void:
	spread = degrees


func set_scope(on: bool) -> void:
	if scope != null:
		scope.visible = on
	if crosshair != null:
		crosshair.visible = not on


func set_protected(on: bool) -> void:
	if on:
		status_label.visible = true
		status_label.text = "SPAWN PROTECTION"


func mark_hit(headshot: bool) -> void:
	hit_head = headshot
	hit_alpha = 1.0


func show_damage(from_pos: Vector3, player_pos: Vector3, yaw: float) -> void:
	var dir := from_pos - player_pos
	dir.y = 0.0
	if dir.length() < 0.05:
		return
	var local := Basis(Vector3.UP, yaw).inverse() * dir.normalized()
	damage_angle = atan2(local.x, -local.z)
	damage_alpha = 1.0


func push_kill(attacker: String, victim: String, mine: bool) -> void:
	lines.append({"text": "%s   eliminated   %s" % [attacker, victim], "life": 5.0, "mine": mine})
	if lines.size() > 5:
		lines.pop_front()
	_refresh_feed()


func _build() -> void:
	var top := PanelContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_stylebox_override("panel", UiKit.panel())
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.offset_left = -340
	top.offset_right = 340
	top.offset_top = 18
	top.offset_bottom = 78
	root.add_child(top)
	score_label = UiKit.title("DUSTREV", 20)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(score_label)
	health_bar = ColorRect.new()
	health_bar.color = Color(1, 1, 1, 0.08)
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	health_bar.offset_left = 36
	health_bar.offset_top = -78
	health_bar.offset_right = 320
	health_bar.offset_bottom = -62
	root.add_child(health_bar)
	health_fill = ColorRect.new()
	health_fill.color = UiKit.ACCENT
	health_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	health_fill.anchor_right = 1.0
	health_bar.add_child(health_fill)
	health_label = UiKit.title("100", 36)
	health_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	health_label.offset_left = 36
	health_label.offset_top = -130
	health_label.offset_right = 220
	health_label.offset_bottom = -82
	root.add_child(health_label)
	ammo_label = UiKit.title("30  /  90", 32)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ammo_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ammo_label.offset_left = -360
	ammo_label.offset_top = -130
	ammo_label.offset_right = -36
	ammo_label.offset_bottom = -82
	root.add_child(ammo_label)
	weapon_label = UiKit.muted("MK-II RIFLE")
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	weapon_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	weapon_label.offset_left = -360
	weapon_label.offset_top = -160
	weapon_label.offset_right = -36
	weapon_label.offset_bottom = -132
	root.add_child(weapon_label)
	status_label = UiKit.title("", 16)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	status_label.offset_top = 92
	status_label.offset_bottom = 124
	status_label.offset_left = -280
	status_label.offset_right = 280
	status_label.visible = false
	root.add_child(status_label)
	countdown_label = UiKit.title("", 72)
	countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	countdown_label.set_anchors_preset(Control.PRESET_CENTER)
	countdown_label.offset_left = -200
	countdown_label.offset_right = 200
	countdown_label.offset_top = -180
	countdown_label.offset_bottom = -80
	countdown_label.visible = false
	root.add_child(countdown_label)
	feed = VBoxContainer.new()
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	feed.offset_left = -460
	feed.offset_top = 96
	feed.offset_right = -28
	feed.offset_bottom = 280
	feed.add_theme_constant_override("separation", 4)
	root.add_child(feed)
	crosshair = Control.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	crosshair.draw.connect(_draw_crosshair)
	root.add_child(crosshair)
	hit_mark = Control.new()
	hit_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit_mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit_mark.draw.connect(_draw_hit)
	root.add_child(hit_mark)
	damage_mark = Control.new()
	damage_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_mark.draw.connect(_draw_damage)
	root.add_child(damage_mark)
	scope = ColorRect.new()
	scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scope.set_anchors_preset(Control.PRESET_FULL_RECT)
	scope.color = Color(1, 1, 1, 1)
	scope.visible = false
	var shader = load("res://assets/shaders/scope.gdshader")
	scope_mat = ShaderMaterial.new()
	scope_mat.shader = shader
	scope.material = scope_mat
	root.add_child(scope)
	fps_label = UiKit.muted("FPS")
	fps_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	fps_label.offset_left = 16
	fps_label.offset_top = 12
	fps_label.offset_right = 140
	fps_label.offset_bottom = 36
	fps_label.visible = false
	root.add_child(fps_label)


func _draw_crosshair() -> void:
	var center := crosshair.size * 0.5
	var color := SettingsManager.crosshair_color()
	var gap := SettingsManager.f("crosshair_gap") + spread * 7.0
	var length := SettingsManager.f("crosshair_size")
	var thick := SettingsManager.f("crosshair_thickness")
	var outline := SettingsManager.b("crosshair_outline")
	var arms: Array[Vector2] = [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]
	for arm in arms:
		var start: Vector2 = center + arm * gap
		var end: Vector2 = center + arm * (gap + length)
		if outline:
			crosshair.draw_line(start, end, Color(0, 0, 0, 0.75), thick + 2.0)
		crosshair.draw_line(start, end, color, thick)
	if SettingsManager.b("crosshair_dot"):
		crosshair.draw_circle(center, maxf(1.5, thick * 0.7), color)


func _draw_hit() -> void:
	if hit_alpha <= 0.02:
		return
	var center := hit_mark.size * 0.5
	var color := Color("ffd56a") if hit_head else Color.WHITE
	color.a = hit_alpha
	var gap := 8.0
	var length := 10.0
	for dir in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		hit_mark.draw_line(center + dir * gap, center + dir * (gap + length), color, 2.0)


func _draw_damage() -> void:
	if damage_alpha <= 0.02:
		return
	var center := damage_mark.size * 0.5
	var radius := minf(center.x, center.y) * 0.42
	var dir := Vector2(sin(damage_angle), -cos(damage_angle))
	var color := Color("ff5d6c")
	color.a = damage_alpha * 0.9
	damage_mark.draw_line(center + dir * (radius - 28.0), center + dir * radius, color, 6.0)


func _refresh_feed() -> void:
	for child in feed.get_children():
		child.queue_free()
	for line in lines:
		var label := Label.new()
		label.text = str(line["text"])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.add_theme_font_override("font", UiKit.font_regular())
		label.add_theme_color_override("font_color", UiKit.ACCENT if bool(line["mine"]) else UiKit.TEXT)
		feed.add_child(label)


func _clock(seconds: float) -> String:
	var total := int(ceil(maxf(0.0, seconds)))
	return "%02d:%02d" % [int(total / 60.0), total % 60]
