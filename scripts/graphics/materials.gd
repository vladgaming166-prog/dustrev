class_name Materials
extends RefCounted

static var _tex := {}
static var _made: Array[StandardMaterial3D] = []


static func tex(name: String) -> Texture2D:
	if _tex.has(name):
		return _tex[name]
	var path := "res://assets/textures/%s.png" % name
	var loaded: Texture2D = null
	if ResourceLoader.exists(path):
		loaded = load(path)
	_tex[name] = loaded
	return loaded


static func apply_quality(level: int) -> void:
	var filter := BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if level <= 0:
		filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	elif level == 1:
		filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for material in _made:
		if is_instance_valid(material):
			material.texture_filter = filter


static func concrete(tint: Color = Color.WHITE) -> StandardMaterial3D:
	var material := _surface("concrete_albedo", "concrete_normal", "concrete_rough", 0.02, 0.92, tint)
	material.uv1_scale = Vector3(0.11, 0.11, 0.11)
	material.normal_scale = 0.35
	return material


static func metal(tint: Color = Color.WHITE) -> StandardMaterial3D:
	return _surface("metal_albedo", "metal_normal", "metal_rough", 0.94, 0.42, tint)


static func panel(tint: Color = Color.WHITE) -> StandardMaterial3D:
	return _surface("panel_albedo", "panel_normal", "panel_rough", 0.4, 0.5, tint)


static func paint(tint: Color) -> StandardMaterial3D:
	return _surface("paint_albedo", "paint_normal", "metal_rough", 0.18, 0.58, tint)


static func container(tint: Color) -> StandardMaterial3D:
	var material := _surface("container_albedo", "container_normal", "container_rough", 0.55, 0.46, tint)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func crate() -> StandardMaterial3D:
	return _surface("crate_albedo", "crate_normal", "crate_rough", 0.02, 0.78, Color(0.72, 0.58, 0.38))


static func hazard() -> StandardMaterial3D:
	var material := _surface("hazard_albedo", "", "", 0.04, 0.55, Color.WHITE, false)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func rubber() -> StandardMaterial3D:
	return _surface("metal_albedo", "metal_normal", "metal_rough", 0.02, 0.92, Color(0.08, 0.08, 0.085), false)


static func neon_panel() -> StandardMaterial3D:
	var material := _surface("panel_albedo", "panel_normal", "panel_rough", 0.15, 0.35, Color(0.75, 0.95, 0.86), false)
	material.emission_enabled = true
	material.emission = Color(0.45, 1.0, 0.72)
	material.emission_energy_multiplier = 2.2
	return material


static func stripe() -> StandardMaterial3D:
	var material := _surface("stripe_albedo", "", "", 0.05, 0.48, Color.WHITE, false)
	material.emission_enabled = true
	material.emission = Color(0.35, 1.0, 0.55)
	material.emission_energy_multiplier = 0.55
	return material


static func neon_floor() -> StandardMaterial3D:
	var material := _surface("neon_albedo", "neon_normal", "neon_rough", 0.35, 0.42, Color(0.28, 0.34, 0.32))
	material.emission_enabled = true
	material.emission = Color(0.2, 0.55, 0.38)
	material.emission_energy_multiplier = 0.42
	var emission := tex("neon_emission")
	if emission != null:
		material.emission_texture = emission
	return material


static func glass() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.75, 0.95, 0.88, 0.1)
	material.metallic = 0.0
	material.roughness = 0.04
	material.emission_enabled = true
	material.emission = Color(0.45, 1.0, 0.72)
	material.emission_energy_multiplier = 0.35
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_remember(material)
	return material


static func weapon(tint: Color, metallic: float, roughness: float, emission: Color = Color(0, 0, 0), energy: float = 0.0) -> StandardMaterial3D:
	var material := _surface("metal_albedo", "metal_normal", "metal_rough", metallic, roughness, tint, false)
	if energy > 0.0:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = energy
	return material


static func unshaded(color: Color, energy: float = 2.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_remember(material)
	return material


static func _surface(albedo: String, normal: String, rough: String, metallic: float, roughness: float, tint: Color, triplanar: bool = true) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = metallic
	material.roughness = roughness
	var albedo_tex := tex(albedo)
	if albedo_tex != null:
		material.albedo_texture = albedo_tex
	if normal != "":
		var normal_tex := tex(normal)
		if normal_tex != null:
			material.normal_enabled = true
			material.normal_texture = normal_tex
			material.normal_scale = 0.85
	if rough != "":
		var rough_tex := tex(rough)
		if rough_tex != null:
			material.roughness_texture = rough_tex
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if triplanar:
		material.uv1_triplanar = true
		material.uv1_scale = Vector3(0.42, 0.42, 0.42)
	_remember(material)
	return material


static func _remember(material: StandardMaterial3D) -> void:
	_made.append(material)
