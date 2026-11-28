class_name CharacterVisual
extends Node3D

var parts := {}
var skin_id := "night_ops"
var crouch := 0.0
var aim_pitch := 0.0
var dead := false
var speed := 0.0
var aim_weight := 0.0
var phase := 0.0
var weapon_kick := 0.0
var weapon_anchor: Node3D


func _ready() -> void:
	_build()
	apply_skin(skin_id)


func _process(delta: float) -> void:
	phase += delta * (2.0 + speed * 1.4)
	weapon_kick = move_toward(weapon_kick, 0.0, delta * 8.0)
	var swing := sin(phase) * clampf(speed / 5.5, 0.0, 1.0)
	var breathe := sin(Time.get_ticks_msec() / 1000.0 * 1.6) * 0.015
	var hips: Node3D = parts["hips"]
	hips.position.y = lerpf(0.96, 0.62, crouch)
	var torso: Node3D = parts["torso"]
	torso.rotation.x = crouch * 0.45 + aim_weight * 0.12 + breathe
	torso.rotation.y = sin(phase * 0.5) * swing * 0.08
	parts["thigh_l"].rotation.x = swing * 0.7
	parts["thigh_r"].rotation.x = -swing * 0.7
	parts["shin_l"].rotation.x = maxf(0.0, -swing) * 0.8
	parts["shin_r"].rotation.x = maxf(0.0, swing) * 0.8
	var arm_aim := -1.15 * aim_weight - aim_pitch * 0.6
	parts["arm_l"].rotation.x = -swing * 0.55 * (1.0 - aim_weight) + arm_aim
	parts["arm_r"].rotation.x = swing * 0.45 * (1.0 - aim_weight) + arm_aim - weapon_kick * 0.2
	parts["arm_r"].rotation.z = -0.15 * aim_weight
	if weapon_anchor != null:
		weapon_anchor.position = Vector3(0, -0.02, -0.08) + Vector3(0, 0, weapon_kick * 0.06)
	rotation.x = lerpf(rotation.x, 1.25 if dead else 0.0, 1.0 - exp(-8.0 * delta))
	position.y = lerpf(position.y, 0.15 if dead else 0.0, 1.0 - exp(-8.0 * delta))


func set_motion(new_speed: float, new_crouch: float, new_aim: float, is_dead: bool) -> void:
	speed = new_speed
	crouch = new_crouch
	aim_weight = new_aim
	dead = is_dead


func kick_weapon() -> void:
	weapon_kick = 1.0


func apply_skin(id: String) -> void:
	skin_id = id
	if parts.is_empty():
		return
	var colors := SkinCatalog.colors(id)
	_paint("armor", colors.armor, float(colors.metal), 0.55, Color(0, 0, 0), 0.0)
	_paint("joint", colors.joint, 0.05, 0.75, Color(0, 0, 0), 0.0)
	_paint("visor", colors.visor, 0.1, 0.15, colors.visor, float(colors.visor_energy))
	_paint("trim", colors.trim, float(colors.metal), 0.35, colors.trim, float(colors.trim_energy))


func attach_weapon(id: String) -> void:
	if weapon_anchor == null:
		return
	for child in weapon_anchor.get_children():
		child.queue_free()
	var weapon := WeaponMeshFactory.build(id, 0.9)
	weapon_anchor.add_child(weapon)


func _paint(slot: String, albedo: Color, metallic: float, roughness: float, emission: Color, energy: float) -> void:
	var material := Materials.weapon(albedo, metallic, roughness, emission, energy)
	for node in parts.values():
		if node is MeshInstance3D and str(node.get_meta("slot", "")) == slot:
			node.material_override = material


func _build() -> void:
	var hips := _node("hips", null, Vector3(0, 0.96, 0))
	parts["hips"] = hips
	var torso := _box(hips, "torso", Vector3(0.42, 0.42, 0.24), Vector3(0, 0.28, 0), "armor")
	_box(torso, "chest", Vector3(0.36, 0.22, 0.08), Vector3(0, 0.06, -0.14), "trim")
	var head := _box(torso, "head", Vector3(0.22, 0.24, 0.22), Vector3(0, 0.38, 0), "armor")
	_box(head, "helmet", Vector3(0.26, 0.16, 0.26), Vector3(0, 0.08, 0), "armor")
	_box(head, "visor", Vector3(0.18, 0.07, 0.05), Vector3(0, 0.01, -0.12), "visor")
	_box(head, "jaw", Vector3(0.18, 0.06, 0.08), Vector3(0, -0.08, -0.06), "trim")
	_box(torso, "vest", Vector3(0.4, 0.28, 0.1), Vector3(0, 0.02, -0.12), "armor")
	_box(torso, "pouch_l", Vector3(0.08, 0.1, 0.04), Vector3(-0.1, -0.08, -0.16), "trim")
	_box(torso, "pouch_r", Vector3(0.08, 0.1, 0.04), Vector3(0.1, -0.08, -0.16), "trim")
	_box(torso, "pack", Vector3(0.28, 0.32, 0.12), Vector3(0, 0.02, 0.16), "armor")
	_box(torso, "shoulder_l", Vector3(0.14, 0.08, 0.16), Vector3(-0.24, 0.16, 0), "trim")
	_box(torso, "shoulder_r", Vector3(0.14, 0.08, 0.16), Vector3(0.24, 0.16, 0), "trim")
	_box(hips, "belt", Vector3(0.4, 0.06, 0.22), Vector3(0, 0.02, 0), "trim")
	_box(torso, "radio", Vector3(0.06, 0.1, 0.04), Vector3(0.16, 0.12, 0.12), "trim")
	_arm(torso, "l", -1.0)
	_arm(torso, "r", 1.0)
	_leg(hips, "l", -1.0)
	_leg(hips, "r", 1.0)
	weapon_anchor = _node("weapon", parts["hand_r"], Vector3(0, -0.02, -0.08))


func _arm(torso: Node3D, side: String, sign: float) -> void:
	var arm := _node("arm_" + side, torso, Vector3(0.28 * sign, 0.12, 0))
	parts["arm_" + side] = arm
	_box(arm, "upper_" + side, Vector3(0.12, 0.28, 0.12), Vector3(0, -0.16, 0), "armor")
	var forearm := _node("fore_" + side, arm, Vector3(0, -0.32, 0))
	parts["fore_" + side] = forearm
	_box(forearm, "lower_" + side, Vector3(0.1, 0.26, 0.1), Vector3(0, -0.14, 0), "joint")
	var hand := _box(forearm, "hand_" + side, Vector3(0.08, 0.08, 0.1), Vector3(0, -0.3, -0.02), "joint")
	parts["hand_" + side] = hand


func _leg(hips: Node3D, side: String, sign: float) -> void:
	var thigh := _node("thigh_" + side, hips, Vector3(0.12 * sign, -0.04, 0))
	parts["thigh_" + side] = thigh
	_box(thigh, "thigh_mesh_" + side, Vector3(0.14, 0.36, 0.14), Vector3(0, -0.2, 0), "armor")
	var shin := _node("shin_" + side, thigh, Vector3(0, -0.4, 0))
	parts["shin_" + side] = shin
	_box(shin, "shin_mesh_" + side, Vector3(0.12, 0.34, 0.12), Vector3(0, -0.18, 0), "joint")
	_box(shin, "boot_" + side, Vector3(0.14, 0.12, 0.24), Vector3(0, -0.38, -0.04), "trim")
	_box(thigh, "knee_" + side, Vector3(0.12, 0.08, 0.08), Vector3(0, -0.36, -0.06), "trim")


func _node(name: String, parent: Node, pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = name
	node.position = pos
	if parent == null:
		add_child(node)
	else:
		parent.add_child(node)
	return node


func _box(parent: Node, name: String, size: Vector3, pos: Vector3, slot: String) -> MeshInstance3D:
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = name
	mesh_node.mesh = _body_mesh(name, size)
	mesh_node.position = pos
	mesh_node.set_meta("slot", slot)
	parent.add_child(mesh_node)
	parts[name] = mesh_node
	return mesh_node


func _body_mesh(name: String, size: Vector3) -> Mesh:
	if name == "head" or name == "helmet":
		var sphere := SphereMesh.new()
		sphere.radius = maxf(size.x, size.z) * 0.52
		sphere.height = size.y * 1.05
		sphere.radial_segments = 16
		sphere.rings = 8
		return sphere
	if name.begins_with("upper_") or name.begins_with("lower_") or name.begins_with("thigh_mesh") or name.begins_with("shin_mesh"):
		var capsule := CapsuleMesh.new()
		capsule.radius = minf(size.x, size.z) * 0.42
		capsule.height = maxf(size.y, capsule.radius * 2.35)
		capsule.radial_segments = 12
		capsule.rings = 4
		return capsule
	var box := BoxMesh.new()
	box.size = size
	return box
