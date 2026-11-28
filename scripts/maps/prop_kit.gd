class_name PropKit
extends RefCounted

static var _meshes := {}


static func dress_dust(parent: Node3D) -> void:
	var rust := Materials.container(Color(0.78, 0.32, 0.18))
	var olive := Materials.container(Color(0.34, 0.4, 0.28))
	var white := Materials.container(Color(0.82, 0.83, 0.8))
	var steel := Materials.metal(Color(0.62, 0.64, 0.63))
	var crate := Materials.crate()
	_container_shell(parent, Vector3(-12, 1.3, -8), Vector3(2.6, 2.6, 6.4), rust)
	_container_shell(parent, Vector3(-12, 1.3, 7.5), Vector3(2.6, 2.6, 6.2), white)
	_container_shell(parent, Vector3(-12, 3.9, 7.5), Vector3(2.6, 2.6, 6.2), olive)
	_container_shell(parent, Vector3(12.5, 1.3, -6), Vector3(6.4, 2.6, 2.6), olive)
	_container_shell(parent, Vector3(13, 1.3, 8), Vector3(2.6, 2.6, 5.4), rust)
	_pipe(parent, Vector3(-24, 5.4, -21.8), Vector3(24, 5.4, -21.8), 0.09, steel)
	_pipe(parent, Vector3(-24, 5.4, 21.8), Vector3(24, 5.4, 21.8), 0.09, steel)
	_pipe(parent, Vector3(-27.6, 4.2, -18), Vector3(-27.6, 4.2, 18), 0.07, steel)
	_pipe(parent, Vector3(27.6, 4.2, -18), Vector3(27.6, 4.2, 18), 0.07, steel)
	_pipe(parent, Vector3(-12, 2.7, -4.6), Vector3(-12, 2.7, 4.2), 0.05, steel)
	_hanging_cables(parent, Vector3(0, 6.3, 0), 14)
	_vent_row(parent, Vector3(0, 2.4, -21.9), Vector3(1, 0, 0), 8)
	_vent_row(parent, Vector3(0, 2.4, 21.9), Vector3(1, 0, 0), 8)
	_floods(parent, [Vector3(-20, 6.5, -16), Vector3(0, 6.5, -16), Vector3(20, 6.5, -16), Vector3(-20, 6.5, 16), Vector3(0, 6.5, 16), Vector3(20, 6.5, 16)])
	_lane_marks(parent, 18)
	_hazard_edge(parent, Vector3(-5.2, 1.72, 9.2), Vector3(3.4, 0.02, 7.2), -26.0)
	_hazard_edge(parent, Vector3(5.2, 1.72, 9.2), Vector3(3.4, 0.02, 7.2), -26.0)
	_crate_cluster(parent, Vector3(-22.2, 0, -16.5), crate)
	_crate_cluster(parent, Vector3(22.4, 0, 16.2), crate)
	_barrel_cluster(parent, Vector3(16.5, 0, -14.5), steel)
	_barrel_cluster(parent, Vector3(-16.8, 0, 15.2), steel)
	_guardrail(parent, Vector3(-7.2, 3.45, 15.2), Vector3(7.2, 3.45, 15.2), steel)
	_guardrail(parent, Vector3(0, 3.45, 18.05), Vector3(0, 3.45, 12.4), steel)
	_wall_ribs(parent, Vector3(0, 3.2, -22.15), Vector3(48, 5.4, 0.08), true, Materials.concrete(Color(0.78, 0.76, 0.72)))
	_wall_ribs(parent, Vector3(0, 3.2, 22.15), Vector3(48, 5.4, 0.08), true, Materials.concrete(Color(0.78, 0.76, 0.72)))
	_occluder(parent, Vector3(0, 3.5, -22.5), Vector3(58, 7, 1))
	_occluder(parent, Vector3(0, 3.5, 22.5), Vector3(58, 7, 1))
	_occluder(parent, Vector3(-28.5, 3.5, 0), Vector3(1, 7, 46))
	_occluder(parent, Vector3(28.5, 3.5, 0), Vector3(1, 7, 46))


static func dress_neon(parent: Node3D) -> void:
	var steel := Materials.metal(Color(0.7, 0.74, 0.72))
	var panel := Materials.panel(Color(0.55, 0.6, 0.58))
	_wall_ribs(parent, Vector3(0, 3.6, -23.7), Vector3(40, 6.2, 0.06), true, panel)
	_wall_ribs(parent, Vector3(0, 3.6, 23.7), Vector3(40, 6.2, 0.06), true, panel)
	_wall_ribs(parent, Vector3(-23.7, 3.6, 0), Vector3(0.06, 6.2, 40), false, panel)
	_wall_ribs(parent, Vector3(23.7, 3.6, 0), Vector3(0.06, 6.2, 40), false, panel)
	_pipe(parent, Vector3(-20, 6.6, -20), Vector3(20, 6.6, -20), 0.06, steel)
	_pipe(parent, Vector3(-20, 6.6, 20), Vector3(20, 6.6, 20), 0.06, steel)
	_pipe(parent, Vector3(-20, 6.6, -20), Vector3(-20, 6.6, 20), 0.06, steel)
	_pipe(parent, Vector3(20, 6.6, -20), Vector3(20, 6.6, 20), 0.06, steel)
	_ceiling_grid(parent)
	_neon_rails(parent)
	for x in [-7.0, 7.0]:
		for z in [-7.0, 7.0]:
			_column_rings(parent, Vector3(x, 3.4, z), steel)
	_vent_row(parent, Vector3(-23.6, 5.2, 0), Vector3(0, 0, 1), 6)
	_vent_row(parent, Vector3(23.6, 5.2, 0), Vector3(0, 0, 1), 6)
	_occluder(parent, Vector3(0, 3.6, -24.2), Vector3(48, 7.2, 0.8))
	_occluder(parent, Vector3(0, 3.6, 24.2), Vector3(48, 7.2, 0.8))
	_occluder(parent, Vector3(-24.2, 3.6, 0), Vector3(0.8, 7.2, 48))
	_occluder(parent, Vector3(24.2, 3.6, 0), Vector3(0.8, 7.2, 48))


static func _container_shell(parent: Node, center: Vector3, size: Vector3, material: Material) -> void:
	var gap := 0.045
	_place_panel(parent, center + Vector3(size.x * 0.5 + gap, 0, 0), size.z, size.y, PI * 0.5, material, int(size.z / 0.22))
	_place_panel(parent, center + Vector3(-size.x * 0.5 - gap, 0, 0), size.z, size.y, PI * 0.5, material, int(size.z / 0.22))
	_place_panel(parent, center + Vector3(0, 0, size.z * 0.5 + gap), size.x, size.y, 0.0, material, int(size.x / 0.22))
	_place_panel(parent, center + Vector3(0, 0, -size.z * 0.5 - gap), size.x, size.y, 0.0, material, int(size.x / 0.22))
	var roof := _flat(size.x * 0.96, size.z * 0.96)
	var top := MeshInstance3D.new()
	top.mesh = roof
	top.material_override = material
	top.position = center + Vector3(0, size.y * 0.5 + 0.02, 0)
	top.rotation.x = -PI * 0.5
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(top)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			LevelKit.visual_box(parent, center + Vector3(sx * size.x * 0.48, 0, sz * size.z * 0.48), Vector3(0.12, size.y + 0.08, 0.12), material)


static func _place_panel(parent: Node, pos: Vector3, width: float, height: float, yaw: float, material: Material, waves: int) -> void:
	var mesh_node := MeshInstance3D.new()
	mesh_node.mesh = _corrugated(width, height, 0.035, maxi(waves, 4))
	mesh_node.material_override = material
	mesh_node.position = pos
	mesh_node.rotation.y = yaw
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_node.visibility_range_end = 55.0
	parent.add_child(mesh_node)


static func _corrugated(width: float, height: float, amplitude: float, waves: int) -> ArrayMesh:
	var key := "c:%d:%d:%d" % [int(width * 100.0), int(height * 100.0), waves]
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := waves * 2
	var rows := 6
	for y in rows + 1:
		for x in cols + 1:
			var u := float(x) / float(cols)
			var v := float(y) / float(rows)
			var wave := sin(u * float(waves) * TAU) * amplitude
			st.set_uv(Vector2(u * float(waves) * 0.35, v * height))
			st.set_normal(Vector3(-cos(u * float(waves) * TAU), 0.0, 1.0).normalized())
			st.add_vertex(Vector3((u - 0.5) * width, (v - 0.5) * height, wave))
	for y in rows:
		for x in cols:
			var i := y * (cols + 1) + x
			st.add_index(i)
			st.add_index(i + cols + 1)
			st.add_index(i + 1)
			st.add_index(i + 1)
			st.add_index(i + cols + 1)
			st.add_index(i + cols + 2)
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh


static func _flat(width: float, depth: float) -> ArrayMesh:
	var key := "f:%d:%d" % [int(width * 100.0), int(depth * 100.0)]
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var hw := width * 0.5
	var hd := depth * 0.5
	st.set_uv(Vector2(0, 0))
	st.add_vertex(Vector3(-hw, -hd, 0))
	st.set_uv(Vector2(1, 0))
	st.add_vertex(Vector3(hw, -hd, 0))
	st.set_uv(Vector2(1, 1))
	st.add_vertex(Vector3(hw, hd, 0))
	st.set_uv(Vector2(0, 1))
	st.add_vertex(Vector3(-hw, hd, 0))
	st.add_index(0)
	st.add_index(1)
	st.add_index(2)
	st.add_index(0)
	st.add_index(2)
	st.add_index(3)
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh


static func _pipe(parent: Node, a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var dir := b - a
	var length := dir.length()
	if length < 0.2:
		return
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 10
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = (a + b) * 0.5
	var axis := dir / length
	var up := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	node.basis = Basis.looking_at(axis, up)
	node.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	var steps := int(length / 1.6)
	for i in steps:
		var t := float(i) / float(maxi(steps - 1, 1))
		var ring := MeshInstance3D.new()
		var cuff := CylinderMesh.new()
		cuff.top_radius = radius * 1.35
		cuff.bottom_radius = radius * 1.35
		cuff.height = 0.06
		ring.mesh = cuff
		ring.material_override = material
		ring.position = a.lerp(b, t)
		ring.basis = node.basis
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(ring)


static func _hanging_cables(parent: Node, origin: Vector3, count: int) -> void:
	var mat := Materials.rubber()
	for i in count:
		var x := -12.0 + float(i) * 1.8
		var previous := origin + Vector3(x, 0.15, -8)
		for step in 6:
			var t := float(step + 1) / 6.0
			var sag := sin(t * PI) * 1.15
			var point := origin + Vector3(x, 0.15 - sag, lerpf(-8.0, 8.0, t))
			_pipe(parent, previous, point, 0.012, mat)
			previous = point


static func _vent_row(parent: Node, origin: Vector3, axis: Vector3, count: int) -> void:
	var mat := Materials.metal(Color(0.4, 0.42, 0.41))
	for i in count:
		var pos := origin + axis * ((float(i) - float(count) * 0.5) * 4.2)
		var vent := MeshInstance3D.new()
		vent.mesh = _grille()
		vent.material_override = mat
		vent.position = pos
		vent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if absf(axis.x) > 0.5:
			vent.rotation.y = PI * 0.5
		parent.add_child(vent)


static func _grille() -> ArrayMesh:
	if _meshes.has("grille"):
		return _meshes["grille"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var index := 0
	for i in 7:
		var y := -0.45 + float(i) * 0.15
		index = _quad(st, index, Vector3(-0.55, y, 0.02), Vector3(1.1, 0.035, 0.02))
		index = _quad(st, index, Vector3(-0.55 + float(i) * 0.16, -0.45, 0.03), Vector3(0.03, 0.9, 0.02))
	var mesh := st.commit()
	_meshes["grille"] = mesh
	return mesh


static func _quad(st: SurfaceTool, index: int, origin: Vector3, size: Vector3) -> int:
	st.set_normal(Vector3(0, 0, 1))
	st.set_uv(Vector2(0, 0))
	st.add_vertex(origin)
	st.set_uv(Vector2(1, 0))
	st.add_vertex(origin + Vector3(size.x, 0, 0))
	st.set_uv(Vector2(1, 1))
	st.add_vertex(origin + Vector3(size.x, size.y, 0))
	st.set_uv(Vector2(0, 1))
	st.add_vertex(origin + Vector3(0, size.y, 0))
	st.add_index(index)
	st.add_index(index + 1)
	st.add_index(index + 2)
	st.add_index(index)
	st.add_index(index + 2)
	st.add_index(index + 3)
	return index + 4


static func _floods(parent: Node, points: Array) -> void:
	var mat := Materials.metal(Color(0.3, 0.32, 0.31))
	for point in points:
		var pos: Vector3 = point
		LevelKit.visual_box(parent, pos, Vector3(0.55, 0.12, 0.28), mat)
		LevelKit.visual_box(parent, pos + Vector3(0, 0.16, 0), Vector3(0.08, 0.22, 0.08), mat)
		LevelKit.omni(parent, pos + Vector3(0, -0.35, 0), Color(1.0, 0.93, 0.82), 2.4, 9.0)


static func _lane_marks(parent: Node, count: int) -> void:
	var mat := Materials.hazard()
	for i in count:
		var z := -16.0 + float(i) * 1.9
		LevelKit.visual_box(parent, Vector3(0, 0.025, z), Vector3(0.12, 0.01, 0.7), mat)


static func _hazard_edge(parent: Node, pos: Vector3, size: Vector3, rot_x: float) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size.x, 0.02, size.z)
	node.mesh = box
	node.material_override = Materials.hazard()
	node.position = pos
	node.rotation.x = deg_to_rad(rot_x)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _crate_cluster(parent: Node, origin: Vector3, material: Material) -> void:
	LevelKit.visual_box(parent, origin + Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.9), material)
	LevelKit.visual_box(parent, origin + Vector3(0.7, 0.22, 0.35), Vector3(0.55, 0.44, 0.55), material)
	LevelKit.visual_box(parent, origin + Vector3(-0.15, 0.85, 0.1), Vector3(0.5, 0.4, 0.5), material)


static func _barrel_cluster(parent: Node, origin: Vector3, material: Material) -> void:
	for offset in [Vector3.ZERO, Vector3(0.7, 0, 0.15), Vector3(0.3, 0, 0.7)]:
		var body := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.28
		cyl.bottom_radius = 0.28
		cyl.height = 0.9
		cyl.radial_segments = 12
		body.mesh = cyl
		body.material_override = material
		body.position = origin + offset + Vector3(0, 0.45, 0)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(body)
		var band := MeshInstance3D.new()
		var ring := CylinderMesh.new()
		ring.top_radius = 0.3
		ring.bottom_radius = 0.3
		ring.height = 0.06
		band.mesh = ring
		band.material_override = Materials.hazard()
		band.position = body.position + Vector3(0, 0.12, 0)
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(band)


static func _wall_ribs(parent: Node, center: Vector3, span: Vector3, along_x: bool, material: Material) -> void:
	var count := 16
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3(0.08, span.y, 0.06) if along_x else Vector3(0.06, span.y, 0.08)
	mm.mesh = box
	mm.instance_count = count
	var length := span.x if along_x else span.z
	for i in count:
		var t := (float(i) + 0.5) / float(count) - 0.5
		var pos := center
		if along_x:
			pos.x += t * length
		else:
			pos.z += t * length
		mm.set_instance_transform(i, Transform3D(Basis(), pos))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = material
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)


static func _ceiling_grid(parent: Node) -> void:
	var mat := Materials.neon_panel()
	for x in range(-3, 4):
		for z in range(-3, 4):
			if abs(x) == 0 and abs(z) == 0:
				continue
			var pos := Vector3(x * 4.5, 7.02, z * 4.5)
			LevelKit.visual_box(parent, pos, Vector3(1.4, 0.04, 0.16), mat)
			if (x + z) % 2 == 0:
				LevelKit.omni(parent, pos + Vector3(0, -0.4, 0), Color(0.75, 1.0, 0.9), 0.8, 5.5)


static func _neon_rails(parent: Node) -> void:
	for y in [1.2, 4.8]:
		LevelKit.neon_strip(parent, Vector3(0, y, -23.5), Vector3(36, 0.06, 0.04))
		LevelKit.neon_strip(parent, Vector3(0, y, 23.5), Vector3(36, 0.06, 0.04))
		LevelKit.neon_strip(parent, Vector3(-23.5, y, 0), Vector3(0.04, 0.06, 36))
		LevelKit.neon_strip(parent, Vector3(23.5, y, 0), Vector3(0.04, 0.06, 36))


static func _column_rings(parent: Node, center: Vector3, material: Material) -> void:
	for y in [-2.2, 0.0, 2.2]:
		var ring := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.78
		cyl.bottom_radius = 0.78
		cyl.height = 0.08
		ring.mesh = cyl
		ring.material_override = material
		ring.position = center + Vector3(0, y, 0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(ring)


static func _guardrail(parent: Node, a: Vector3, b: Vector3, material: Material) -> void:
	_pipe(parent, a + Vector3(0, 0.85, 0), b + Vector3(0, 0.85, 0), 0.035, material)
	_pipe(parent, a + Vector3(0, 0.45, 0), b + Vector3(0, 0.45, 0), 0.025, material)
	var span := b - a
	var steps := 5
	for i in steps + 1:
		var t := float(i) / float(steps)
		var base := a.lerp(b, t)
		_pipe(parent, base, base + Vector3(0, 0.9, 0), 0.028, material)
	if span.length() < 0.1:
		return


static func _occluder(parent: Node, pos: Vector3, size: Vector3) -> void:
	var occ := OccluderInstance3D.new()
	var box := BoxOccluder3D.new()
	box.size = size
	occ.occluder = box
	occ.position = pos
	parent.add_child(occ)
