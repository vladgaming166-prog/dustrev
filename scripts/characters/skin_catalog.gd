class_name SkinCatalog
extends RefCounted


static func all() -> Array:
	return [
		{"id": "night_ops", "name": "Night Ops", "blurb": "Matte black armor with a neon visor."},
		{"id": "ghost_white", "name": "Ghost White", "blurb": "White plate over black joints."},
		{"id": "carbon", "name": "Carbon", "blurb": "Dark graphite with a brushed metal edge."},
		{"id": "neon_edge", "name": "Neon Edge", "blurb": "Black shell cut by green light."},
		{"id": "warden", "name": "Warden", "blurb": "Polished steel plates and a pale visor."},
	]


static func get_skin(id: String) -> Dictionary:
	for skin in all():
		if str(skin["id"]) == id:
			return skin
	return all()[0]


static func colors(id: String) -> Dictionary:
	match id:
		"ghost_white":
			return {"armor": Color(0.84, 0.86, 0.84), "joint": Color(0.08, 0.08, 0.09), "visor": Color(0.9, 0.96, 1.0), "trim": Color(0.7, 0.74, 0.72), "metal": 0.35, "visor_energy": 1.6, "trim_energy": 0.2}
		"carbon":
			return {"armor": Color(0.24, 0.25, 0.26), "joint": Color(0.05, 0.05, 0.05), "visor": Color(0.75, 0.9, 0.82), "trim": Color(0.62, 0.66, 0.64), "metal": 0.75, "visor_energy": 1.4, "trim_energy": 0.3}
		"neon_edge":
			return {"armor": Color(0.04, 0.045, 0.042), "joint": Color(0.015, 0.015, 0.015), "visor": Color(0.35, 1.0, 0.6), "trim": Color(0.25, 1.0, 0.55), "metal": 0.2, "visor_energy": 5.0, "trim_energy": 3.2}
		"warden":
			return {"armor": Color(0.55, 0.58, 0.57), "joint": Color(0.1, 0.1, 0.11), "visor": Color(0.86, 0.92, 0.9), "trim": Color(0.78, 0.8, 0.78), "metal": 0.9, "visor_energy": 1.2, "trim_energy": 0.15}
		_:
			return {"armor": Color(0.07, 0.075, 0.08), "joint": Color(0.02, 0.02, 0.02), "visor": Color(0.3, 1.0, 0.58), "trim": Color(0.16, 0.18, 0.17), "metal": 0.25, "visor_energy": 3.4, "trim_energy": 0.4}
