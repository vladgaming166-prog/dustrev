class_name SettingsPanel
extends ScrollContainer

var _writing := false
var widgets := {}


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(420, 360)
	_build()
	_writing = true
	_apply()
	_writing = false
	if not SettingsManager.settings_changed.is_connected(_sync):
		SettingsManager.settings_changed.connect(_sync)


func _sync() -> void:
	if _writing:
		return
	_writing = true
	_apply()
	_writing = false


func _store(key: String, value) -> void:
	if _writing:
		return
	_writing = true
	SettingsManager.set_value(key, value)
	_writing = false
	_paint_preset()


func _build() -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	box.add_child(UiKit.section("GRAPHICS"))
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 6)
	box.add_child(presets)
	for id in ["low", "medium", "high", "ultra"]:
		var button := Button.new()
		button.text = id.to_upper()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_preset.bind(id))
		presets.add_child(button)
		widgets["preset_" + id] = button
	widgets["resolution"] = _options(box, "Resolution", SettingsManager.RESOLUTIONS, SettingsManager.RESOLUTIONS, "resolution", "string")
	widgets["window_mode"] = _options(box, "Window", PackedStringArray(["windowed", "borderless", "exclusive"]), PackedStringArray(["Windowed", "Borderless", "Exclusive"]), "window_mode", "string")
	widgets["vsync"] = _check(box, "VSync", "vsync")
	widgets["fps_limit"] = _options(box, "FPS Limit", PackedStringArray(["0", "60", "120", "144", "240", "360"]), PackedStringArray(["Unlimited", "60", "120", "144", "240", "360"]), "fps_limit", "int")
	widgets["shadow_quality"] = _options(box, "Shadows", PackedStringArray(["0", "1", "2", "3"]), PackedStringArray(["Off", "Low", "High", "Ultra"]), "shadow_quality", "int")
	widgets["texture_quality"] = _options(box, "Textures", PackedStringArray(["0", "1", "2", "3"]), PackedStringArray(["Low", "Medium", "High", "Ultra"]), "texture_quality", "int")
	widgets["aa"] = _options(box, "Anti-Aliasing", PackedStringArray(["off", "msaa2", "msaa4", "msaa8", "fxaa"]), PackedStringArray(["Off", "MSAA 2x", "MSAA 4x", "MSAA 8x", "FXAA"]), "aa", "string")
	widgets["bloom"] = _slider(box, "Bloom", 0.0, 1.0, 0.01, "bloom")
	widgets["motion_blur"] = _slider(box, "Motion Blur", 0.0, 1.0, 0.01, "motion_blur")
	widgets["ao"] = _check(box, "Ambient Occlusion", "ao")
	widgets["ssr"] = _check(box, "Screen-Space Reflections", "ssr")
	widgets["volumetric_fog"] = _check(box, "Volumetric Fog", "volumetric_fog")
	widgets["render_scale"] = _slider(box, "Render Scale", 0.5, 1.0, 0.05, "render_scale")
	widgets["cinematic_dof"] = _check(box, "Cinematic Depth of Field", "cinematic_dof")
	widgets["show_fps"] = _check(box, "Show FPS", "show_fps")
	box.add_child(UiKit.section("GAMEPLAY"))
	widgets["sensitivity"] = _slider(box, "Mouse Sensitivity", 0.15, 3.0, 0.05, "sensitivity")
	widgets["fov"] = _slider(box, "Field of View", 60.0, 120.0, 1.0, "fov")
	widgets["camera_shake"] = _check(box, "Camera Shake", "camera_shake")
	widgets["head_bob"] = _check(box, "Head Bob", "head_bob")
	box.add_child(UiKit.section("CROSSHAIR"))
	widgets["crosshair_color"] = _options(box, "Color", PackedStringArray(["green", "white", "cyan"]), PackedStringArray(["Green", "White", "Cyan"]), "crosshair_color", "string")
	widgets["crosshair_size"] = _slider(box, "Size", 2.0, 24.0, 1.0, "crosshair_size")
	widgets["crosshair_gap"] = _slider(box, "Gap", 0.0, 24.0, 1.0, "crosshair_gap")
	widgets["crosshair_thickness"] = _slider(box, "Thickness", 1.0, 6.0, 0.5, "crosshair_thickness")
	widgets["crosshair_dot"] = _check(box, "Center Dot", "crosshair_dot")
	widgets["crosshair_outline"] = _check(box, "Outline", "crosshair_outline")
	var preview := CrosshairPreview.new()
	preview.custom_minimum_size = Vector2(120, 80)
	box.add_child(preview)
	box.add_child(UiKit.section("MULTIPLAYER"))
	box.add_child(UiKit.muted("Directory URL for the public server browser. Leave this empty to keep LAN and room-code join only."))
	var directory := LineEdit.new()
	directory.placeholder_text = "http://127.0.0.1:8787"
	directory.text_submitted.connect(func(value: String) -> void: _store("directory_url", value.strip_edges()))
	directory.focus_exited.connect(func() -> void: _store("directory_url", directory.text.strip_edges()))
	box.add_child(directory)
	widgets["directory_url"] = directory
	box.add_child(UiKit.section("AUDIO"))
	widgets["master"] = _slider(box, "Master", 0.0, 1.0, 0.01, "master")
	widgets["music"] = _slider(box, "Music", 0.0, 1.0, 0.01, "music")
	widgets["sfx"] = _slider(box, "SFX", 0.0, 1.0, 0.01, "sfx")
	widgets["weapons"] = _slider(box, "Weapons", 0.0, 1.0, 0.01, "weapons")
	var reset := UiKit.button("RESET SETTINGS")
	reset.pressed.connect(_reset)
	box.add_child(reset)


func _preset(id: String) -> void:
	_writing = true
	SettingsManager.apply_preset(id)
	_apply()
	_writing = false


func _reset() -> void:
	_writing = true
	SettingsManager.reset_defaults()
	_apply()
	_writing = false


func _apply() -> void:
	_select_option("resolution", SettingsManager.s("resolution"))
	_select_option("window_mode", SettingsManager.s("window_mode"))
	_select_option("fps_limit", str(int(SettingsManager.f("fps_limit"))))
	_select_option("shadow_quality", str(int(SettingsManager.data["shadow_quality"])))
	_select_option("texture_quality", str(int(SettingsManager.data["texture_quality"])))
	_select_option("aa", SettingsManager.s("aa"))
	_select_option("crosshair_color", SettingsManager.s("crosshair_color"))
	_set_check("vsync", SettingsManager.b("vsync"))
	_set_check("ao", SettingsManager.b("ao"))
	_set_check("ssr", SettingsManager.b("ssr"))
	_set_check("volumetric_fog", SettingsManager.b("volumetric_fog"))
	_set_check("cinematic_dof", SettingsManager.b("cinematic_dof"))
	_set_check("show_fps", SettingsManager.b("show_fps"))
	_set_check("camera_shake", SettingsManager.b("camera_shake"))
	_set_check("head_bob", SettingsManager.b("head_bob"))
	_set_check("crosshair_dot", SettingsManager.b("crosshair_dot"))
	_set_check("crosshair_outline", SettingsManager.b("crosshair_outline"))
	_set_slider("bloom", SettingsManager.f("bloom"))
	_set_slider("motion_blur", SettingsManager.f("motion_blur"))
	_set_slider("render_scale", SettingsManager.f("render_scale"))
	_set_slider("sensitivity", SettingsManager.f("sensitivity"))
	_set_slider("fov", SettingsManager.f("fov"))
	_set_slider("crosshair_size", SettingsManager.f("crosshair_size"))
	_set_slider("crosshair_gap", SettingsManager.f("crosshair_gap"))
	_set_slider("crosshair_thickness", SettingsManager.f("crosshair_thickness"))
	_set_slider("master", SettingsManager.f("master"))
	_set_slider("music", SettingsManager.f("music"))
	_set_slider("sfx", SettingsManager.f("sfx"))
	_set_slider("weapons", SettingsManager.f("weapons"))
	if widgets.has("directory_url") and widgets["directory_url"] is LineEdit:
		widgets["directory_url"].text = SettingsManager.s("directory_url")
	_paint_preset()


func _paint_preset() -> void:
	var current := SettingsManager.s("preset")
	for id in ["low", "medium", "high", "ultra"]:
		var button: Button = widgets["preset_" + id]
		button.modulate = Color(0.7, 1.0, 0.82) if id == current else Color(0.75, 0.78, 0.76)


func _options(parent: VBoxContainer, caption: String, choices: Array, labels: Array, key: String, kind: String) -> OptionButton:
	var row := HBoxContainer.new()
	var label := UiKit.muted(caption)
	label.custom_minimum_size = Vector2(160, 0)
	row.add_child(label)
	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in choices.size():
		option.add_item(labels[i])
	option.set_meta("choices", choices)
	option.set_meta("key", key)
	option.set_meta("kind", kind)
	option.item_selected.connect(func(index: int) -> void:
		var picked := str(choices[index])
		if str(option.get_meta("kind")) == "int":
			_store(str(option.get_meta("key")), int(picked))
		else:
			_store(str(option.get_meta("key")), picked)
	)
	row.add_child(option)
	parent.add_child(row)
	return option


func _slider(parent: VBoxContainer, caption: String, min_value: float, max_value: float, step: float, key: String) -> HSlider:
	var label := UiKit.muted(caption)
	parent.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float) -> void: _store(key, value))
	parent.add_child(slider)
	return slider


func _check(parent: VBoxContainer, caption: String, key: String) -> CheckBox:
	var box := CheckBox.new()
	box.text = caption
	box.toggled.connect(func(on: bool) -> void: _store(key, on))
	parent.add_child(box)
	return box


func _select_option(key: String, value: String) -> void:
	var option: OptionButton = widgets[key]
	var choices: Array = option.get_meta("choices")
	var index := choices.find(value)
	if index < 0:
		index = 0
	option.select(index)


func _set_check(key: String, on: bool) -> void:
	var box: CheckBox = widgets[key]
	box.button_pressed = on


func _set_slider(key: String, value: float) -> void:
	var slider: HSlider = widgets[key]
	slider.set_value_no_signal(value)


class CrosshairPreview extends Control:

	func _process(_delta: float) -> void:
		queue_redraw()


	func _draw() -> void:
		var center := size * 0.5
		var color := SettingsManager.crosshair_color()
		var gap := SettingsManager.f("crosshair_gap")
		var length := SettingsManager.f("crosshair_size")
		var thick := SettingsManager.f("crosshair_thickness")
		for arm in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
			draw_line(center + arm * gap, center + arm * (gap + length), color, thick)
		if SettingsManager.b("crosshair_dot"):
			draw_circle(center, thick * 0.7, color)
