class_name WeaponViewmodel
extends Node3D

var bob: Node3D
var weapon_root: Node3D
var model: Node3D
var parts := {}
var muzzle_local := Vector3(0, 0.04, -0.5)
var eject_local := Vector3(0.04, 0.05, -0.05)
var mag_rest := Vector3.ZERO
var action_rest := Vector3.ZERO
var ads := 0.0
var kick := 0.0
var sway := Vector2.ZERO
var bob_phase := 0.0
var playing := false
var anim := ""
var clip_time := 0.0
var clip_len := 1.0


func _ready() -> void:
	bob = Node3D.new()
	bob.name = "Bob"
	add_child(bob)
	_build_arms()


func set_weapon(id: String) -> void:
	if model != null:
		model.queue_free()
	model = WeaponMeshFactory.build(id, 0.7)
	if weapon_root == null:
		weapon_root = Node3D.new()
		weapon_root.name = "WeaponRoot"
		bob.add_child(weapon_root)
	weapon_root.add_child(model)
	parts = model.get_meta("parts")
	muzzle_local = model.get_meta("muzzle")
	eject_local = model.get_meta("eject")
	mag_rest = parts["mag"].position if parts.has("mag") else Vector3.ZERO
	action_rest = parts["action"].position if parts.has("action") else Vector3.ZERO
	playing = false
	_reset_pose()


func muzzle_global() -> Vector3:
	if model == null:
		return global_position
	return model.global_transform * muzzle_local


func eject_global() -> Vector3:
	if model == null:
		return global_position
	return model.global_transform * eject_local


func eject_direction() -> Vector3:
	if model == null:
		return global_basis.x
	return model.global_transform.basis.x


func play_fire() -> void:
	kick = 1.0
	if parts.has("action"):
		parts["action"].position = action_rest + Vector3(0, 0, 0.035)


func play_draw() -> void:
	_start("draw", 0.24)


func play_reload(shells: bool) -> void:
	_start("shell" if shells else "mag", 1.0)


func play_inspect() -> void:
	_start("inspect", 2.2)


func update_motion(speed: float, grounded: bool, sprinting: bool, crouch: float, look: Vector2, delta: float) -> void:
	sway = sway.lerp(Vector2(-look.x, look.y) * 0.0012, 1.0 - exp(-10.0 * delta))
	sway = sway.limit_length(0.06)
	rotation.x = sway.y * 0.45
	rotation.y = sway.x
	kick = move_toward(kick, 0.0, delta * 9.0)
	var amp := 0.0
	if grounded and speed > 0.5 and SettingsManager.b("head_bob"):
		bob_phase += delta * speed * 1.45
		amp = 0.01 if not sprinting else 0.018
		if crouch > 0.5:
			amp *= 0.4
	bob.position = Vector3(cos(bob_phase) * amp, absf(sin(bob_phase * 2.0)) * amp, 0.0)
	var hip := Vector3(0.2, -0.17, -0.38)
	var aim := Vector3(0.0, -0.132, -0.3)
	position = hip.lerp(aim, ads) + Vector3(0, 0, kick * 0.045)
	if weapon_root != null:
		weapon_root.position.z = kick * 0.03
		if not playing and parts.has("action"):
			parts["action"].position = parts["action"].position.lerp(action_rest, 1.0 - exp(-14.0 * delta))
	if playing:
		clip_time += delta
		var u := clampf(clip_time / clip_len, 0.0, 1.0)
		_apply_anim(u)
		if u >= 1.0:
			playing = false
			_reset_pose()


func _start(next: String, length: float) -> void:
	anim = next
	clip_len = maxf(0.05, length)
	clip_time = 0.0
	playing = true


func _apply_anim(u: float) -> void:
	if weapon_root == null:
		return
	if anim == "draw":
		weapon_root.position.y = lerpf(-0.22, 0.0, u)
		weapon_root.rotation.x = lerpf(0.45, 0.0, u)
	elif anim == "inspect":
		weapon_root.rotation.y = sin(u * PI) * 1.15
		weapon_root.rotation.x = sin(u * PI) * 0.28
		if parts.has("action"):
			parts["action"].position = action_rest + Vector3(0, 0, sin(u * PI * 2.0) * 0.03)
	elif anim == "shell":
		if parts.has("action"):
			parts["action"].position = action_rest + Vector3(0, 0, sin(u * PI) * 0.09)
		weapon_root.rotation.z = sin(u * PI) * 0.08
	else:
		weapon_root.rotation.z = sin(u * PI) * 0.32
		if parts.has("mag"):
			var drop := 0.0
			if u < 0.32:
				drop = u / 0.32
			elif u < 0.62:
				drop = 1.0
			else:
				drop = 1.0 - (u - 0.62) / 0.38
			parts["mag"].position = mag_rest + Vector3(0, -0.24 * drop, 0.06 * drop)
		if parts.has("action") and u > 0.68:
			parts["action"].position = action_rest + Vector3(0, 0, sin((u - 0.68) / 0.32 * PI) * 0.05)


func _reset_pose() -> void:
	if weapon_root != null:
		weapon_root.position = Vector3.ZERO
		weapon_root.rotation = Vector3.ZERO
	if parts.has("mag"):
		parts["mag"].position = mag_rest
	if parts.has("action"):
		parts["action"].position = action_rest


func _build_arms() -> void:
	var arms := Node3D.new()
	arms.name = "Arms"
	bob.add_child(arms)
	var sleeve := Materials.weapon(Color(0.22, 0.23, 0.24), 0.15, 0.55)
	var glove := Materials.weapon(Color(0.16, 0.15, 0.14), 0.04, 0.82)
	var right := MeshInstance3D.new()
	var arm_mesh := CapsuleMesh.new()
	arm_mesh.radius = 0.035
	arm_mesh.height = 0.28
	arm_mesh.radial_segments = 10
	right.mesh = arm_mesh
	right.position = Vector3(0.11, -0.05, 0.04)
	right.rotation_degrees = Vector3(78, 12, 0)
	right.material_override = sleeve
	right.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arms.add_child(right)
	var right_glove := MeshInstance3D.new()
	var glove_mesh := SphereMesh.new()
	glove_mesh.radius = 0.045
	glove_mesh.height = 0.08
	glove_mesh.radial_segments = 10
	right_glove.mesh = glove_mesh
	right_glove.position = Vector3(0.16, -0.1, -0.06)
	right_glove.material_override = glove
	right_glove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arms.add_child(right_glove)
	var left := MeshInstance3D.new()
	left.mesh = arm_mesh
	left.position = Vector3(-0.02, -0.07, 0.02)
	left.rotation_degrees = Vector3(70, -24, 10)
	left.material_override = sleeve
	left.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arms.add_child(left)
	var left_glove := MeshInstance3D.new()
	left_glove.mesh = glove_mesh
	left_glove.position = Vector3(-0.06, -0.12, -0.08)
	left_glove.material_override = glove
	left_glove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arms.add_child(left_glove)
