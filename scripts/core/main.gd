extends Node


func _ready() -> void:
	call_deferred("_boot")


func _boot() -> void:
	preload("res://scripts/ui/settings_screen.gd").apply_saved_window_mode()
	# First boot → title BGM (Sovereign of the Keep) via AudioManager.on_enter_title().
	SceneRouter.go_title()
