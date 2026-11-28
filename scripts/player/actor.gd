class_name Actor
extends CharacterBody3D

const GRAVITY := 20.0
const JUMP_V := 6.9

var actor_id := 0
var display_name := "PLAYER"
var skin_id := "night_ops"
var health: HealthComponent
var visual: CharacterVisual
var hurt_head: Hurtbox
var hurt_body: Hurtbox
var capsule: CapsuleShape3D
var shape_node: CollisionShape3D
var crouch_blend := 0.0
var step_accum := 0.0
var local_listener := false
var hide_body := false
var nameplate: Label3D


func _ready() -> void:
	add_to_group("actor")
	collision_layer = 2
	collision_mask = 3
	floor_snap_length = 0.18
	floor_max_angle = deg_to_rad(50.0)
	_build_body()
	_build_hurtboxes()
	_build_visual()
	_layout_hurtboxes()


func eye_height() -> float:
	return lerpf(1.62, 1.05, crouch_blend)


func eye_position() -> Vector3:
	return global_position + Vector3(0, eye_height(), 0)


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func update_crouch(want: bool, delta: float) -> void:
	if not want and not _can_stand():
		want = true
	crouch_blend = move_toward(crouch_blend, 1.0 if want else 0.0, delta * 7.5)
	var height := lerpf(1.8, 1.16, crouch_blend)
	capsule.height = height
	shape_node.position.y = height * 0.5
	_layout_hurtboxes()


func drive(wish_dir: Vector3, speed: float, jump: bool, delta: float) -> void:
	if not health.alive:
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	if is_on_floor() and jump and crouch_blend < 0.3:
		velocity.y = JUMP_V
	var grounded := is_on_floor()
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	var target := wish_dir * speed
	var accel := 68.0 if grounded else 14.0
	var diff := target - horiz
	var cap := accel * delta
	if diff.length() > cap:
		diff = diff.normalized() * cap
	horiz += diff
	if grounded and wish_dir.length() < 0.05 and velocity.y <= 0.2:
		var drop := 16.0 * delta
		var spd := horiz.length()
		if spd <= drop:
			horiz = Vector3.ZERO
		else:
			horiz *= (spd - drop) / spd
	velocity.x = horiz.x
	velocity.z = horiz.z
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.4
	move_and_slide()
	_footsteps(delta)


func set_combat_body(enabled: bool) -> void:
	collision_layer = 2 if enabled else 0
	var layer := 4 if enabled else 0
	if hurt_head != null:
		hurt_head.collision_layer = layer
		hurt_head.monitorable = enabled
	if hurt_body != null:
		hurt_body.collision_layer = layer
		hurt_body.monitorable = enabled


func respawn_at(pos: Vector3, yaw: float) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	rotation.y = yaw
	health.revive(1.35)
	set_combat_body(true)
	if visual != null:
		visual.visible = not hide_body
		visual.set_motion(0.0, 0.0, 0.0, false)
	if nameplate != null:
		nameplate.visible = not hide_body


func _build_body() -> void:
	health = HealthComponent.new()
	health.name = "Health"
	add_child(health)
	shape_node = CollisionShape3D.new()
	capsule = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape_node.shape = capsule
	shape_node.position = Vector3(0, 0.9, 0)
	add_child(shape_node)


func _build_hurtboxes() -> void:
	hurt_body = Hurtbox.new()
	hurt_body.name = "BodyHurt"
	hurt_body.setup(self, false)
	add_child(hurt_body)
	hurt_head = Hurtbox.new()
	hurt_head.name = "HeadHurt"
	hurt_head.setup(self, true)
	add_child(hurt_head)


func _build_visual() -> void:
	visual = CharacterVisual.new()
	visual.name = "Visual"
	visual.skin_id = skin_id
	add_child(visual)
	nameplate = Label3D.new()
	nameplate.text = display_name
	nameplate.font_size = 42
	nameplate.position = Vector3(0, 2.05, 0)
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nameplate.modulate = Color(0.55, 1.0, 0.72)
	nameplate.outline_size = 8
	nameplate.outline_modulate = Color(0, 0, 0)
	nameplate.pixel_size = 0.002
	add_child(nameplate)


func _layout_hurtboxes() -> void:
	var drop := 0.5 * crouch_blend
	hurt_body.position = Vector3(0, 0.98 - drop, 0)
	hurt_head.position = Vector3(0, 1.58 - drop * 1.05, 0)


func _can_stand() -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.8, 0), global_position + Vector3(0, 1.85, 0))
	query.collision_mask = 1
	query.exclude = [get_rid()]
	return space.intersect_ray(query).is_empty()


func _footsteps(delta: float) -> void:
	if not health.alive or not is_on_floor():
		step_accum = 0.0
		return
	var speed := horizontal_speed()
	if speed < 1.3:
		return
	var stride := 2.15
	if speed > 6.6:
		stride = 1.65
	if crouch_blend > 0.5:
		stride = 1.25
	step_accum += speed * delta
	if step_accum < stride:
		return
	step_accum = 0.0
	var surface := _floor_surface()
	var db := -8.0 if crouch_blend > 0.5 else -2.0
	if local_listener:
		AudioManager.play_sfx("step_%s" % surface, db)
	else:
		AudioManager.play_3d("step_%s" % surface, global_position, db - 2.0, "SFX")


func _floor_surface() -> String:
	var space := get_world_3d().direct_space_state
	if space == null:
		return "concrete"
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.3, 0), global_position + Vector3(0, -1.4, 0))
	query.collision_mask = 1
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return "concrete"
	var collider = hit.collider
	if collider is Node and collider.has_meta("surface"):
		return str(collider.get_meta("surface"))
	return "concrete"
