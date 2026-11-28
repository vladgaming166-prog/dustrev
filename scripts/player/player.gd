class_name Player
extends Actor

var local_controlled := true
var match_director = null
var head: Node3D
var camera: Camera3D
var viewmodel: WeaponViewmodel
var weapon_rig: WeaponRig
var post_fx: PostFX
var yaw_angle := 0.0
var pitch := 0.0
var recoil_pitch := 0.0
var recoil_yaw := 0.0
var trauma := 0.0
var look_delta := Vector2.ZERO
var bob_phase := 0.0
var use_forced_wish := false
var forced_wish := Vector3.ZERO
var net_pos := Vector3.ZERO
var net_vel := Vector3.ZERO
var net_yaw := 0.0
var net_crouch := 0.0
var net_weapon := ""
var net_firing := false
var net_ready := false


func _ready() -> void:
	super()
	local_listener = local_controlled
	hide_body = local_controlled
	_build_camera()
	if local_controlled:
		weapon_rig = WeaponRig.new()
		weapon_rig.name = "WeaponRig"
		add_child(weapon_rig)
		weapon_rig.attach(self, viewmodel, camera)
		visual.visible = false
		nameplate.visible = false
		if DisplayServer.get_name() != "headless":
			post_fx = PostFX.new()
			add_child(post_fx)
			post_fx.setup(self)
	else:
		viewmodel.visible = false
		camera.current = false


func _unhandled_input(event: InputEvent) -> void:
	if not local_controlled or not health.alive or _ui_blocking():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event.relative)


func _physics_process(delta: float) -> void:
	if not local_controlled:
		_follow_network(delta)
		return
	if _ui_blocking():
		_recover_recoil(delta)
		rotation.y = yaw_angle
		head.position.y = eye_height()
		head.rotation.x = pitch
		update_crouch(false, delta)
		drive(Vector3.ZERO, 0.0, false, delta)
		return
	_recover_recoil(delta)
	rotation.y = yaw_angle
	head.position.y = eye_height()
	head.rotation.x = pitch
	var wish := Vector3.ZERO
	var jump := false
	var crouch := false
	var sprint := false
	if health.alive:
		if use_forced_wish:
			wish = forced_wish
		else:
			var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
			wish = Basis(Vector3.UP, yaw_angle) * Vector3(input_dir.x, 0.0, input_dir.y)
			if wish.length() > 1.0:
				wish = wish.normalized()
			jump = Input.is_action_just_pressed("jump")
			crouch = Input.is_action_pressed("crouch")
			sprint = Input.is_action_pressed("sprint") and not crouch
		update_crouch(crouch, delta)
		var speed := 5.6
		if crouch_blend > 0.5:
			speed = 2.9
		elif sprint:
			speed = 8.15
		drive(wish, speed, jump, delta)
	else:
		update_crouch(false, delta)
		drive(Vector3.ZERO, 0.0, false, delta)
	if weapon_rig != null and health.alive:
		weapon_rig.combat_enabled = GameState.combat_enabled or use_forced_wish
		if not use_forced_wish:
			if Input.is_action_just_pressed("weapon_1"):
				weapon_rig.request_slot(0)
			if Input.is_action_just_pressed("weapon_2"):
				weapon_rig.request_slot(1)
			weapon_rig.update(delta, Input.is_action_pressed("shoot"), Input.is_action_just_pressed("shoot"), Input.is_action_pressed("aim"), Input.is_action_just_pressed("reload"), Input.is_action_just_pressed("inspect"))
		weapon_rig.update_view(horizontal_speed(), is_on_floor(), sprint, look_delta, delta)
	_shake_and_fov(delta)
	if GameState.mode == "net" and Engine.get_physics_frames() % 2 == 0 and weapon_rig != null:
		NetworkManager.send_state(global_position, velocity, yaw_angle, pitch, crouch_blend, weapon_rig.weapon_id(), weapon_rig.trigger_visual)
	look_delta = Vector2.ZERO
	if visual != null:
		visual.set_motion(horizontal_speed(), crouch_blend, weapon_rig.ads if weapon_rig != null else 0.0, not health.alive)


func _ui_blocking() -> bool:
	if get_tree().paused:
		return true
	if match_director != null and match_director.has_method("ui_blocking"):
		return bool(match_director.ui_blocking())
	return false


func add_recoil(pitch_deg: float, yaw_deg: float) -> void:
	var pitch_add := deg_to_rad(pitch_deg)
	var yaw_add := deg_to_rad(yaw_deg)
	pitch += pitch_add
	yaw_angle += yaw_add
	recoil_pitch += pitch_add
	recoil_yaw += yaw_add


func add_trauma(amount: float) -> void:
	trauma = minf(trauma + amount, 1.0)


func apply_net_state(pos: Vector3, vel: Vector3, yaw: float, pitch_value: float, crouch: float, weapon_id: String, firing: bool) -> void:
	net_pos = pos
	net_vel = vel
	net_yaw = yaw
	net_crouch = crouch
	net_firing = firing
	net_ready = true
	pitch = pitch_value
	if weapon_id != net_weapon and weapon_id != "":
		net_weapon = weapon_id
		visual.attach_weapon(weapon_id)


func respawn_at(pos: Vector3, yaw: float) -> void:
	super.respawn_at(pos, yaw)
	yaw_angle = yaw
	pitch = 0.0
	recoil_pitch = 0.0
	recoil_yaw = 0.0
	if weapon_rig != null:
		weapon_rig.refill()
		viewmodel.visible = true


func _build_camera() -> void:
	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.62, 0)
	add_child(head)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = SettingsManager.f("fov")
	camera.near = 0.05
	camera.far = 400.0
	camera.current = local_controlled
	head.add_child(camera)
	if local_controlled:
		var listener := AudioListener3D.new()
		camera.add_child(listener)
		listener.make_current()
	viewmodel = WeaponViewmodel.new()
	viewmodel.name = "Viewmodel"
	camera.add_child(viewmodel)


func _look(relative: Vector2) -> void:
	var sens := SettingsManager.f("sensitivity") * 0.00215
	if weapon_rig != null and weapon_rig.ads > 0.35:
		var ads_scale := 0.42 if weapon_rig.weapon_id() == "sniper_longbow" else 0.64
		sens *= lerpf(1.0, ads_scale, weapon_rig.ads)
	yaw_angle -= relative.x * sens
	pitch -= relative.y * sens
	pitch = clampf(pitch, deg_to_rad(-87.0), deg_to_rad(87.0))
	look_delta = relative


func _recover_recoil(delta: float) -> void:
	var recover_p := recoil_pitch * minf(1.0, delta * 8.0)
	var recover_y := recoil_yaw * minf(1.0, delta * 8.0)
	recoil_pitch -= recover_p
	recoil_yaw -= recover_y
	pitch -= recover_p
	yaw_angle -= recover_y
	pitch = clampf(pitch, deg_to_rad(-87.0), deg_to_rad(87.0))


func _follow_network(delta: float) -> void:
	if net_ready:
		global_position = global_position.lerp(net_pos, 1.0 - exp(-14.0 * delta))
		rotation.y = lerp_angle(rotation.y, net_yaw, 1.0 - exp(-14.0 * delta))
	update_crouch(net_crouch > 0.5, delta)
	if visual != null:
		visual.set_motion(net_vel.length(), crouch_blend, 0.9 if net_firing else 0.2, not health.alive)
		if net_firing and randf() < delta * 10.0:
			visual.kick_weapon()


func _shake_and_fov(delta: float) -> void:
	trauma = maxf(0.0, trauma - delta * 1.8)
	var shake := Vector3.ZERO
	if trauma > 0.0 and SettingsManager.b("camera_shake"):
		var power := trauma * trauma
		shake = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * 0.03 * power
		camera.rotation.z = shake.x * 0.5
	else:
		camera.rotation.z = 0.0
	var bob := Vector3.ZERO
	if SettingsManager.b("head_bob") and health.alive and is_on_floor() and horizontal_speed() > 0.7:
		bob_phase += delta * horizontal_speed() * 1.25
		var amp := 0.028 if horizontal_speed() < 6.5 else 0.042
		if crouch_blend > 0.5:
			amp = 0.01
		bob = Vector3(cos(bob_phase) * amp * 0.55, sin(bob_phase * 2.0) * amp, 0.0)
	camera.position = bob + shake
	var target := SettingsManager.f("fov")
	if weapon_rig != null:
		target = lerpf(target, weapon_rig.weapon().ads_fov, weapon_rig.ads)
	camera.fov = lerpf(camera.fov, target, 1.0 - exp(-12.0 * delta))
	if post_fx != null:
		post_fx.hurt = 0.0 if health.hp > 35.0 else (35.0 - health.hp) / 35.0
