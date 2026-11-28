extends Node


func _ready() -> void:
	if NetworkManager.consume_command_line():
		return
	SceneFlow.goto_menu()
