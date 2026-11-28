extends Node

signal settings_changed

const PATH := "user://settings.cfg"
const RESOLUTIONS := ["1280x720", "1600x900", "1920x1080", "2560x1440", "3840x2160"]

var data := {}


func _ready() -> void:
	data = _defaults()
	load_settings()
	get_tree().root.close_requested.connect(save_settings)
	call_deferred("apply_runtime")


func _defaults() -> Dictionary:
	return {
		"preset": "high",
		"resolution": "1920x1080",
		"window_mode": "windowed",
		"vsync": true,
		"fps_limit": 0,
		"shadow_quality": 2,
		"texture_quality": 2,
		"aa": "msaa4",
		"bloom": 0.28,
		"motion_blur": 0.0,
		"ao": true,
		"ssr": true,
		"volumetric_fog": true,
		"render_scale": 1.0,
		"cinematic_dof": true,
		"show_fps": false,
		"sensitivity": 1.0,
		"fov": 95.0,
		"camera_shake": true,
		"head_bob": true,
		"crosshair_color": "green",
		"crosshair_size": 8.0,
		"crosshair_gap": 4.0,
		"crosshair_thickness": 2.0,
		"crosshair_dot": false,
		"crosshair_outline": true,
		"master": 0.85,
		"music": 0.42,
		"sfx": 0.8,
		"weapons": 0.85,
		"directory_url": "",
	}


func graphics_preset(id: String) -> Dictionary:
	match id:
		"low":
			return {"shadow_quality": 0, "texture_quality": 0, "aa": "off", "bloom": 0.0, "motion_blur": 0.0, "ao": false, "ssr": false, "volumetric_fog": false, "render_scale": 0.7, "cinematic_dof": false}
		"medium":
			return {"shadow_quality": 1, "texture_quality": 1, "aa": "msaa2", "bloom": 0.18, "motion_blur": 0.0, "ao": true, "ssr": false, "volumetric_fog": false, "render_scale": 0.85, "cinematic_dof": false}
		"ultra":
			return {"shadow_quality": 3, "texture_quality": 3, "aa": "msaa8", "bloom": 0.36, "motion_blur": 0.0, "ao": true, "ssr": true, "volumetric_fog": true, "render_scale": 1.0, "cinematic_dof": true}
		_:
			return {"shadow_quality": 2, "texture_quality": 2, "aa": "msaa4", "bloom": 0.28, "motion_blur": 0.0, "ao": true, "ssr": true, "volumetric_fog": true, "render_scale": 1.0, "cinematic_dof": true}


func load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		save_settings()
		return
	for key in data.keys():
		data[key] = file.get_value("settings", key, data[key])
	_sanitize()


func save_settings() -> void:
	var file := ConfigFile.new()
	for key in data.keys():
		file.set_value("settings", key, data[key])
	file.save(PATH)


func _sanitize() -> void:
	data["fov"] = clampf(float(data["fov"]), 60.0, 120.0)
	data["sensitivity"] = clampf(float(data["sensitivity"]), 0.15, 3.0)
	data["bloom"] = clampf(float(data["bloom"]), 0.0, 1.0)
	data["motion_blur"] = clampf(float(data["motion_blur"]), 0.0, 1.0)
	data["render_scale"] = clampf(float(data["render_scale"]), 0.5, 1.0)
	data["fps_limit"] = int(data["fps_limit"])
	data["shadow_quality"] = clampi(int(data["shadow_quality"]), 0, 3)
	data["texture_quality"] = clampi(int(data["texture_quality"]), 0, 3)
	data["master"] = clampf(float(data["master"]), 0.0, 1.0)
	data["music"] = clampf(float(data["music"]), 0.0, 1.0)
	data["sfx"] = clampf(float(data["sfx"]), 0.0, 1.0)
	data["weapons"] = clampf(float(data["weapons"]), 0.0, 1.0)
	data["crosshair_size"] = clampf(float(data["crosshair_size"]), 2.0, 24.0)
	data["crosshair_gap"] = clampf(float(data["crosshair_gap"]), 0.0, 24.0)
	data["crosshair_thickness"] = clampf(float(data["crosshair_thickness"]), 1.0, 6.0)
	if str(data["resolution"]) not in RESOLUTIONS:
		data["resolution"] = "1920x1080"
	if str(data["window_mode"]) not in ["windowed", "borderless", "exclusive"]:
		data["window_mode"] = "windowed"
	if str(data["aa"]) not in ["off", "msaa2", "msaa4", "msaa8", "fxaa"]:
		data["aa"] = "msaa4"
	var directory := str(data.get("directory_url", "")).strip_edges()
	if directory != "" and not (directory.begins_with("http://") or directory.begins_with("https://")):
		directory = ""
	data["directory_url"] = directory.substr(0, 180)


func set_value(key: String, value) -> void:
	data[key] = value
	if key != "preset" and key != "directory_url":
		data["preset"] = "custom"
	_sanitize()
	save_settings()
	apply_runtime()


func apply_preset(id: String) -> void:
	var preset := graphics_preset(id)
	for key in preset.keys():
		data[key] = preset[key]
	data["preset"] = id if id in ["low", "medium", "high", "ultra"] else "high"
	_sanitize()
	save_settings()
	apply_runtime()


func reset_defaults() -> void:
	data = _defaults()
	save_settings()
	apply_runtime()


func apply_runtime() -> void:
	_sanitize()
	_apply_audio()
	_apply_display()
	_apply_viewport()
	settings_changed.emit()
	if Engine.get_main_loop() is SceneTree:
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null:
			EnvironmentSetup.refresh_tree(tree)
			Materials.apply_quality(int(data["texture_quality"]))


func f(key: String) -> float:
	return float(data.get(key, 0.0))


func b(key: String) -> bool:
	return bool(data.get(key, false))


func s(key: String) -> String:
	return str(data.get(key, ""))


func crosshair_color() -> Color:
	match s("crosshair_color"):
		"white":
			return Color(0.94, 0.96, 0.95)
		"cyan":
			return Color(0.65, 0.95, 1.0)
		_:
			return Color("5dff9a")


func _apply_audio() -> void:
	if not is_inside_tree():
		return
	AudioManager.set_bus_linear("Master", f("master"))
	AudioManager.set_bus_linear("Music", f("music"))
	AudioManager.set_bus_linear("SFX", f("sfx"))
	AudioManager.set_bus_linear("Weapons", f("weapons"))


func _apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := s("window_mode")
	if mode == "exclusive":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	elif mode == "borderless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var parts := s("resolution").split("x")
		var win := Vector2i(int(parts[0]), int(parts[1]))
		var screen := DisplayServer.window_get_current_screen()
		var screen_size := DisplayServer.screen_get_size(screen)
		win.x = mini(win.x, screen_size.x)
		win.y = mini(win.y, screen_size.y)
		DisplayServer.window_set_size(win)
		DisplayServer.window_set_position((screen_size - win) / 2, screen)
	var vsync := DisplayServer.VSYNC_ENABLED if b("vsync") else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(vsync)
	Engine.max_fps = int(data["fps_limit"])


func _apply_viewport() -> void:
	if not is_inside_tree():
		return
	var viewport := get_viewport()
	var aa := s("aa")
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	match aa:
		"msaa2":
			viewport.msaa_3d = Viewport.MSAA_2X
		"msaa4":
			viewport.msaa_3d = Viewport.MSAA_4X
		"msaa8":
			viewport.msaa_3d = Viewport.MSAA_8X
		"fxaa":
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	viewport.use_occlusion_culling = int(data.get("shadow_quality", 2)) >= 1
	viewport.scaling_3d_scale = f("render_scale")
	if f("render_scale") < 0.99:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	else:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
