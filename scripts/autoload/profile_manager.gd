extends Node

const PATH := "user://profile.json"
const XP_SCALE := 80

var data := {}
var _elapsed := 0.0


func _ready() -> void:
	data = _defaults()
	load_profile()
	get_tree().root.close_requested.connect(save_profile)


func _process(delta: float) -> void:
	data["playtime_seconds"] = float(data["playtime_seconds"]) + delta
	_elapsed += delta
	if _elapsed >= 15.0:
		_elapsed = 0.0
		save_profile()


func _defaults() -> Dictionary:
	return {
		"username": "",
		"xp": 0,
		"matches": 0,
		"wins": 0,
		"losses": 0,
		"kills": 0,
		"deaths": 0,
		"playtime_seconds": 0.0,
		"skin": "night_ops",
		"primary": "ar_mk2",
		"secondary": "pistol_viper",
	}


func load_profile() -> void:
	if not FileAccess.file_exists(PATH):
		save_profile()
		return
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for key in data.keys():
		if parsed.has(key):
			data[key] = parsed[key]
	data["xp"] = int(data["xp"])
	data["matches"] = int(data["matches"])
	data["wins"] = int(data["wins"])
	data["losses"] = int(data["losses"])
	data["kills"] = int(data["kills"])
	data["deaths"] = int(data["deaths"])
	data["playtime_seconds"] = float(data["playtime_seconds"])
	if str(data["skin"]) == "":
		data["skin"] = "night_ops"
	if str(data["primary"]) == "":
		data["primary"] = "ar_mk2"
	if str(data["secondary"]) == "":
		data["secondary"] = "pistol_viper"


func save_profile() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data, "\t"))


func valid_username(value: String) -> bool:
	if value.length() < 3 or value.length() > 16:
		return false
	for i in value.length():
		var code := value.unicode_at(i)
		var ok := (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or code == 95 or code == 45
		if not ok:
			return false
	return true


func set_username(value: String) -> bool:
	if not valid_username(value):
		return false
	data["username"] = value
	save_profile()
	return true


func username() -> String:
	return str(data.get("username", ""))


func has_username() -> bool:
	return valid_username(username())


func skin() -> String:
	return str(data.get("skin", "night_ops"))


func set_skin(id: String) -> void:
	data["skin"] = id
	save_profile()


func primary() -> String:
	return str(data.get("primary", "ar_mk2"))


func secondary() -> String:
	return str(data.get("secondary", "pistol_viper"))


func set_primary(id: String) -> void:
	data["primary"] = id
	save_profile()


func set_secondary(id: String) -> void:
	data["secondary"] = id
	save_profile()


func level() -> int:
	return int(floor(sqrt(float(data["xp"]) / float(XP_SCALE)))) + 1


func xp_ratio() -> float:
	var lv := level()
	var base := (lv - 1) * (lv - 1) * XP_SCALE
	var span := lv * lv * XP_SCALE - base
	if span <= 0:
		return 0.0
	return clampf((float(data["xp"]) - float(base)) / float(span), 0.0, 1.0)


func kd() -> float:
	var deaths := int(data["deaths"])
	if deaths <= 0:
		return float(int(data["kills"]))
	return float(int(data["kills"])) / float(deaths)


func playtime_text() -> String:
	var total := int(data["playtime_seconds"])
	var hours := int(total / 3600.0)
	var minutes := int(total % 3600 / 60.0)
	var seconds := total % 60
	return "%02d:%02d:%02d" % [hours, minutes, seconds]


func record_match(won: bool, draw: bool, kills: int, deaths: int, xp: int) -> void:
	data["matches"] = int(data["matches"]) + 1
	data["kills"] = int(data["kills"]) + kills
	data["deaths"] = int(data["deaths"]) + deaths
	data["xp"] = int(data["xp"]) + xp
	if won:
		data["wins"] = int(data["wins"]) + 1
	elif not draw:
		data["losses"] = int(data["losses"]) + 1
	save_profile()
