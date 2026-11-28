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
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
		parts[str(part["id"])] = node
	root.set_meta("parts", parts)
	root.set_meta("muzzle", spec["muzzle"])
	root.set_meta("eject", spec["eject"])
	return root


static func _material(kind: String) -> Material:
	match kind:
		"steel":
			return Materials.weapon(Color(0.72, 0.75, 0.74), 0.95, 0.28)
		"dark":
			return Materials.weapon(Color(0.08, 0.085, 0.09), 0.4, 0.48)
		"poly":
			return Materials.weapon(Color(0.03, 0.03, 0.032), 0.05, 0.62)
		"accent":
			return Materials.weapon(Color(0.25, 1.0, 0.55), 0.2, 0.3, Color(0.3, 1.0, 0.6), 2.4)
		_:
			return Materials.weapon(Color(0.16, 0.17, 0.17), 0.7, 0.38)


static func _spec(id: String) -> Dictionary:
	match id:
		"sniper_longbow":
			return {
				"muzzle": Vector3(0, 0.045, -0.92),
				"eject": Vector3(0.04, 0.06, -0.05),
				"parts": [
					{"id": "body", "type": "box", "pos": Vector3(0, 0.03, -0.02), "size": Vector3(0.05, 0.07, 0.46), "mat": "dark"},
					{"id": "stock", "type": "box", "pos": Vector3(0, 0.03, 0.32), "size": Vector3(0.035, 0.08, 0.28), "mat": "poly"},
					{"id": "barrel", "type": "cyl", "pos": Vector3(0, 0.045, -0.58), "radius": 0.012, "length": 0.62, "mat": "steel"},
					{"id": "scope", "type": "cyl", "pos": Vector3(0, 0.1, -0.08), "radius": 0.02, "length": 0.22, "mat": "dark"},
					{"id": "scope_glass", "type": "cyl", "pos": Vector3(0, 0.1, -0.2), "radius": 0.016, "length": 0.02, "mat": "accent"},
					{"id": "mag", "type": "box", "pos": Vector3(0, -0.07, 0.02), "size": Vector3(0.03, 0.1, 0.06), "mat": "poly"},
					{"id": "action", "type": "box", "pos": Vector3(0.03, 0.05, -0.02), "size": Vector3(0.04, 0.015, 0.08), "mat": "steel"},
					{"id": "bipod", "type": "box", "pos": Vector3(0, -0.02, -0.42), "size": Vector3(0.04, 0.05, 0.02), "mat": "steel"},
				],
			}
		"pistol_viper":
			return {
				"muzzle": Vector3(0, 0.03, -0.24),
				"eject": Vector3(0.03, 0.04, -0.02),
				"parts": [
					{"id": "body", "type": "box", "pos": Vector3(0, 0.0, -0.02), "size": Vector3(0.035, 0.09, 0.16), "mat": "poly"},
					{"id": "action", "type": "box", "pos": Vector3(0, 0.045, -0.04), "size": Vector3(0.03, 0.028, 0.16), "mat": "steel"},
					{"id": "barrel", "type": "cyl", "pos": Vector3(0, 0.03, -0.16), "radius": 0.008, "length": 0.12, "mat": "steel"},
					{"id": "mag", "type": "box", "pos": Vector3(0, -0.07, 0.0), "size": Vector3(0.022, 0.08, 0.04), "mat": "dark"},
					{"id": "accent", "type": "box", "pos": Vector3(0, 0.0, 0.02), "size": Vector3(0.038, 0.012, 0.04), "mat": "accent"},
				],
			}
		"smg_ripple":
			return {
				"muzzle": Vector3(0, 0.03, -0.36),
				"eject": Vector3(0.035, 0.045, -0.04),
				"parts": [
					{"id": "body", "type": "box", "pos": Vector3(0, 0.02, -0.04), "size": Vector3(0.045, 0.07, 0.26), "mat": "dark"},
					{"id": "barrel", "type": "cyl", "pos": Vector3(0, 0.03, -0.24), "radius": 0.01, "length": 0.2, "mat": "steel"},
					{"id": "mag", "type": "box", "pos": Vector3(0, -0.12, 0.0), "size": Vector3(0.028, 0.18, 0.05), "mat": "poly"},
					{"id": "stock", "type": "box", "pos": Vector3(0, 0.02, 0.16), "size": Vector3(0.03, 0.05, 0.12), "mat": "poly"},
					{"id": "action", "type": "box", "pos": Vector3(0, 0.055, -0.02), "size": Vector3(0.02, 0.016, 0.08), "mat": "steel"},
					{"id": "accent", "type": "box", "pos": Vector3(0.024, 0.02, -0.04), "size": Vector3(0.006, 0.02, 0.16), "mat": "accent"},
				],
			}
		"shotgun_breach":
			return {
				"muzzle": Vector3(0, 0.04, -0.62),
				"eject": Vector3(0.04, 0.04, -0.08),
				"parts": [
					{"id": "body", "type": "box", "pos": Vector3(0, 0.02, 0.0), "size": Vector3(0.05, 0.07, 0.36), "mat": "dark"},
					{"id": "barrel", "type": "cyl", "pos": Vector3(0, 0.04, -0.38), "radius": 0.016, "length": 0.42, "mat": "steel"},
					{"id": "tube", "type": "cyl", "pos": Vector3(0, 0.0, -0.28), "radius": 0.012, "length": 0.32, "mat": "steel"},
					{"id": "action", "type": "box", "pos": Vector3(0, 0.0, -0.22), "size": Vector3(0.04, 0.035, 0.12), "mat": "poly"},
					{"id": "stock", "type": "box", "pos": Vector3(0, 0.015, 0.28), "size": Vector3(0.04, 0.08, 0.22), "mat": "poly"},
					{"id": "mag", "type": "box", "pos": Vector3(0, -0.02, -0.08), "size": Vector3(0.02, 0.02, 0.06), "mat": "accent"},
				],
			}
		_:
			return {
				"muzzle": Vector3(0, 0.04, -0.62),
				"eject": Vector3(0.04, 0.05, -0.06),
				"parts": [
					{"id": "body", "type": "box", "pos": Vector3(0, 0.02, -0.06), "size": Vector3(0.048, 0.075, 0.38), "mat": "dark"},
					{"id": "stock", "type": "box", "pos": Vector3(0, 0.025, 0.24), "size": Vector3(0.034, 0.07, 0.22), "mat": "poly"},
					{"id": "barrel", "type": "cyl", "pos": Vector3(0, 0.04, -0.42), "radius": 0.011, "length": 0.36, "mat": "steel"},
					{"id": "handguard", "type": "box", "pos": Vector3(0, 0.02, -0.28), "size": Vector3(0.042, 0.05, 0.2), "mat": "poly"},
					{"id": "mag", "type": "box", "pos": Vector3(0, -0.1, -0.02), "size": Vector3(0.03, 0.16, 0.07), "mat": "dark"},
					{"id": "action", "type": "box", "pos": Vector3(0, 0.065, -0.04), "size": Vector3(0.02, 0.018, 0.12), "mat": "steel"},
					{"id": "grip", "type": "box", "pos": Vector3(0, -0.06, 0.08), "size": Vector3(0.028, 0.1, 0.04), "mat": "poly"},
					{"id": "accent", "type": "box", "pos": Vector3(0.026, 0.02, -0.1), "size": Vector3(0.006, 0.012, 0.18), "mat": "accent"},
				],
			}
