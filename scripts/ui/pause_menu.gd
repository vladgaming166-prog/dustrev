class_name PauseMenu
extends CanvasLayer

var match_director
var panel: PanelContainer
var settings: SettingsPanel
var menu_box: VBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.012, 0.014, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 460)
	panel.add_theme_stylebox_override("panel", UiKit.panel())
	panel.theme = UiKit.theme()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(UiKit.title("PAUSED", 36))
	box.add_child(UiKit.muted("The arena waits."))
	menu_box = VBoxContainer.new()
	menu_box.add_theme_constant_override("separation", 8)
	box.add_child(menu_box)
	var resume := UiKit.button("RESUME")
	resume.pressed.connect(_resume)
	menu_box.add_child(resume)
	var open_settings := UiKit.button("SETTINGS")
	open_settings.pressed.connect(_open_settings)
	menu_box.add_child(open_settings)
	var leave := UiKit.button("MAIN MENU")
	leave.pressed.connect(_leave)
	menu_box.add_child(leave)
	settings = SettingsPanel.new()
	settings.visible = false
	settings.custom_minimum_size = Vector2(460, 520)
	box.add_child(settings)
	var back := UiKit.button("BACK")
	back.visible = false
	back.name = "Back"
	back.pressed.connect(_close_settings)
	box.add_child(back)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause"):
		_resume()
		get_viewport().set_input_as_handled()


func toggle(_freeze_tree: bool) -> void:
	visible = not visible
	if visible and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not visible and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _resume() -> void:
	if match_director != null:
		match_director.toggle_pause()


func _open_settings() -> void:
	menu_box.visible = false
	settings.visible = true
	var back := panel.find_child("Back", true, false)
	if back != null:
		back.visible = true


func _close_settings() -> void:
	AudioManager.play_ui("ui_back")
	menu_box.visible = true
	settings.visible = false
	var back := panel.find_child("Back", true, false)
	if back != null:
		back.visible = false


func _leave() -> void:
	if match_director != null:
		match_director.leave_match()
