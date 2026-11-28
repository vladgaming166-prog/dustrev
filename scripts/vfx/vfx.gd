class_name Vfx
extends RefCounted

static var _decals: Array[Node] = []
static var _casings: Array[Node] = []


static func muzzle_at(parent: Node, pos: Vector3, dir: Vector3) -> void:
	if parent == null or DisplayServer.get_name() == "headless":
		return
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.86, 0.55)
	flash.light_energy = 8.0
	flash.omni_range = 4.5
	flash.shadow_enabled = false
	parent.add_child(flash)
	flash.global_position = pos
	var cone := MeshInstance3D.new()
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.01
	cone_mesh.bottom_radius = 0.045
	cone_mesh.height = 0.16
	cone.mesh = cone_mesh
	var cone_mat := StandardMaterial3D.new()
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.albedo_color = Color(1.0, 0.78, 0.4, 0.8)
	cone_mat.emission_enabled = true
	cone_mat.emission = Color(1.0, 0.7, 0.3)
	cone_mat.emission_energy_multiplier = 4.0
	cone.material_override = cone_mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.add_child(cone)
	cone.global_position = pos + dir * 0.08
	var aim := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	var up := Vector3.UP if absf(aim.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	cone.basis = Basis.looking_at(aim, up)
	cone.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var puff := GPUParticles3D.new()
	puff.one_shot = true
	puff.explosiveness = 1.0
	puff.amount = 6
	puff.lifetime = 0.08
	puff.position = Vector3.ZERO
	var process := ParticleProcessMaterial.new()
	process.direction = dir
	process.spread = 18.0
	process.initial_velocity_min = 1.0
	process.initial_velocity_max = 3.0
	process.gravity = Vector3.ZERO
	process.scale_min = 0.05
	process.scale_max = 0.12
	puff.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.12, 0.12)
	quad.material = Materials.unshaded(Color(1, 0.85, 0.5, 0.9), 4.0)
	puff.draw_pass_1 = quad
	flash.add_child(puff)
	puff.emitting = true
	var tween := parent.create_tween()
	tween.tween_property(flash, "light_energy", 0.0, 0.05)
	tween.tween_callback(flash.queue_free)


static func tracer(parent: Node, from: Vector3, to: Vector3) -> void:
	if parent == null or DisplayServer.get_name() == "headless":
		return
	var length := from.distance_to(to)
	if length < 0.05:
		return
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.012
	mesh.bottom_radius = 0.012
	mesh.height = length
	mesh.material = Materials.unshaded(Color(1.0, 0.94, 0.75, 0.85), 3.0)
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	inst.global_position = (from + to) * 0.5
	inst.basis = _basis_y((to - from).normalized())
	var timer := parent.get_tree().create_timer(0.05)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(inst):
			inst.queue_free()
	)


static func impact(parent: Node, point: Vector3, normal: Vector3, surface: String) -> void:
	if parent == null:
		return
	AudioManager.play_3d("impact_%s" % surface, point, -4.0, "SFX")
	if DisplayServer.get_name() == "headless":
		return
	var sparks := GPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.amount = 8
	sparks.lifetime = 0.22
	var process := ParticleProcessMaterial.new()
	process.direction = normal
	process.spread = 40.0
	process.initial_velocity_min = 1.2
	process.initial_velocity_max = 3.5
	process.gravity = Vector3(0, -6, 0)
	sparks.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.06, 0.06)
	var color := Color(0.8, 0.85, 0.8) if surface == "concrete" else Color(0.7, 1.0, 0.8)
	quad.material = Materials.unshaded(color, 2.0)
	sparks.draw_pass_1 = quad
	parent.add_child(sparks)
	sparks.global_position = point + normal * 0.03
	sparks.emitting = true
	var timer := parent.get_tree().create_timer(0.4)
	timer.timeout.connect(sparks.queue_free)
	var decal := Decal.new()
	var hole := Materials.tex("bullet_hole")
	if hole != null:
		decal.texture_albedo = hole
	decal.size = Vector3(0.16, 0.22, 0.16)
	decal.albedo_mix = 0.85
	decal.modulate = Color(0.15, 0.16, 0.15, 0.9)
	parent.add_child(decal)
	decal.global_position = point + normal * 0.02
	if normal.length() > 0.01:
		var up := Vector3.RIGHT if absf(normal.normalized().dot(Vector3.UP)) > 0.92 else Vector3.UP
		decal.basis = Basis.looking_at(normal.normalized(), up)
	_decals.append(decal)
	while _decals.size() > 40:
		var old: Node = _decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()


static func casing(parent: Node, pos: Vector3, velocity: Vector3) -> void:
	if parent == null or DisplayServer.get_name() == "headless":
		return
	var body := RigidBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 1
	body.mass = 0.02
	body.continuous_cd = false
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.008
	cyl.bottom_radius = 0.008
	cyl.height = 0.028
	cyl.material = Materials.weapon(Color(0.85, 0.72, 0.35), 0.9, 0.28)
	mesh.mesh = cyl
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.008
	capsule.height = 0.028
	shape.shape = capsule
	body.add_child(shape)
	parent.add_child(body)
	body.global_position = pos
	body.linear_velocity = velocity
	body.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-10, 10), randf_range(-20, 20))
	_casings.append(body)
	while _casings.size() > 24:
		var old: Node = _casings.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var timer := parent.get_tree().create_timer(4.0)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(body):
			body.queue_free()
	)


static func explosion(parent: Node, pos: Vector3) -> void:
	AudioManager.play_3d("explosion", pos, 2.0, "SFX")
	if parent == null or DisplayServer.get_name() == "headless":
		return
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.35)
	light.light_energy = 18.0
	light.omni_range = 10.0
	light.shadow_enabled = false
	parent.add_child(light)
	light.global_position = pos
	var sparks := GPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.92
	sparks.amount = 28
	sparks.lifetime = 0.45
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 80.0
	process.initial_velocity_min = 3.0
	process.initial_velocity_max = 8.0
	process.gravity = Vector3(0, -8, 0)
	sparks.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.18, 0.18)
	quad.material = Materials.unshaded(Color(1.0, 0.65, 0.25, 0.9), 5.0)
	sparks.draw_pass_1 = quad
	light.add_child(sparks)
	sparks.emitting = true
	var tween := parent.create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.35)
	tween.tween_callback(light.queue_free)


static func glass_burst(parent: Node, pos: Vector3) -> void:
	AudioManager.play_3d("impact_glass", pos, 1.0, "SFX")
	if parent == null or DisplayServer.get_name() == "headless":
		return
	var sparks := GPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 16
	sparks.lifetime = 0.4
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 70.0
	process.initial_velocity_min = 1.5
	process.initial_velocity_max = 4.0
	process.gravity = Vector3(0, -7, 0)
	sparks.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.1)
	quad.material = Materials.unshaded(Color(0.8, 1.0, 0.9, 0.8), 2.0)
	sparks.draw_pass_1 = quad
	parent.add_child(sparks)
	sparks.global_position = pos
	sparks.emitting = true
	var timer := parent.get_tree().create_timer(0.6)
	timer.timeout.connect(sparks.queue_free)


static func _basis_y(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var x := y.cross(Vector3.FORWARD)
	if x.length() < 0.001:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)
