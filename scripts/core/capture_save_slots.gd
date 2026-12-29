extends SceneTree

## Slot window capture. It writes sample saves, so run it with a throwaway HOME.
## HOME=$(mktemp -d) OUT_DIR=/tmp godot4 --path . --display-driver x11 -s res://scripts/core/capture_save_slots.gd


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gs: Node = root.get_node("/root/GameState")
	var out := OS.get_environment("OUT_DIR")
	gs.new_game(1)
	for spec in [[2, 3, 1], [4, 18, 3], [7, 126, 12], [1, 42, 5]]:
		gs.day = spec[1]
		gs.guild_level = spec[2]
		gs.current_slot = spec[0]
		gs.save_game()
	for size in [Vector2i(1366, 768), Vector2i(844, 390)]:
		root.size = size
		for i in 5:
			await process_frame
		change_scene_to_file("res://scenes/town/town.tscn")
		for i in 10:
			await process_frame
		load("res://scripts/ui/save_slot_panel.gd").open(current_scene, "save")
		for i in 10:
			await process_frame
		root.get_texture().get_image().save_png("%s/save_slots_%dx%d.png" % [out, size.x, size.y])
	quit()
