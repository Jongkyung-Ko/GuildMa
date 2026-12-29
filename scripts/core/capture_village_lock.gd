extends SceneTree

## World map with locked and opened villages at both landscape sizes.
## OUT_DIR=/tmp/village_lock godot4 --path . --display-driver x11 -s res://scripts/core/capture_village_lock.gd


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var out_dir := OS.get_environment("OUT_DIR")
	if out_dir == "":
		out_dir = "/tmp/village_lock"
	DirAccess.make_dir_recursive_absolute(out_dir)
	await process_frame
	var gs := root.get_node("/root/GameState")
	for size in [Vector2i(1366, 768), Vector2i(844, 390)]:
		root.get_window().size = size
		await create_timer(0.3).timeout
		gs.new_game()
		for shot in ["1_locked", "2_opened", "3_elf"]:
			if shot == "2_opened":
				gs.mark_guildwar_won("moonshadow")
			root.set_meta("world_map_view_id", "elf" if shot == "3_elf" else "human")
			root.set_meta("world_map_select_id", "silvaren" if shot == "3_elf" else "moonshadow")
			var map: Node = load("res://scenes/world_map/world_map.tscn").instantiate()
			root.add_child(map)
			await create_timer(0.4).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%dx%d_%s.png" % [out_dir, size.x, size.y, shot])
			map.free()
	quit(0)
