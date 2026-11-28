class_name WeaponCatalog
extends RefCounted

static var _weapons := {}


static func ids() -> Array:
	_ensure()
	return ["ar_mk2", "sniper_longbow", "pistol_viper", "smg_ripple", "shotgun_breach"]


static func get_weapon(id: String) -> WeaponData:
	_ensure()
	if _weapons.has(id):
		return _weapons[id]
	return _weapons["ar_mk2"]


static func all() -> Array:
	var list: Array = []
	for id in ids():
		list.append(get_weapon(id))
	return list


static func _ensure() -> void:
	if not _weapons.is_empty():
		return
	_weapons["ar_mk2"] = _make({
		"id": "ar_mk2", "display_name": "MK-II Rifle", "category": "Assault Rifle",
		"blurb": "Balanced automatic rifle with a climbing recoil pattern.",
		"damage": 22.0, "head_mult": 1.8, "rpm": 620.0, "automatic": true,
		"mag_size": 30, "reserve_ammo": 90, "reload_time": 2.15,
		"spread_stand": 0.32, "spread_move": 1.35, "spread_air": 2.5, "spread_crouch": 0.2, "spread_ads": 0.1,
		"recoil_pitch": PackedFloat32Array([0.34, 0.42, 0.5, 0.58, 0.62, 0.55, 0.48, 0.52]),
		"recoil_yaw": PackedFloat32Array([0.0, 0.06, -0.04, 0.1, -0.12, 0.14, -0.16, 0.12]),
		"range_m": 90.0, "falloff_start": 38.0, "falloff_min": 0.72, "ads_fov": 70.0, "view_kick": 0.045, "sound": "shot_ar",
	})
	_weapons["sniper_longbow"] = _make({
		"id": "sniper_longbow", "display_name": "Longbow", "category": "Sniper Rifle",
		"blurb": "Bolt rifle. A headshot is final. Stay still when you fire.",
		"damage": 80.0, "head_mult": 2.05, "rpm": 46.0, "automatic": false,
		"mag_size": 5, "reserve_ammo": 20, "reload_time": 2.7,
		"spread_stand": 0.02, "spread_move": 2.4, "spread_air": 4.0, "spread_crouch": 0.01, "spread_ads": 0.0,
		"recoil_pitch": PackedFloat32Array([2.5]), "recoil_yaw": PackedFloat32Array([0.18]),
		"range_m": 160.0, "falloff_start": 90.0, "falloff_min": 0.9, "ads_fov": 28.0, "view_kick": 0.12, "sound": "shot_sniper",
	})
	_weapons["pistol_viper"] = _make({
		"id": "pistol_viper", "display_name": "Viper", "category": "Pistol",
		"blurb": "Fast sidearm with a sharp kick and reliable headshot damage.",
		"damage": 28.0, "head_mult": 1.9, "rpm": 380.0, "automatic": false,
		"mag_size": 12, "reserve_ammo": 48, "reload_time": 1.5,
		"spread_stand": 0.42, "spread_move": 1.5, "spread_air": 2.7, "spread_crouch": 0.28, "spread_ads": 0.16,
		"recoil_pitch": PackedFloat32Array([0.9]), "recoil_yaw": PackedFloat32Array([0.12]),
		"range_m": 60.0, "falloff_start": 28.0, "falloff_min": 0.7, "ads_fov": 78.0, "view_kick": 0.06, "sound": "shot_pistol",
	})
	_weapons["smg_ripple"] = _make({
		"id": "smg_ripple", "display_name": "Ripple", "category": "SMG",
		"blurb": "Very high fire rate. Strong up close, wide when you sprint.",
		"damage": 15.0, "head_mult": 1.5, "rpm": 920.0, "automatic": true,
		"mag_size": 32, "reserve_ammo": 96, "reload_time": 1.85,
		"spread_stand": 0.72, "spread_move": 2.05, "spread_air": 3.3, "spread_crouch": 0.48, "spread_ads": 0.34,
		"recoil_pitch": PackedFloat32Array([0.18, 0.2, 0.24, 0.22, 0.26, 0.2, 0.23, 0.21]),
		"recoil_yaw": PackedFloat32Array([0.02, -0.08, 0.1, -0.12, 0.14, -0.1, 0.08, -0.06]),
		"range_m": 48.0, "falloff_start": 16.0, "falloff_min": 0.5, "ads_fov": 74.0, "view_kick": 0.03, "sound": "shot_smg",
	})
	_weapons["shotgun_breach"] = _make({
		"id": "shotgun_breach", "display_name": "Breach", "category": "Shotgun",
		"blurb": "Eight-pellet pump shotgun. Devastating inside a room.",
		"damage": 12.0, "head_mult": 1.35, "rpm": 78.0, "automatic": false,
		"mag_size": 6, "reserve_ammo": 24, "reload_time": 0.55, "shell_reload": true, "shell_time": 0.55,
		"spread_stand": 2.8, "spread_move": 4.2, "spread_air": 5.5, "spread_crouch": 2.2, "spread_ads": 2.0,
		"pellets": 8,
		"recoil_pitch": PackedFloat32Array([1.7]), "recoil_yaw": PackedFloat32Array([0.2]),
		"range_m": 28.0, "falloff_start": 7.0, "falloff_min": 0.22, "ads_fov": 78.0, "view_kick": 0.1, "sound": "shot_shotgun",
	})


static func _make(spec: Dictionary) -> WeaponData:
	var weapon := WeaponData.new()
	for key in spec.keys():
		weapon.set(key, spec[key])
	return weapon
