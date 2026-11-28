extends Node

func _ready() -> void:
	_key("move_forward", KEY_W)
	_key("move_back", KEY_S)
	_key("move_left", KEY_A)
	_key("move_right", KEY_D)
	_key("jump", KEY_SPACE)
	_key("sprint", KEY_SHIFT)
	_key("crouch", KEY_CTRL)
	_key("reload", KEY_R)
	_key("weapon_1", KEY_1)
	_key("weapon_2", KEY_2)
	_key("pause", KEY_ESCAPE)
	_key("inspect", KEY_V)
	_mouse("shoot", MOUSE_BUTTON_LEFT)
	_mouse("aim", MOUSE_BUTTON_RIGHT)


func _key(action: String, code: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and event.physical_keycode == code:
			return
	var key := InputEventKey.new()
	key.physical_keycode = code
	InputMap.action_add_event(action, key)


func _mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	for event in InputMap.action_get_events(action):
		if event is InputEventMouseButton and event.button_index == button:
			return
	var mouse := InputEventMouseButton.new()
	mouse.button_index = button
	InputMap.action_add_event(action, mouse)
