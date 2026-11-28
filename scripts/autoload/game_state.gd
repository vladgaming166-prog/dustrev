extends Node

const SCORE_LIMIT := 10
const MATCH_SECONDS := 300.0

var mode := "ai"
var difficulty := "normal"
var map_id := "dust"
var bot_name := "REVENANT"
var ruleset := "duel"
var visibility := "private"
var server_name := ""
var max_players := 2
var roster: Array = []
var combat_enabled := false
var last_shot_time := -100.0
var last_shot_actor := -999
var last_shot_pos := Vector3.ZERO


func map_path() -> String:
	if map_id == "neon":
		return "res://scenes/maps/neon_facility.tscn"
	return "res://scenes/maps/dust_arena.tscn"


func notify_shot(actor_id: int, pos: Vector3) -> void:
	last_shot_time = Time.get_ticks_msec() / 1000.0
	last_shot_actor = actor_id
	last_shot_pos = pos


func heard_shot(window: float = 0.28) -> bool:
	return (Time.get_ticks_msec() / 1000.0) - last_shot_time <= window


func reset_combat() -> void:
	combat_enabled = false
	last_shot_time = -100.0
	last_shot_actor = -999
