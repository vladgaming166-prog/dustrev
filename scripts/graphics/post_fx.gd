class_name PostFX
extends CanvasLayer

var hurt := 0.0
var blur_rect: ColorRect
var blur_mat: ShaderMaterial
var vignette: ColorRect
var vignette_mat: ShaderMaterial
var player


func setup(owner_player) -> void:
	player = owner_player
	layer = 2
	var blur_shader = load("res://assets/shaders/motion_blur.gdshader")
	blur_mat = ShaderMaterial.new()
	blur_mat.shader = blur_shader
	blur_rect = ColorRect.new()
	blur_rect.material = blur_mat
	blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blur_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	blur_rect.visible = false
	add_child(blur_rect)
	var vignette_shader = load("res://assets/shaders/vignette.gdshader")
	vignette_mat = ShaderMaterial.new()
	vignette_mat.shader = vignette_shader
	vignette = ColorRect.new()
	vignette.material = vignette_mat
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.color = Color(1, 1, 1, 1)
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(vignette)


func _process(_delta: float) -> void:
	var strength := SettingsManager.f("motion_blur")
	blur_rect.visible = strength > 0.01 and player != null
	if blur_rect.visible:
		var look: Vector2 = player.look_delta
		blur_mat.set_shader_parameter("blur_dir", look.limit_length(30.0) / 30.0)
		blur_mat.set_shader_parameter("strength", strength)
	if vignette_mat != null:
		vignette_mat.set_shader_parameter("intensity", clampf(hurt, 0.0, 1.0))
