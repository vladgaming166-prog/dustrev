class_name WeaponRig
extends Node

signal ammo_changed(mag: int, reserve: int, weapon_name: String, reloading: bool, reload_ratio: float)

var body
var view: WeaponViewmodel
var camera: Camera3D
var slots: Array = []
var slot := 0
var mag := 30
var reserve := 90
var ads := 0.0
var fire_cd := 0.0
var reloading := false
var reload_left := 0.0
var switching := 0.0
var switch_to := 0
var recoil_index := 0
var since_shot := 10.0
var trigger_was := false
var trigger_visual := false
var combat_enabled := true
var shots_fired := 0
var shots_hit := 0
var damage_dealt := 0.0
var spread_deg := 0.2


func attach(player, viewmodel: WeaponViewmodel, cam: Camera3D) -> void:
	body = player
	view = viewmodel
	camera = cam
	slots = [
		{"id": ProfileManager.primary(), "mag": -1, "reserve": -1, "recoil": 0},
		{"id": ProfileManager.secondary(), "mag": -1, "reserve": -1, "recoil": 0},
	]
	_load_slot(0, true)


func weapon() -> WeaponData:
	return WeaponCatalog.get_weapon(str(slots[slot]["id"]))


func weapon_id() -> String:
	return str(slots[slot]["id"])


func refill() -> void:
	for entry in slots:
		var data := WeaponCatalog.get_weapon(str(entry["id"]))
		entry["mag"] = data.mag_size
		entry["reserve"] = data.reserve_ammo
		entry["recoil"] = 0
	mag = int(slots[slot]["mag"])
	reserve = int(slots[slot]["reserve"])
	reloading = false
	_emit_ammo()


func confirm_hit() -> void:
	shots_hit += 1


func add_damage(amount: float) -> void:
	damage_dealt += amount


func update(delta: float, want_fire: bool, pressed: bool, want_aim: bool, want_reload: bool, want_inspect: bool) -> void:
	since_shot += delta
	fire_cd = maxf(0.0, fire_cd - delta)
	if switching > 0.0:
		switching -= delta
		if switching <= 0.16 and slot != switch_to:
			_load_slot(switch_to, false)
	ads = move_toward(ads, 1.0 if want_aim and not reloading and switching <= 0.0 else 0.0, delta * 9.0)
	if reloading:
		reload_left -= delta
		if reload_left <= 0.0:
			_finish_reload_step()
	elif want_reload:
		_start_reload()
	if want_inspect and not reloading and switching <= 0.0:
		view.play_inspect()
	var data := weapon()
	if want_fire and combat_enabled and switching <= 0.0:
		var semi_ok := data.automatic or (pressed and not trigger_was)
		if semi_ok:
			_try_fire(data)
		elif mag <= 0 and pressed:
			_start_reload()
	trigger_was = want_fire
	trigger_visual = want_fire and mag > 0 and not reloading
	spread_deg = _spread(data)
	_emit_ammo()


func request_slot(index: int) -> void:
	if index == slot or switching > 0.0 or index < 0 or index >= slots.size():
		return
	if str(slots[index]["id"]) == "":
		return
	_store_slot()
	switching = 0.36
	switch_to = index
	reloading = false


func update_view(speed: float, grounded: bool, sprinting: bool, look: Vector2, delta: float) -> void:
	if view == null:
		return
	view.ads = ads
	view.update_motion(speed, grounded, sprinting, body.crouch_blend, look, delta)


func _try_fire(data: WeaponData) -> void:
	if reloading or fire_cd > 0.0 or mag <= 0:
		if mag <= 0 and fire_cd <= 0.0:
			AudioManager.play_weapon("dryfire")
			fire_cd = 0.28
			_start_reload()
		return
	if not combat_enabled:
		return
	mag -= 1
	fire_cd = 60.0 / data.rpm
	if since_shot > 0.28:
		recoil_index = 0
	since_shot = 0.0
	shots_fired += 1
	var recoil := data.recoil_at(recoil_index)
	recoil_index += 1
	body.add_recoil(recoil.x, recoil.y)
	if SettingsManager.b("camera_shake"):
		body.add_trauma(0.18 if data.pellets == 1 else 0.28)
	view.play_fire()
	AudioManager.play_weapon(data.sound)
	var origin: Vector3 = camera.global_position
	var forward := -camera.global_basis.z
	var dirs: Array = []
	for _i in data.pellets:
		dirs.append(Combat.deviate(forward, spread_deg))
	var muzzle: Vector3 = view.muzzle_global()
	Vfx.muzzle_at(body.get_parent(), muzzle, forward)
	Vfx.casing(body.get_parent(), view.eject_global(), view.eject_direction() * 2.4 + Vector3.UP * 1.6 + forward * 0.4)
	GameState.notify_shot(body.actor_id, origin)
	if GameState.mode == "net":
		NetworkManager.submit_shot(origin, dirs, data.id, body.actor_id)
	else:
		var hits := Combat.resolve(body.get_world_3d(), origin, dirs, data, body.actor_id, Combat.exclude_of(body))
		ShotFX.play(body.get_parent(), muzzle, hits)
		if body.match_director != null:
			body.match_director.apply_hits(body, data, hits, origin)
	_emit_ammo()


func _spread(data: WeaponData) -> float:
	var base := data.spread_stand
	var speed: float = body.horizontal_speed()
	if not body.is_on_floor():
		base = data.spread_air
	elif body.crouch_blend > 0.55:
		base = data.spread_crouch
	elif speed > 6.2:
		base = data.spread_move
	elif speed > 0.4:
		base = lerpf(data.spread_stand, data.spread_move, speed / 6.2)
	return lerpf(base, data.spread_ads, ads)


func _start_reload() -> void:
	var data := weapon()
	if reloading or mag >= data.mag_size or reserve <= 0 or switching > 0.0:
		return
	reloading = true
	if data.shell_reload:
		reload_left = data.shell_time
		view.play_reload(true)
		AudioManager.play_sfx("reload_shell", -4.0)
	else:
		reload_left = data.reload_time
		view.play_reload(false)
		AudioManager.play_sfx("reload_magout", -3.0)


func _finish_reload_step() -> void:
	var data := weapon()
	if data.shell_reload:
		if reserve > 0 and mag < data.mag_size:
			mag += 1
			reserve -= 1
			AudioManager.play_sfx("reload_shell", -4.0)
		if reserve > 0 and mag < data.mag_size and not trigger_was:
			reload_left = data.shell_time
			view.play_reload(true)
			return
		reloading = false
		AudioManager.play_sfx("reload_bolt", -3.0)
	else:
		var need := data.mag_size - mag
		var take := mini(need, reserve)
		mag += take
		reserve -= take
		reloading = false
		AudioManager.play_sfx("reload_bolt", -3.0)
	_emit_ammo()


func _load_slot(index: int, first: bool) -> void:
	_store_slot()
	slot = index
	var entry: Dictionary = slots[slot]
	var data := WeaponCatalog.get_weapon(str(entry["id"]))
	if int(entry["mag"]) < 0:
		entry["mag"] = data.mag_size
		entry["reserve"] = data.reserve_ammo
	mag = int(entry["mag"])
	reserve = int(entry["reserve"])
	recoil_index = int(entry["recoil"])
	view.set_weapon(data.id)
	body.visual.attach_weapon(data.id)
	if body.local_controlled:
		body.visual.visible = false
	if not first:
		view.play_draw()
	_emit_ammo()


func _store_slot() -> void:
	if slots.is_empty():
		return
	slots[slot]["mag"] = mag
	slots[slot]["reserve"] = reserve
	slots[slot]["recoil"] = recoil_index


func _emit_ammo() -> void:
	var ratio := 0.0
	if reloading:
		var data := weapon()
		var total := data.shell_time if data.shell_reload else data.reload_time
		ratio = 1.0 - clampf(reload_left / maxf(0.01, total), 0.0, 1.0)
	ammo_changed.emit(mag, reserve, weapon().display_name, reloading, ratio)
