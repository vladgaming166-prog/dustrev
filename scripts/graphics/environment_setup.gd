class_name EnvironmentSetup
extends RefCounted


static func build(parent: Node, mood: String) -> WorldEnvironment:
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.add_to_group("world_env")
	world.set_meta("mood", mood)
	var env := Environment.new()
	world.environment = env
	apply(env, mood)
	parent.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.add_to_group("dyn_light")
	sun.rotation_degrees = Vector3(-48, -36, 0)
	if mood == "neon":
		sun.light_color = Color(0.75, 0.9, 0.85)
		sun.light_energy = 0.35
		sun.rotation_degrees = Vector3(-70, 20, 0)
	elif mood == "menu":
		sun.light_color = Color(0.85, 0.92, 0.9)
		sun.light_energy = 0.7
		sun.rotation_degrees = Vector3(-32, 40, 0)
	else:
		sun.light_color = Color(0.92, 0.94, 0.9)
		sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 90.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	parent.add_child(sun)
	refresh_light(sun)
	return world


static func apply(env: Environment, mood: String) -> void:
	var bloom := SettingsManager.f("bloom")
	var fog_on := SettingsManager.b("volumetric_fog")
	var ao := SettingsManager.b("ao")
	var ssr := SettingsManager.b("ssr")
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.ssao_enabled = ao
	env.ssao_radius = 1.35
	env.ssao_intensity = 1.2
	env.ssao_power = 1.35
	env.ssao_detail = 0.55
	env.ssil_enabled = ao and int(SettingsManager.data.get("shadow_quality", 0)) >= 3
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.6
	env.ssr_enabled = ssr
	env.ssr_max_steps = 48 if int(SettingsManager.data.get("shadow_quality", 0)) >= 3 else 24
	env.glow_enabled = bloom > 0.01
	env.glow_intensity = bloom
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.05
	env.glow_hdr_scale = 1.0
	env.set("glow_levels/1", 0.0)
	env.set("glow_levels/2", 0.35)
	env.set("glow_levels/3", 0.55)
	env.set("glow_levels/4", 0.35)
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 0.9
	env.fog_enabled = fog_on
	env.volumetric_fog_enabled = fog_on
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_anisotropy = 0.15
	if mood == "neon":
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.012, 0.016, 0.015)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.16, 0.2, 0.18)
		env.ambient_light_energy = 0.42
		env.fog_light_color = Color(0.35, 0.62, 0.48)
		env.fog_density = 0.004
		env.volumetric_fog_density = 0.011
		env.volumetric_fog_albedo = Color(0.55, 0.75, 0.65)
		env.volumetric_fog_emission = Color(0.02, 0.08, 0.05)
	elif mood == "menu":
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.015, 0.018, 0.018)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.2, 0.23, 0.22)
		env.ambient_light_energy = 0.55
		env.fog_light_color = Color(0.45, 0.55, 0.5)
		env.fog_density = 0.006
		env.volumetric_fog_density = 0.008
		env.volumetric_fog_albedo = Color(0.6, 0.68, 0.64)
	else:
		env.background_mode = Environment.BG_SKY
		env.sky = _sky(Color(0.02, 0.025, 0.026), Color(0.16, 0.18, 0.16))
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.55
		env.ambient_light_sky_contribution = 0.75
		env.fog_light_color = Color(0.62, 0.66, 0.62)
		env.fog_density = 0.0028
		env.fog_aerial_perspective = 0.25
		env.volumetric_fog_density = 0.0055
		env.volumetric_fog_albedo = Color(0.7, 0.72, 0.7)


static func refresh_tree(tree: SceneTree) -> void:
	for node in tree.get_nodes_in_group("world_env"):
		if node is WorldEnvironment and node.environment != null:
			apply(node.environment, str(node.get_meta("mood", "dust")))
	for node in tree.get_nodes_in_group("dyn_light"):
		if node is Light3D:
			refresh_light(node)


static func refresh_light(light: Light3D) -> void:
	var quality := int(SettingsManager.data.get("shadow_quality", 2))
	var wants := bool(light.get_meta("wants_shadow", light is DirectionalLight3D))
	light.shadow_enabled = wants and quality > 0
	if light is DirectionalLight3D:
		light.shadow_enabled = quality > 0
		if quality >= 3:
			light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			light.directional_shadow_max_distance = 120.0
			light.shadow_blur = 0.35
		elif quality == 2:
			light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			light.directional_shadow_max_distance = 80.0
			light.shadow_blur = 0.8
		else:
			light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			light.directional_shadow_max_distance = 50.0
			light.shadow_blur = 1.2


static func _sky(top: Color, horizon: Color) -> Sky:
	var sky := Sky.new()
	var material := ProceduralSkyMaterial.new()
	material.sky_top_color = top
	material.sky_horizon_color = horizon
	material.ground_bottom_color = Color(0.01, 0.012, 0.012)
	material.ground_horizon_color = horizon.darkened(0.45)
	material.sun_angle_max = 14.0
	sky.sky_material = material
	return sky
