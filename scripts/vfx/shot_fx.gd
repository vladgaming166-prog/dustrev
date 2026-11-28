class_name ShotFX
extends RefCounted


static func play(parent: Node, muzzle: Vector3, hits: Array) -> void:
	for hit in hits:
		tracer_and_impact(parent, muzzle, hit)


static func tracer_and_impact(parent: Node, muzzle: Vector3, hit: Dictionary) -> void:
	Vfx.tracer(parent, muzzle, hit.get("point", muzzle))
	if bool(hit.get("world", false)):
		Vfx.impact(parent, hit.get("point", muzzle), hit.get("normal", Vector3.UP), str(hit.get("surface", "concrete")))


static func play_arrays(origin: Vector3, points: Array, normals: Array, surfaces: Array, _weapon_id: String) -> void:
	var parent := _parent()
	if parent == null:
		return
	for i in points.size():
		var point: Vector3 = points[i]
		var normal := Vector3.UP
		if i < normals.size():
			normal = normals[i]
		var surface := "concrete"
		if i < surfaces.size():
			surface = str(surfaces[i])
		Vfx.tracer(parent, origin, point)
		if surface != "":
			Vfx.impact(parent, point, normal, surface)


static func _parent() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	if tree.current_scene != null:
		return tree.current_scene
	return tree.root
