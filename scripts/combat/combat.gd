class_name Combat
extends RefCounted


static func deviate(dir: Vector3, degrees: float) -> Vector3:
	var basis_dir := dir.normalized()
	if degrees <= 0.001:
		return basis_dir
	var yaw := deg_to_rad(randf_range(-degrees, degrees))
	var pitch := deg_to_rad(randf_range(-degrees, degrees))
	return (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * basis_dir).normalized()


static func exclude_of(actor) -> Array:
	var out: Array = [actor.get_rid()]
	if actor.hurt_head != null:
		out.append(actor.hurt_head.get_rid())
	if actor.hurt_body != null:
		out.append(actor.hurt_body.get_rid())
	return out


static func resolve(world: World3D, origin: Vector3, dirs: Array, weapon: WeaponData, attacker_id: int, exclude: Array) -> Array:
	var results: Array = []
	if world == null:
		return results
	var space := world.direct_space_state
	for dir_value in dirs:
		var dir := (dir_value as Vector3).normalized()
		if dir.length() < 0.1:
			continue
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * weapon.range_m)
		query.collision_mask = 5
		query.collide_with_areas = true
		query.collide_with_bodies = true
		query.exclude = exclude
		var hit := space.intersect_ray(query)
		var info := {
			"point": origin + dir * weapon.range_m,
			"normal": -dir,
			"surface": "concrete",
			"world": false,
			"actor": null,
			"headshot": false,
			"distance": weapon.range_m,
		}
		if not hit.is_empty():
			info["point"] = hit.position
			info["normal"] = hit.normal
			info["distance"] = origin.distance_to(hit.position)
			var collider = hit.collider
			if collider is Hurtbox and collider.owner_actor != null and int(collider.owner_actor.actor_id) != attacker_id:
				info["actor"] = collider.owner_actor
				info["headshot"] = collider.headshot
			else:
				info["world"] = true
				if collider is Node and collider.has_meta("surface"):
					info["surface"] = str(collider.get_meta("surface"))
				if collider is Node and collider.has_method("take_damage"):
					collider.take_damage(weapon.damage, attacker_id)
		results.append(info)
	return results


static func damage_amount(weapon: WeaponData, distance: float, headshot: bool) -> float:
	var amount := weapon.damage
	if headshot:
		amount *= weapon.head_mult
	if distance > weapon.falloff_start:
		var span := maxf(0.1, weapon.range_m - weapon.falloff_start)
		var t := clampf((distance - weapon.falloff_start) / span, 0.0, 1.0)
		amount *= lerpf(1.0, weapon.falloff_min, t)
	return amount
