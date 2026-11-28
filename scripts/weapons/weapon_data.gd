class_name WeaponData
extends RefCounted

var id := ""
var display_name := ""
var category := ""
var blurb := ""
var damage := 10.0
var head_mult := 1.5
var rpm := 600.0
var automatic := false
var mag_size := 30
var reserve_ammo := 90
var reload_time := 2.0
var shell_reload := false
var shell_time := 0.55
var spread_stand := 0.4
var spread_move := 1.4
var spread_air := 2.6
var spread_crouch := 0.25
var spread_ads := 0.1
var pellets := 1
var recoil_pitch := PackedFloat32Array()
var recoil_yaw := PackedFloat32Array()
var range_m := 80.0
var falloff_start := 40.0
var falloff_min := 0.75
var ads_fov := 75.0
var view_kick := 0.05
var sound := "shot_ar"


func recoil_at(index: int) -> Vector2:
	if recoil_pitch.is_empty():
		return Vector2(0.4, 0.0)
	var i := clampi(index, 0, recoil_pitch.size() - 1)
	var yaw := 0.0
	if i < recoil_yaw.size():
		yaw = recoil_yaw[i]
	return Vector2(recoil_pitch[i], yaw)
