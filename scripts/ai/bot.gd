class_name Bot
extends Actor

var enemy: Actor
var graph: NavGraph
var diff := {}
var primary_id := "ar_mk2"
var secondary_id := "pistol_viper"
var current_id := "ar_mk2"
var ammo := {}
var mag := 30
var reserve := 90
var fire_cd := 0.0
var reloading := false
var reload_left := 0.0
var aim_point := Vector3.ZERO
var aim_ready := 0.0
var saw_enemy := false
var strafe_dir := 1.0
var strafe_time := 0.6
var think := 0.0
var dodge := 0.0
var path := PackedVector3Array()
var path_i := 0
var stuck_time := 0.0
var stuck_pos := Vector3.ZERO
var want_jump := false
var crouch_hold := 0.0
var match_director = null


func _ready() -> void:
	super()
	local_listener = false
	_configure()
	visual.attach_weapon(current_id)
	aim_point = global_position + Vector3(0, 1.4, -1)


func _physics_process(delta: float) -> void:
	if not health.alive:
		drive(Vector3.ZERO, 0.0, false, delta)
		if visual != null:
			visual.set_motion(0.0, crouch_blend, 0.0, true)
		return
	if not GameState.combat_enabled:
		update_crouch(false, delta)
		drive(Vector3.ZERO, 0.0, false, delta)
		_face_point(global_position + Vector3(0, 0, -1) if enemy == null else enemy.global_position)
		return
	_think(delta)


func respawn_at(pos: Vector3, yaw: float) -> void:
	super.respawn_at(pos, yaw)
	refill()


func refill() -> void:
	ammo.clear()
	_ensure_ammo(primary_id)
	_ensure_ammo(secondary_id)
	current_id = primary_id
	mag = int(ammo[current_id]["mag"])
	reserve = int(ammo[current_id]["reserve"])
	reloading = false
	visual.attach_weapon(current_id)


func _configure() -> void:
	var key := GameState.difficulty
	diff = _profiles().get(key, _profiles()["normal"])
	primary_id = str(diff["primary"])
	secondary_id = str(diff["secondary"])
	current_id = primary_id
	_ensure_ammo(primary_id)
	_ensure_ammo(secondary_id)
	mag = int(ammo[current_id]["mag"])
	reserve = int(ammo[current_id]["reserve"])
	display_name = GameState.bot_name
	if nameplate != null:
		nameplate.text = display_name
	skin_id = str(diff["skin"])
	visual.apply_skin(skin_id)


func _profiles() -> Dictionary:
	return {
		"easy": {"reaction": 0.55, "aim": 2.4, "spread_scale": 2.4, "dodge": 0.05, "strafe": 0.7, "prefer_head": 0.05, "fire_angle": 9.0, "think": 0.55, "speed": 4.3, "primary": "pistol_viper", "secondary": "pistol_viper", "skin": "carbon"},
		"normal": {"reaction": 0.32, "aim": 5.5, "spread_scale": 1.25, "dodge": 0.28, "strafe": 1.0, "prefer_head": 0.25, "fire_angle": 5.5, "think": 0.35, "speed": 5.5, "primary": "ar_mk2", "secondary": "pistol_viper", "skin": "night_ops"},
		"hard": {"reaction": 0.16, "aim": 9.0, "spread_scale": 0.75, "dodge": 0.55, "strafe": 1.15, "prefer_head": 0.55, "fire_angle": 3.2, "think": 0.22, "speed": 6.4, "primary": "ar_mk2", "secondary": "shotgun_breach", "skin": "warden"},
		"insane": {"reaction": 0.07, "aim": 14.0, "spread_scale": 0.4, "dodge": 0.85, "strafe": 1.25, "prefer_head": 0.8, "fire_angle": 1.8, "think": 0.14, "speed": 7.3, "primary": "sniper_longbow", "secondary": "smg_ripple", "skin": "neon_edge"},
	}


func _think(delta: float) -> void:
	var data := WeaponCatalog.get_weapon(current_id)
	fire_cd = maxf(0.0, fire_cd - delta)
	_tick_reload(delta, data)
	think -= delta
	strafe_time -= delta
	if dodge > 0.0:
		dodge -= delta
	if crouch_hold > 0.0:
		crouch_hold -= delta
	var wish := Vector3.ZERO
	want_jump = false
	if enemy == null or not is_instance_valid(enemy) or not enemy.health.alive:
		wish = _follow_path(delta, false)
	else:
		var dist := global_position.distance_to(enemy.global_position)
		_consider_weapon(dist)
		var head_point := enemy.eye_position()
		var body_point := enemy.global_position + Vector3(0, 0.95, 0)
		var see_head := _sees(head_point)
		var see_body := _sees(body_point)
		if see_head or see_body:
			if not saw_enemy:
				aim_ready = float(diff["reaction"])
				saw_enemy = true
			var prefer_head := see_head and randf() < float(diff["prefer_head"])
			var desired := head_point if prefer_head else body_point
			var follow := float(diff["aim"])
			if aim_point == Vector3.ZERO:
				aim_point = desired
			aim_point = aim_point.lerp(desired, 1.0 - exp(-follow * delta))
			_face_point(aim_point)
			if health.hp < 40.0 and float(diff["reaction"]) <= 0.2:
				wish = _follow_path_to(_cover_point(), delta)
			else:
				wish = _combat_wish(delta, dist)
			if aim_ready > 0.0:
				aim_ready -= delta
			elif not reloading:
				_try_fire(data)
			if GameState.heard_shot(0.22) and GameState.last_shot_actor != actor_id and randf() < float(diff["dodge"]) * delta * 4.0:
				strafe_dir *= -1.0
				dodge = 0.32
				if float(diff["dodge"]) > 0.5 and randf() < 0.45:
					crouch_hold = 0.35
		else:
			saw_enemy = false
			if not reloading and mag < int(data.mag_size * 0.34) and float(diff["reaction"]) < 0.4:
				_start_reload(data)
			wish = _follow_path_to(enemy.global_position, delta)
			if wish.length() > 0.1:
				_face_direction(wish)
	_stuck(delta, wish)
	var speed := float(diff["speed"])
	update_crouch(crouch_hold > 0.0, delta)
	if crouch_blend > 0.5:
		speed = minf(speed, 3.0)
	drive(wish, speed, want_jump, delta)
	if visual != null:
		visual.aim_pitch = (aim_point - eye_position()).normalized().y if aim_point != Vector3.ZERO else 0.0
		visual.set_motion(horizontal_speed(), crouch_blend, 1.0 if saw_enemy else 0.0, false)


func _combat_wish(delta: float, dist: float) -> Vector3:
	var flat := enemy.global_position - global_position
	flat.y = 0.0
	if flat.length() < 0.2:
		return Vector3.ZERO
	var toward := flat.normalized()
	var side := Vector3(-toward.z, 0.0, toward.x) * strafe_dir
	if strafe_time <= 0.0:
		strafe_dir *= -1.0 if randf() < 0.75 else 1.0
		strafe_time = randf_range(0.45, 1.25)
	var along := 0.0
	var prefer := _preferred_range()
	if dist > prefer + 2.5:
		along = 1.0
	elif dist < prefer - 2.0:
		along = -0.9
	var wish := side * float(diff["strafe"]) + toward * along
	if dodge > 0.0:
		wish = side
	if wish.length() < 0.15:
		wish = side
	if enemy.global_position.y > global_position.y + 0.8 and dist < 3.0:
		want_jump = true
	return _nudge(wish.normalized())


func _try_fire(data: WeaponData) -> void:
	if fire_cd > 0.0 or reloading or mag <= 0:
		if mag <= 0:
			_start_reload(data)
		return
	var eye := eye_position()
	var to_aim := aim_point - eye
	if to_aim.length() < 0.2:
		return
	var dir := to_aim.normalized()
	var facing := -global_transform.basis.z
	if facing.angle_to(dir) > deg_to_rad(float(diff["fire_angle"])):
		return
	mag -= 1
	fire_cd = 60.0 / data.rpm
	var spread := data.spread_stand * float(diff["spread_scale"])
	if not is_on_floor():
		spread = data.spread_air
	var dirs: Array = []
	for _i in data.pellets:
		dirs.append(Combat.deviate(dir, spread))
	var hits := Combat.resolve(get_world_3d(), eye, dirs, data, actor_id, Combat.exclude_of(self))
	ShotFX.play(get_parent(), eye, hits)
	Vfx.muzzle_at(get_parent(), eye, dir)
	AudioManager.play_3d(data.sound, eye, -2.0, "Weapons")
	GameState.notify_shot(actor_id, eye)
	visual.kick_weapon()
	if match_director != null:
		match_director.apply_hits(self, data, hits, eye)


func _start_reload(data: WeaponData) -> void:
	if reloading or mag >= data.mag_size or reserve <= 0:
		return
	reloading = true
	reload_left = data.shell_time if data.shell_reload else data.reload_time
	AudioManager.play_3d("reload_magout", global_position, -6.0, "SFX")


func _tick_reload(delta: float, data: WeaponData) -> void:
	if not reloading:
		return
	reload_left -= delta
	if reload_left > 0.0:
		return
	if data.shell_reload:
		if reserve > 0 and mag < data.mag_size:
			mag += 1
			reserve -= 1
		if reserve > 0 and mag < data.mag_size and not saw_enemy:
			reload_left = data.shell_time
			return
	else:
		var take := mini(data.mag_size - mag, reserve)
		mag += take
		reserve -= take
	reloading = false
	ammo[current_id] = {"mag": mag, "reserve": reserve}
	AudioManager.play_3d("reload_bolt", global_position, -6.0, "SFX")


func _consider_weapon(dist: float) -> void:
	var want := primary_id
	if dist < 8.0 and secondary_id in ["shotgun_breach", "smg_ripple"]:
		want = secondary_id
	elif dist > 16.0 and primary_id == "sniper_longbow":
		want = primary_id
	if want == current_id or reloading:
		return
	ammo[current_id] = {"mag": mag, "reserve": reserve}
	current_id = want
	_ensure_ammo(current_id)
	mag = int(ammo[current_id]["mag"])
	reserve = int(ammo[current_id]["reserve"])
	visual.attach_weapon(current_id)


func _ensure_ammo(id: String) -> void:
	if ammo.has(id):
		return
	var data := WeaponCatalog.get_weapon(id)
	ammo[id] = {"mag": data.mag_size, "reserve": data.reserve_ammo}


func _sees(point: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(eye_position(), point)
	query.collision_mask = 5
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.exclude = Combat.exclude_of(self)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return false
	var collider = hit.collider
	return collider is Hurtbox and collider.owner_actor == enemy


func _follow_path_to(target: Vector3, delta: float) -> Vector3:
	if think <= 0.0 or path.is_empty():
		think = float(diff["think"])
		if graph != null:
			path = graph.find_path(global_position, target)
		else:
			path = PackedVector3Array([target])
		path_i = 0
	return _follow_path(delta, true)


func _follow_path(_delta: float, allow_jump: bool) -> Vector3:
	if path.is_empty():
		return Vector3.ZERO
	if path_i >= path.size():
		path = PackedVector3Array()
		return Vector3.ZERO
	var target := path[path_i]
	var flat := target - global_position
	flat.y = 0.0
	if flat.length() < 0.85:
		path_i += 1
		if path_i >= path.size():
			return Vector3.ZERO
		target = path[path_i]
		flat = target - global_position
		flat.y = 0.0
	if allow_jump and target.y > global_position.y + 0.45 and flat.length() < 1.8:
		want_jump = true
	if flat.length() < 0.05:
		return Vector3.ZERO
	return _nudge(flat.normalized())


func _cover_point() -> Vector3:
	if graph == null or graph.points.is_empty() or enemy == null:
		return global_position
	var best := global_position
	var best_d := 1.0e9
	for point in graph.points:
		if point.distance_to(global_position) > 18.0 or point.distance_to(enemy.global_position) < 6.0:
			continue
		if _enemy_sees(point + Vector3(0, 1.0, 0)):
			continue
		var dist := point.distance_to(global_position)
		if dist < best_d:
			best_d = dist
			best = point
	return best


func _enemy_sees(point: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(enemy.eye_position(), point)
	query.collision_mask = 1
	return space.intersect_ray(query).is_empty()


func _nudge(dir: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 0.75, 0)
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * 1.25)
	query.collision_mask = 1
	query.exclude = [get_rid()]
	if space.intersect_ray(query).is_empty():
		return dir
	var side := Vector3(-dir.z, 0.0, dir.x)
	return side.normalized()


func _stuck(delta: float, wish: Vector3) -> void:
	if wish.length() < 0.2:
		stuck_time = 0.0
		stuck_pos = global_position
		return
	if global_position.distance_to(stuck_pos) < 0.08:
		stuck_time += delta
	else:
		stuck_time = 0.0
		stuck_pos = global_position
	if stuck_time > 0.9:
		want_jump = true
		path = PackedVector3Array()
		think = 0.0
		stuck_time = 0.0


func _face_point(point: Vector3) -> void:
	var flat := point - global_position
	flat.y = 0.0
	if flat.length() < 0.05:
		return
	var target := atan2(-flat.x, -flat.z)
	var weight := 1.0 if float(diff.get("aim", 5.0)) >= 9.0 else 0.28
	rotation.y = lerp_angle(rotation.y, target, weight)


func _face_direction(dir: Vector3) -> void:
	if dir.length() < 0.05:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 0.2)


func _preferred_range() -> float:
	match current_id:
		"sniper_longbow":
			return 22.0
		"shotgun_breach":
			return 6.0
		"smg_ripple":
			return 8.5
		"pistol_viper":
			return 11.0
		_:
			return 13.0
