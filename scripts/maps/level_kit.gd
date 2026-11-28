class_name LevelKit
extends RefCounted


static func box(parent: Node, pos: Vector3, size: Vector3, material: Material, surface: String = "concrete", shadow: bool = true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", surface)
	var mesh := MeshInstance3D.new()
	var shape_mesh := BoxMesh.new()
	shape_mesh.size = size
	mesh.mesh = shape_mesh
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


static func ramp(parent: Node, pos: Vector3, size: Vector3, rot_x_deg: float, material: Material, surface: String = "concrete") -> StaticBody3D:
	var body := box(parent, pos, size, material, surface)
	body.rotation.x = deg_to_rad(rot_x_deg)
	return body


static func visual_box(parent: Node, pos: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape_mesh := BoxMesh.new()
	shape_mesh.size = size
	mesh.mesh = shape_mesh
	mesh.material_override = material
	mesh.position = pos
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh


static func pole(parent: Node, pos: Vector3, radius: float, height: float, material: Material, surface: String = "metal") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", surface)
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	mesh.mesh = cyl
	mesh.material_override = material
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


static func spot(parent: Node, pos: Vector3, rot: Vector3, color: Color, energy: float, reach: float, shadows: bool) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.position = pos
	light.rotation_degrees = rot
	light.light_color = color
	light.light_energy = energy
	light.spot_range = reach
	light.spot_angle = 42.0
	light.shadow_enabled = shadows
	light.set_meta("wants_shadow", shadows)
	light.add_to_group("dyn_light")
	parent.add_child(light)
	return light


static func omni(parent: Node, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = false
	light.set_meta("wants_shadow", false)
	light.add_to_group("dyn_light")
	parent.add_child(light)
	return light


static func neon_strip(parent: Node, pos: Vector3, size: Vector3) -> MeshInstance3D:
	var mat := Materials.weapon(Color(0.4, 1.0, 0.65), 0.1, 0.25, Color(0.35, 1.0, 0.6), 4.0)
	return visual_box(parent, pos, size, mat)


static func canister(parent: Node, pos: Vector3, node_name: String) -> StaticBody3D:
	var body := ExplosiveCanister.new()
	body.name = node_name
	body.position = pos + Vector3(0, 0.55, 0)
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", "metal")
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.28
	cyl.height = 1.1
	cyl.material = Materials.metal(Color(0.25, 0.28, 0.27))
	mesh.mesh = cyl
	body.add_child(mesh)
	var band := MeshInstance3D.new()
	var band_mesh := CylinderMesh.new()
	band_mesh.top_radius = 0.3
	band_mesh.bottom_radius = 0.3
	band_mesh.height = 0.12
	band_mesh.material = Materials.stripe()
	band.mesh = band_mesh
	band.position.y = 0.15
	body.add_child(band)
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.1
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


static func glass_panel(parent: Node, pos: Vector3, size: Vector3, node_name: String) -> StaticBody3D:
	var body := BreakableGlass.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", "glass")
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh.mesh = box_mesh
	mesh.material_override = Materials.glass()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body


static func sign(parent: Node, pos: Vector3, text: String) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = 64
	label.pixel_size = 0.004
	label.modulate = Color(0.7, 1.0, 0.82)
	label.outline_size = 6
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	parent.add_child(label)
	return label


static func dust(parent: Node, pos: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var particles := GPUParticles3D.new()
	particles.position = pos
	particles.amount = 40
	particles.lifetime = 7.0
	particles.visibility_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 10, 40))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(16, 2, 12)
	process.direction = Vector3(0.1, 1, 0)
	process.spread = 20.0
	process.initial_velocity_min = 0.05
	process.initial_velocity_max = 0.25
	process.gravity = Vector3(0, 0.02, 0)
	process.scale_min = 0.02
	process.scale_max = 0.06
	particles.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	quad.material = Materials.unshaded(Color(0.8, 0.9, 0.85, 0.18), 0.4)
	particles.draw_pass_1 = quad
	parent.add_child(particles)
