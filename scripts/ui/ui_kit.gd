class_name UiKit
extends RefCounted

const ACCENT := Color("3dff8a")
const TEXT := Color(0.94, 0.96, 0.95)
const MUTED := Color(0.68, 0.74, 0.71)
const INK := Color(0.012, 0.014, 0.016, 0.72)


static func theme() -> Theme:
	var theme := Theme.new()
	var body := font_body()
	var title := font_title()
	theme.default_font = body
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", TEXT)
	theme.set_font("font", "Label", body)
	theme.set_color("font_color", "Button", TEXT)
	theme.set_font("font", "Button", title)
	theme.set_font_size("font_size", "Button", 18)
	theme.set_stylebox("normal", "Button", _button_box(false))
	theme.set_stylebox("hover", "Button", _button_box(true))
	theme.set_stylebox("pressed", "Button", _button_box(true, true))
	theme.set_stylebox("focus", "Button", _button_box(true))
	theme.set_stylebox("disabled", "Button", _button_box(false))
	theme.set_color("font_hover_color", "Button", ACCENT)
	theme.set_color("font_pressed_color", "Button", ACCENT)
	theme.set_color("font_color", "CheckBox", TEXT)
	theme.set_color("font_hover_color", "CheckBox", ACCENT)
	if ResourceLoader.exists("res://assets/brand/check_on.png"):
		theme.set_icon("checked", "CheckBox", load("res://assets/brand/check_on.png"))
		theme.set_icon("unchecked", "CheckBox", load("res://assets/brand/check_off.png"))
	var slider := StyleBoxFlat.new()
	slider.bg_color = Color(1, 1, 1, 0.08)
	slider.set_corner_radius_all(4)
	slider.content_margin_top = 5
	slider.content_margin_bottom = 5
	theme.set_stylebox("slider", "HSlider", slider)
	var fill := slider.duplicate()
	fill.bg_color = Color(0.24, 1.0, 0.54, 0.85)
	theme.set_stylebox("grabber_area", "HSlider", fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", fill)
	if ResourceLoader.exists("res://assets/brand/grabber.png"):
		var grab: Texture2D = load("res://assets/brand/grabber.png")
		theme.set_icon("grabber", "HSlider", grab)
		theme.set_icon("grabber_highlight", "HSlider", grab)
	var line := StyleBoxFlat.new()
	line.bg_color = Color(1, 1, 1, 0.06)
	line.border_color = Color(1, 1, 1, 0.16)
	line.set_border_width_all(1)
	line.set_corner_radius_all(8)
	line.content_margin_left = 10
	line.content_margin_right = 10
	line.content_margin_top = 8
	line.content_margin_bottom = 8
	theme.set_stylebox("normal", "LineEdit", line)
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	var popup := StyleBoxFlat.new()
	popup.bg_color = Color(0.05, 0.06, 0.065, 0.96)
	popup.border_color = Color(0.24, 1.0, 0.54, 0.35)
	popup.set_border_width_all(1)
	popup.set_corner_radius_all(8)
	theme.set_stylebox("panel", "PopupMenu", popup)
	theme.set_color("font_color", "PopupMenu", TEXT)
	theme.set_stylebox("hover", "PopupMenu", _button_box(true))
	var opt := line.duplicate()
	theme.set_stylebox("normal", "OptionButton", opt)
	theme.set_stylebox("hover", "OptionButton", _button_box(true))
	theme.set_stylebox("focus", "OptionButton", _button_box(true))
	theme.set_color("font_color", "OptionButton", TEXT)
	theme.set_font("font", "OptionButton", body)
	return theme


static func font_title() -> Font:
	var base := _font("res://assets/fonts/Orbitron.ttf")
	var varied := FontVariation.new()
	varied.base_font = base
	varied.set_spacing(TextServer.SPACING_GLYPH, 1)
	return varied


static func font_body() -> Font:
	return _font("res://assets/fonts/Barlow-Medium.ttf")


static func font_regular() -> Font:
	return _font("res://assets/fonts/Barlow-Regular.ttf")


static func panel() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = INK
	box.border_color = Color(1, 1, 1, 0.14)
	box.set_border_width_all(1)
	box.border_color = Color(0.7, 1.0, 0.84, 0.18)
	box.set_corner_radius_all(18)
	box.content_margin_left = 28
	box.content_margin_right = 28
	box.content_margin_top = 26
	box.content_margin_bottom = 26
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = 24
	return box


static func button(text: String) -> Button:
	var control := Button.new()
	control.text = "  " + text
	control.alignment = HORIZONTAL_ALIGNMENT_LEFT
	control.custom_minimum_size = Vector2(0, 56)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.mouse_entered.connect(func() -> void:
		AudioManager.play_ui("ui_hover")
		_tween_modulate(control, Color(0.78, 1.0, 0.88))
	)
	control.mouse_exited.connect(func() -> void: _tween_modulate(control, Color.WHITE))
	control.pressed.connect(func() -> void: AudioManager.play_ui("ui_click"))
	return control


static func title(text: String, size: int = 42) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font_title())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", TEXT)
	return label


static func muted(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", font_regular())
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", MUTED)
	return label


static func section(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font_title())
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", ACCENT)
	return label


static func _button_box(hover: bool, pressed: bool = false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, 0.045 if not hover else 0.09)
	if pressed:
		box.bg_color = Color(0.18, 1.0, 0.48, 0.16)
	box.border_color = Color(0.24, 1.0, 0.54, 0.18 if not hover else 0.85)
	box.border_width_left = 3
	box.border_width_top = 1
	box.border_width_right = 1
	box.border_width_bottom = 1
	box.set_corner_radius_all(12)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	return box


static func _font(path: String) -> Font:
	if ResourceLoader.exists(path):
		return load(path)
	return ThemeDB.fallback_font


static func _tween_modulate(control: CanvasItem, color: Color) -> void:
	if control == null or not control.is_inside_tree():
		control.modulate = color
		return
	var tween := control.create_tween()
	tween.tween_property(control, "modulate", color, 0.12)
