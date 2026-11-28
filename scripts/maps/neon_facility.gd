class_name NeonFacility
extends RefCounted


static func build(root: Node3D) -> void:
	var geo := Node3D.new()
	geo.name = "Geometry"
	root.add_child(geo)
	var floor_mat := Materials.neon_floor()
	var wall := Materials.panel(Color(0.45, 0.5, 0.48))
	var steel := Materials.metal(Color(0.62, 0.66, 0.64))
	var dark := Materials.paint(Color(0.48, 0.52, 0.5))
	LevelKit.box(geo, Vector3(0, -0.4, 0), Vector3(48, 0.8, 48), floor_mat, "metal")
	LevelKit.box(geo, Vector3(0, 7.3, 0), Vector3(48, 0.4, 48), dark, "metal", false)
	LevelKit.box(geo, Vector3(0, 3.6, -24.2), Vector3(48, 7.2, 0.8), wall, "metal")
	LevelKit.box(geo, Vector3(0, 3.6, 24.2), Vector3(48, 7.2, 0.8), wall, "metal")
	LevelKit.box(geo, Vector3(-24.2, 3.6, 0), Vector3(0.8, 7.2, 48), wall, "metal")
	LevelKit.box(geo, Vector3(24.2, 3.6, 0), Vector3(0.8, 7.2, 48), wall, "metal")
	for x in [-7.0, 7.0]:
		for z in [-7.0, 7.0]:
			LevelKit.box(geo, Vector3(x, 3.4, z), Vector3(1.3, 6.8, 1.3), wall, "metal")
	# Balcony ring.
	LevelKit.box(geo, Vector3(0, 3.35, -16.5), Vector3(30, 0.28, 3.2), wall, "metal")
	LevelKit.box(geo, Vector3(0, 3.35, 16.5), Vector3(30, 0.28, 3.2), wall, "metal")
	LevelKit.box(geo, Vector3(-16.5, 3.35, 0), Vector3(3.2, 0.28, 24), wall, "metal")
	LevelKit.box(geo, Vector3(16.5, 3.35, 0), Vector3(3.2, 0.28, 24), wall, "metal")
	LevelKit.ramp(geo, Vector3(-8, 1.65, -12.2), Vector3(3.2, 0.26, 7.2), 25.0, steel, "metal")
	LevelKit.ramp(geo, Vector3(8, 1.65, 12.2), Vector3(3.2, 0.26, 7.2), -25.0, steel, "metal")
	# Server racks and low cover.
	LevelKit.box(geo, Vector3(-3.2, 1.0, 0), Vector3(1.1, 2.0, 2.4), dark, "metal")
	LevelKit.box(geo, Vector3(3.2, 1.0, 0), Vector3(1.1, 2.0, 2.4), dark, "metal")
	LevelKit.box(geo, Vector3(0, 0.7, -4.5), Vector3(3.4, 1.4, 0.8), steel, "metal")
	LevelKit.box(geo, Vector3(0, 0.7, 4.5), Vector3(3.4, 1.4, 0.8), steel, "metal")
	LevelKit.neon_strip(geo, Vector3(-3.2, 1.15, 0), Vector3(0.04, 1.4, 0.04))
	LevelKit.neon_strip(geo, Vector3(3.2, 1.15, 0), Vector3(0.04, 1.4, 0.04))
	LevelKit.glass_panel(geo, Vector3(-12, 1.6, 0), Vector3(0.12, 2.8, 6.5), "glass_neon_a")
	LevelKit.glass_panel(geo, Vector3(12, 1.6, 0), Vector3(0.12, 2.8, 6.5), "glass_neon_b")
	LevelKit.glass_panel(geo, Vector3(0, 1.6, -12), Vector3(6.5, 2.8, 0.12), "glass_neon_c")
	LevelKit.glass_panel(geo, Vector3(0, 1.6, 12), Vector3(6.5, 2.8, 0.12), "glass_neon_d")
	# Airlock lips so spawns have a shoulder of cover.
	LevelKit.box(geo, Vector3(-18, 1.1, 2.4), Vector3(0.4, 2.2, 3.2), wall, "metal")
	LevelKit.box(geo, Vector3(-18, 1.1, -2.4), Vector3(0.4, 2.2, 3.2), wall, "metal")
	LevelKit.box(geo, Vector3(18, 1.1, 2.4), Vector3(0.4, 2.2, 3.2), wall, "metal")
	LevelKit.box(geo, Vector3(18, 1.1, -2.4), Vector3(0.4, 2.2, 3.2), wall, "metal")
	for i in 6:
		var z := -15.0 + i * 6.0
		LevelKit.neon_strip(geo, Vector3(-22.6, 1.2, z), Vector3(0.08, 0.08, 2.4))
		LevelKit.neon_strip(geo, Vector3(22.6, 1.2, z), Vector3(0.08, 0.08, 2.4))
		LevelKit.neon_strip(geo, Vector3(-22.6, 4.6, z), Vector3(0.08, 0.08, 2.4))
		LevelKit.neon_strip(geo, Vector3(22.6, 4.6, z), Vector3(0.08, 0.08, 2.4))
	LevelKit.canister(geo, Vector3(-6, 0, 8), "can_neon_a")
	LevelKit.canister(geo, Vector3(6, 0, -8), "can_neon_b")
	LevelKit.sign(geo, Vector3(0, 5.6, -23.2), "NEON FACILITY")
	LevelKit.spot(root, Vector3(0, 6.6, 0), Vector3(-90, 0, 0), Color(0.85, 1.0, 0.92), 6.0, 24.0, false)
	LevelKit.spot(root, Vector3(-10, 6.4, -10), Vector3(-80, 20, 0), Color(0.7, 1.0, 0.8), 4.0, 16.0, false)
	LevelKit.spot(root, Vector3(10, 6.4, 10), Vector3(-80, -20, 0), Color(0.85, 0.95, 1.0), 4.0, 16.0, false)
	LevelKit.omni(root, Vector3(0, 2.2, 0), Color(0.3, 1.0, 0.6), 1.8, 9.0)
	LevelKit.omni(root, Vector3(-16, 3.8, 0), Color(0.5, 1.0, 0.75), 1.3, 7.0)
	LevelKit.omni(root, Vector3(16, 3.8, 0), Color(0.6, 0.9, 1.0), 1.3, 7.0)
	LevelKit.dust(root, Vector3(0, 3.0, 0))
	PropKit.dress_neon(geo)
	EnvironmentSetup.build(root, "neon")
	root.set_meta("spawns_a", [Vector3(-18.5, 0.08, 0), Vector3(-16, 0.08, 8)])
	root.set_meta("spawns_b", [Vector3(18.5, 0.08, 0), Vector3(16, 0.08, -8)])
	root.set_meta("nav_bounds_min", Vector3(-20, -1, -20))
	root.set_meta("nav_bounds_max", Vector3(20, 8, 20))
	root.set_meta("mood", "neon")
