class_name EndScreen
extends CanvasLayer

var match_director
var title: Label
var stats: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 40
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.01, 0.012, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 420)
	panel.add_theme_stylebox_override("panel", UiKit.panel())
	panel.theme = UiKit.theme()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	title = UiKit.title("VICTORY", 54)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	stats = UiKit.muted("")
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(stats)
	var rematch := UiKit.button("REMATCH")
	rematch.alignment = HORIZONTAL_ALIGNMENT_CENTER
	rematch.pressed.connect(_rematch)
	box.add_child(rematch)
	var menu := UiKit.button("MAIN MENU")
	menu.alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.pressed.connect(_menu)
	box.add_child(menu)


func show_result(headline: String, body: String, won: bool) -> void:
	title.text = headline
	title.add_theme_color_override("font_color", UiKit.ACCENT if won else Color(0.95, 0.96, 0.95))
	stats.text = body
	visible = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _rematch() -> void:
	if match_director != null:
		match_director.rematch()


func _menu() -> void:
	if match_director != null:
		match_director.leave_match()
