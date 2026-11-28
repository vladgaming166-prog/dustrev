class_name WeaponMeshFactory
extends RefCounted


static func build(id: String, scale: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.name = id
	root.scale = Vector3.ONE * scale
	var spec := _spec(id)
	var parts := {}
	for part in spec["parts"]:
		var node := MeshInstance3D.new()
		node.name = str(part["id"])
		node.position = part["pos"]
		node.rotation = part.get("rot", Vector3.ZERO)
		if part["type"] == "cyl":
			var mesh := CylinderMesh.new()
			mesh.top_radius = part["radius"]
			mesh.bottom_radius = part["radius"]
			mesh.height = part["length"]
			node.mesh = mesh
			node.rotation.x += PI * 0.5
		else:
			var mesh := BoxMesh.new()
			mesh.size = part["size"]
			node.mesh = mesh
		node.material_override = _material(str(part["mat"]))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(node)
		parts[str(part["id"])] = node
	root.set_meta("parts", parts)
	root.set_meta("muzzle", spec["muzzle"])
	root.set_meta("eject", spec["eject"])
	return root


static func _material(kind: String) -> Material:
	match kind:
		"steel":
			return Materials.weapon(Color(0.78, 0.8, 0.78), 0.96, 0.22)
		"dark":
			return Materials.weapon(Color(0.52, 0.54, 0.53), 0.72, 0.38)
		"poly":
			return Materials.weapon(Color(0.36, 0.37, 0.36), 0.08, 0.55)
		"wood":
			return Materials.weapon(Color(0.55, 0.34, 0.18), 0.04, 0.62)
		"grip":
			return Materials.weapon(Color(0.28, 0.24, 0.2), 0.02, 0.82)
		"accent":
			return Materials.weapon(Color(0.35, 1.0, 0.62), 0.25, 0.28, Color(0.3, 1.0, 0.6), 1.6)
		"glass":
			return Materials.weapon(Color(0.65, 0.9, 0.82), 0.05, 0.05, Color(0.4, 0.9, 0.7), 0.4)
		_:
			return Materials.weapon(Color(0.34, 0.36, 0.35), 0.7, 0.38)


static func _spec(id: String) -> Dictionary:
	match id:
		"sniper_longbow":
			return {
				"muzzle": Vector3(0, 0.045, -1.05),
				"eject": Vector3(0.045, 0.07, -0.02),
				"parts": [
					{"id": "body", "type": "box", "pos": Vector3(0, 0.02, 0.02), "size": Vector3(0.055, 0.07, 0.42), "mat": "dark"},
					{"id": "receiver_top", "type": "box", "pos": Vector3(0, 0.055, -0.02), "size": Vector3(0.04, 0.02, 0.28), "mat": "steel"},
					{"id": "stock", "type": "box", "pos": Vector3(0, 0.03, 0.38), "size": Vector3(0.032, 0.09, 0.32), "mat": "poly"},
					{"id": "stock_pad", "type": "box", "pos": Vector3(0, 0.03, 0.55), "size": Vector3(0.04, 0.1, 0.03), "mat": "grip"},
					{"id": "cheek", "type": "box", "pos": Vector3(0, 0.09, 0.28), "size": Vector3(0.03, 0.02, 0.14), "mat": "poly"},
					{"id": "grip", "type": "box", "pos": Vector3(0, -0.05, 0.16), "rot": Vector3(0.5, 0, 0), "size": Vector3(0.028, 0.11, 0.04), "mat": "grip"},
					{"id": "guard", "type": "box", "pos": Vector3(0, -0.02, 0.08), "size": Vector3(0.03, 0.045, 0.08), "mat": "dark"},
					{"id": "trigger", "type": "box", "pos": Vector3(0, -0.015, 0.08), "size": Vector3(0.008, 0.03, 0.012), "mat": "steel"},
					{"id": "mag", "type": "box", "pos": Vector3(0, -0.06, 0.0), "size": Vector3(0.028, 0.09, 0.07), "mat": "poly"},
					{"id": "action", "type": "box", "pos": Vector3(0.03, 0.05, 0.02), "size": Vector3(0.045, 0.012, 0.09), "mat": "steel"},
					{"id": "barrel", "type": "cyl", "pos": Vector3(0, 0.04, -0.55), "radius": 0.011, "length": 0.72, "mat": "steel"},
					{"id": "shroud", "type": "box", "pos": Vector3(0, 0.03, -0.32), "size": Vector3(0.04, 0.045, 0.28), "mat": "dark"},
					{"id": "brake", "type": "cyl", "pos": Vector3(0, 0.04, -0.96), "radius": 0.016, "length": 0.08, "mat": "steel"},
					{"id": "scope", "type": "cyl", "pos": Vector3(0, 0.105, -0.02), "radius": 0.022, "length": 0.28, "mat": "dark"},
					{"id": "scope_glass", "type": "cyl", "pos": Vector3(0, 0.105, -0.17), "radius": 0.016, "length": 0.02, "mat": "glass"},
					{"id": "scope_sun", "type": "cyl", "pos": Vector3(0, 0.105, -0.2), "radius": 0.024, "length": 0.03, "mat": "steel"},
					{"id": "mount", "type": "box", "pos": Vector3(0, 0.08, -0.02), "size": Vector3(0.02, 0.02, 0.16), "mat": "steel"},
					{"id": "bipod", "type": "box", "pos": Vector3(0, -0.02, -0.4), "size": Vector3(0.05, 0.05, 0.02), "mat": "steel"},
					{"id": "bipod_l", "type": "box", "pos": Vector3(-0.04, -0.06, -0.42), "size": Vector3(0.012, 0.08, 0.012), "mat": "steel"},
					{"id": "bipod_r", "type": "box", "pos": Vector3(0.04, -0.06, -0.42), "size": Vector3(0.012, 0.08, 0.012), "mat": "steel"},
				],
			}
		"pistol_viper":
			return {
				"muzzle": Vector3(0, 0.035, -0.28),
				"eject": Vector3(0.028, 0.05, -0.02),
				"parts": [
					{"id": "body", "type": "box", "pos": Vector3(0, 0.0, -0.01), "size": Vector3(0.032, 0.1, 0.15), "mat": "poly"},
					{"id": "action", "type": "box", "pos": Vector3(0, 0.05, -0.03), "size": Vector3(0.028, 0.028, 0.17), "mat": "steel"},
					{"id": "slide_ser", "type": "box", "pos": Vector3(0.015, 0.05, -0.02), "size": Vector3(0.004, 0.01, 0.1), "mat": "dark"},
					{"id": "barrel", "type": "cyl", "pos": Vector3(0, 0.035, -0.16), "radius": 0.007, "length": 0.14, "mat": "steel"},
					{"id": "muzzle", "type": "cyl", "pos": Vector3(0, 0.035, -0.24), "radius": 0.01, "length": 0.03, "mat": "dark"},
					{"id": "sight_f", "type": "box", "pos": Vector3(0, 0.07, -0.1), "size": Vector3(0.008, 0.012, 0.012), "mat": "steel"},
					{"id": "sight_r", "type": "box", "pos": Vector3(0, 0.07, 0.04), "size": Vector3(0.02, 0.012, 0.01), "mat": "dark"},
					{"id": "mag", "type": "box", "pos": Vector3(0, -0.08, 0.01), "size": Vector3(0.02, 0.09, 0.035), "mat": "dark"},
					{"id": "base", "type": "box", "pos": Vector3(0, -0.125, 0.01), "size": Vector3(0.024, 0.012, 0.04), "mat": "poly"},
					{"id": "trigger", "type": "box", "pos": Vector3(0, -0.02, 0.03), "size": Vector3(0.006, 0.025, 0.01), "mat": "steel"},
					{"id": "guard", "type": "box", "pos": Vector3(0, -0.03, 0.03), "size": Vector3(0.026, 0.04, 0.055), "mat": "poly"},
					{"id": "accent", "type": "box", "pos": Vector3(0, 0.0, 0.04), "size": Vector3(0.034, 0.01, 0.03), "mat": "accent"},
					{"id": "grip_l", "type": "box", "pos": Vector3(-0.016, -0.02, 0.01), "size": Vector3(0.004, 0.08, 0.05), "mat": "grip"},
					{"id": "grip_r", "type": "box", "pos": Vector3(0.016, -0.02, 0.01), "size": Vector3(0.004, 0.08, 0.05), "mat": "grip"},
				],
			}
		"smg_ripple":
			return {
				"muzzle": Vector3(0, 0.03, -0.42),
				"eject": Vector3(0.032, 0.05, -0.02),
				"parts": [
					{"id": "body", "type": "box", "pos": Vector3(0, 0.02, -0.02), "size": Vector3(0.046, 0.065, 0.24), "mat": "dark"},
					{"id": "barrel", "type": "cyl", "pos": Vector3(0, 0.03, -0.26), "radius": 0.009, "length": 0.22, "mat": "steel"},
					{"id": "suppressor", "type": "cyl", "pos": Vector3(0, 0.03, -0.38), "radius": 0.014, "length": 0.1, "mat": "dark"},
					{"id": "hand", "type": "box", "pos": Vector3(0, 0.01, -0.16), "size": Vector3(0.04, 0.04, 0.14), "mat": "poly"},
					{"id": "rail", "type": "box", "pos": Vector3(0, 0.06, -0.08), "size": Vector3(0.018, 0.012, 0.2), "mat": "steel"},
					{"id": "sight", "type": "box", "pos": Vector3(0, 0.08, -0.14), "size": Vector3(0.012, 0.02, 0.02), "mat": "steel"},
					{"id": "mag", "type": "box", "pos": Vector3(0, -0.1, 0.0), "size": Vector3(0.026, 0.16, 0.05), "mat": "poly"},
					{"id": "mag_curve", "type": "box", "pos": Vector3(0, -0.16, 0.02), "rot": Vector3(-0.35, 0, 0), "size": Vector3(0.024, 0.06, 0.04), "mat": "dark"},
					{"id": "stock", "type": "box", "pos": Vector3(0, 0.025, 0.2), "size": Vector3(0.028, 0.04, 0.16), "mat": "poly"},
					{"id": "stock_pad", "type": "box", "pos": Vector3(0, 0.02, 0.29), "size": Vector3(0.034, 0.07, 0.02), "mat": "grip"},
					{"id": "grip", "type": "box", "pos": Vector3(0, -0.04, 0.1), "rot": Vector3(0.45, 0, 0), "size": Vector3(0.026, 0.09, 0.035), "mat": "grip"},
					{"id": "action", "type": "box", "pos": Vector3(0.02, 0.05, -0.02), "size": Vector3(0.02, 0.012, 0.07), "mat": "steel"},
					{"id": "accent", "type": "box", "pos": Vector3(0.024, 0.02, -0.06), "size": Vector3(0.005, 0.02, 0.16), "mat": "accent"},
					{"id": "eject_port", "type": "box", "pos": Vector3(0.02, 0.035, -0.02), "size": Vector3(0.008, 0.02, 0.05), "mat": "steel"},
				],
			}
		"shotgun_breach":
			return {
				"muzzle": Vector3(0, 0.045, -0.72),
				"eject": Vector3(0.04, 0.04, 0.02),
				"parts": [
					{"id": "body", "type": "box", "pos": Vector3(0, 0.02, 0.02), "size": Vector3(0.055, 0.07, 0.32), "mat": "dark"},
					{"id": "barrel", "type": "cyl", "pos": Vector3(0, 0.045, -0.38), "radius": 0.014, "length": 0.52, "mat": "steel"},
					{"id": "tube", "type": "cyl", "pos": Vector3(0, 0.012, -0.28), "radius": 0.012, "length": 0.36, "mat": "steel"},
					{"id": "rib", "type": "box", "pos": Vector3(0, 0.065, -0.28), "size": Vector3(0.008, 0.008, 0.4), "mat": "steel"},
					{"id": "bead", "type": "box", "pos": Vector3(0, 0.075, -0.62), "size": Vector3(0.01, 0.012, 0.01), "mat": "accent"},
					{"id": "forend", "type": "box", "pos": Vector3(0, 0.02, -0.16), "size": Vector3(0.05, 0.05, 0.16), "mat": "poly"},
					{"id": "action", "type": "box", "pos": Vector3(0, 0.0, -0.08), "size": Vector3(0.046, 0.03, 0.1), "mat": "grip"},
					{"id": "stock", "type": "box", "pos": Vector3(0, 0.02, 0.32), "size": Vector3(0.038, 0.08, 0.26), "mat": "wood"},
					{"id": "pad", "type": "box", "pos": Vector3(0, 0.015, 0.46), "size": Vector3(0.042, 0.09, 0.025), "mat": "grip"},
					{"id": "grip", "type": "box", "pos": Vector3(0, -0.04, 0.14), "rot": Vector3(0.4, 0, 0), "size": Vector3(0.03, 0.1, 0.04), "mat": "grip"},
					{"id": "guard", "type": "box", "pos": Vector3(0, -0.02, 0.06), "size": Vector3(0.04, 0.04, 0.07), "mat": "dark"},
					{"id": "mag", "type": "box", "pos": Vector3(0, -0.015, -0.05), "size": Vector3(0.02, 0.02, 0.08), "mat": "accent"},
					{"id": "shells", "type": "box", "pos": Vector3(0.03, 0.02, 0.04), "size": Vector3(0.01, 0.02, 0.08), "mat": "steel"},
				],
			}
		_:
			return {
				"muzzle": Vector3(0, 0.04, -0.72),
				"eject": Vector3(0.04, 0.055, -0.04),
				"parts": [
					{"id": "body", "type": "box", "pos": Vector3(0, 0.02, -0.02), "size": Vector3(0.05, 0.07, 0.32), "mat": "dark"},
					{"id": "stock", "type": "box", "pos": Vector3(0, 0.025, 0.28), "size": Vector3(0.032, 0.08, 0.26), "mat": "poly"},
					{"id": "stock_pad", "type": "box", "pos": Vector3(0, 0.02, 0.42), "size": Vector3(0.04, 0.09, 0.025), "mat": "grip"},
					{"id": "barrel", "type": "cyl", "pos": Vector3(0, 0.04, -0.46), "radius": 0.01, "length": 0.42, "mat": "steel"},
					{"id": "brake", "type": "cyl", "pos": Vector3(0, 0.04, -0.68), "radius": 0.014, "length": 0.06, "mat": "dark"},
					{"id": "handguard", "type": "box", "pos": Vector3(0, 0.025, -0.26), "size": Vector3(0.046, 0.05, 0.24), "mat": "poly"},
					{"id": "rail_t", "type": "box", "pos": Vector3(0, 0.062, -0.16), "size": Vector3(0.016, 0.01, 0.28), "mat": "steel"},
					{"id": "rail_s", "type": "box", "pos": Vector3(0.026, 0.02, -0.22), "size": Vector3(0.006, 0.016, 0.16), "mat": "steel"},
					{"id": "sight_f", "type": "box", "pos": Vector3(0, 0.08, -0.36), "size": Vector3(0.01, 0.025, 0.012), "mat": "steel"},
					{"id": "sight_r", "type": "box", "pos": Vector3(0, 0.08, 0.02), "size": Vector3(0.02, 0.02, 0.015), "mat": "dark"},
					{"id": "mag", "type": "box", "pos": Vector3(0, -0.09, -0.02), "size": Vector3(0.03, 0.16, 0.07), "mat": "dark"},
					{"id": "mag_base", "type": "box", "pos": Vector3(0, -0.175, -0.02), "size": Vector3(0.034, 0.015, 0.05), "mat": "poly"},
					{"id": "action", "type": "box", "pos": Vector3(0.0, 0.06, -0.02), "size": Vector3(0.02, 0.012, 0.1), "mat": "steel"},
					{"id": "dust", "type": "box", "pos": Vector3(0.026, 0.04, -0.02), "size": Vector3(0.006, 0.02, 0.08), "mat": "steel"},
					{"id": "grip", "type": "box", "pos": Vector3(0, -0.05, 0.1), "rot": Vector3(0.45, 0, 0), "size": Vector3(0.028, 0.11, 0.04), "mat": "grip"},
					{"id": "guard", "type": "box", "pos": Vector3(0, -0.015, 0.05), "size": Vector3(0.036, 0.04, 0.07), "mat": "dark"},
					{"id": "trigger", "type": "box", "pos": Vector3(0, -0.01, 0.05), "size": Vector3(0.006, 0.025, 0.01), "mat": "steel"},
					{"id": "accent", "type": "box", "pos": Vector3(0.027, 0.02, -0.12), "size": Vector3(0.004, 0.012, 0.18), "mat": "accent"},
				],
			}
