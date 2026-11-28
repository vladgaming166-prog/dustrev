extends Node

var busy := false
var queued := ""
var in_match := false
var _layer: CanvasLayer
var _fade: ColorRect


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 120
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.01, 0.012, 0.012, 1)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_fade)


func goto_menu() -> void:
	in_match = false
	GameState.reset_combat()
	goto("res://scenes/menu/menu_shell.tscn")


func goto_map() -> void:
	in_match = true
	goto(GameState.map_path())


func goto(path: String) -> void:
	if busy:
		queued = path
		return
	busy = true
	in_match = path.contains("/maps/")
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	if _fade.color.a < 0.95:
		tween.tween_property(_fade, "color:a", 1.0, 0.22)
	tween.tween_callback(_swap.bind(path))
	tween.tween_property(_fade, "color:a", 0.0, 0.32)
	tween.tween_callback(_finished)


func _swap(path: String) -> void:
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("DustRev failed to open %s (%s)" % [path, err])


func _finished() -> void:
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	busy = false
	if queued != "":
		var next := queued
		queued = ""
		goto(next)
