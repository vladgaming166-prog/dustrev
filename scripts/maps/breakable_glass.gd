class_name BreakableGlass
extends StaticBody3D

var hp := 28.0
var broken := false


func _ready() -> void:
	add_to_group("glass")


func take_damage(amount: float, _attacker_id: int) -> void:
	if broken:
		return
	hp -= amount
	if hp <= 0.0:
		broken = true
		Vfx.glass_burst(get_parent(), global_position)
		if GameState.mode == "net" and NetworkManager.i_am_host() and is_inside_tree():
			for id in multiplayer.get_peers():
				NetworkManager.rpc_break.rpc_id(int(id), name)
		queue_free()
