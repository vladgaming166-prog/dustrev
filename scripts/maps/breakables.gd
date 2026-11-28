class_name ExplosiveCanister
extends StaticBody3D

var hp := 36.0
var exploded := false


func _ready() -> void:
	add_to_group("explosive")


func take_damage(amount: float, attacker_id: int) -> void:
	if exploded:
		return
	hp -= amount
	if hp <= 0.0:
		explode(attacker_id)


func explode(attacker_id: int) -> void:
	if exploded:
		return
	exploded = true
	var pos := global_position + Vector3(0, 0.4, 0)
	Vfx.explosion(get_parent(), pos)
	var director := get_tree().get_first_node_in_group("match") if is_inside_tree() else null
	if director != null and director.has_method("apply_explosion"):
		director.apply_explosion(pos, attacker_id, self)
	_destroy()


func _destroy() -> void:
	if GameState.mode == "net" and NetworkManager.i_am_host() and is_inside_tree():
		for id in multiplayer.get_peers():
			NetworkManager.rpc_break.rpc_id(id, name)
	queue_free()
