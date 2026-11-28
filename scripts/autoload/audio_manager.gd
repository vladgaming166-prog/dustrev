extends Node

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_i := 0
var _music: AudioStreamPlayer
var _music_id := ""


func _ready() -> void:
	_ensure_bus("Music")
	_ensure_bus("SFX")
	_ensure_bus("Weapons")
	for i in 16:
		var player := AudioStreamPlayer.new()
		player.bus = "SFX"
		add_child(player)
		_pool.append(player)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.volume_db = 0.0
	add_child(_music)


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")


func set_bus_linear(bus_name: String, linear: float) -> void:
	_ensure_bus(bus_name)
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var db := -80.0 if linear <= 0.001 else linear_to_db(linear)
	AudioServer.set_bus_volume_db(idx, db)


func stream(id: String, looped: bool = false) -> AudioStream:
	var key := id + ("#loop" if looped else "")
	if _streams.has(key):
		return _streams[key]
	var path := "res://assets/audio/%s.wav" % id
	if not ResourceLoader.exists(path):
		return null
	var loaded = load(path)
	if loaded == null:
		return null
	var copy = loaded.duplicate()
	if looped and copy is AudioStreamWAV:
		copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_streams[key] = copy
	return copy


func play_ui(id: String) -> void:
	play_bus(id, "SFX", -6.0)


func play_sfx(id: String, db: float = -2.0) -> void:
	play_bus(id, "SFX", db)


func play_weapon(id: String) -> void:
	play_bus(id, "Weapons", -1.0)


func play_bus(id: String, bus_name: String, db: float) -> void:
	var clip := stream(id)
	if clip == null or _pool.is_empty():
		return
	var player := _pool[_pool_i % _pool.size()]
	_pool_i += 1
	player.bus = bus_name
	player.stream = clip
	player.volume_db = db
	player.play()


func play_3d(id: String, pos: Vector3, db: float = 0.0, bus_name: String = "SFX") -> void:
	var clip := stream(id)
	if clip == null or DisplayServer.get_name() == "headless":
		return
	var player := AudioStreamPlayer3D.new()
	player.bus = bus_name
	player.stream = clip
	player.volume_db = db
	player.unit_size = 6.0
	player.max_distance = 48.0
	player.panning_strength = 1.2
	var parent := get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	parent.add_child(player)
	player.global_position = pos
	player.finished.connect(player.queue_free)
	player.play()


func play_music(id: String) -> void:
	if _music_id == id and _music.playing:
		return
	_music_id = id
	var clip := stream(id, true)
	if clip == null:
		return
	_music.stream = clip
	_music.play()
