class_name HealthComponent
extends Node

signal damaged(amount: float, headshot: bool, attacker_id: int, from_pos: Vector3)
signal died(attacker_id: int)

var max_hp := 100.0
var hp := 100.0
var alive := true
var invuln := 0.0


func _process(delta: float) -> void:
	if invuln > 0.0:
		invuln = maxf(0.0, invuln - delta)


func is_invulnerable() -> bool:
	return invuln > 0.0


func apply_damage(amount: float, headshot: bool, attacker_id: int, from_pos: Vector3) -> void:
	if not alive or invuln > 0.0 or amount <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	damaged.emit(amount, headshot, attacker_id, from_pos)
	if hp <= 0.0:
		alive = false
		died.emit(attacker_id)


func force_state(new_hp: float, now_alive: bool, attacker_id: int, headshot: bool, from_pos: Vector3) -> void:
	var was_alive := alive
	var previous := hp
	hp = new_hp
	alive = now_alive
	if was_alive and not alive:
		died.emit(attacker_id)
	elif was_alive and alive and previous > hp:
		damaged.emit(previous - hp, headshot, attacker_id, from_pos)


func revive(seconds: float) -> void:
	hp = max_hp
	alive = true
	invuln = seconds
