extends Node3D

@export var map_id := "dust"


func _ready() -> void:
	if map_id == "neon":
		NeonFacility.build(self)
	else:
		DustArena.build(self)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var graph := NavGraph.build_from_space(space, get_meta("nav_bounds_min"), get_meta("nav_bounds_max"), 4.0)
	set_meta("nav", graph)
	var director := MatchManager.new()
	director.name = "Match"
	add_child(director)
	director.start(self)
