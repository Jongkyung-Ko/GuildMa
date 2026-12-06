extends SceneTree
func _init(): call_deferred("_run")
func _run() -> void:
	var gs = root.get_node_or_null("/root/GameState")
	if gs: gs.call("new_game")
	var combat = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(combat)
	for _i in 12: await process_frame
	combat.phase = combat.Phase.PAUSED
	DisplayServer.window_set_size(Vector2i(844, 390)); get_root().size = Vector2i(844, 390)
	await process_frame; await process_frame
	for a in combat.call("get_allies"):
		print("ally ", a.display_name, " scale=", a._visual_root.scale, " sprite_scale=", a._sprite_scale)
	for e in combat.call("get_enemies"):
		print("enemy ", e.display_name, " scale=", e._visual_root.scale, " sprite_scale=", e._sprite_scale)
	var img = get_root().get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("res://artifacts/hunt_actor_scale")
	var p = ProjectSettings.globalize_path("res://artifacts/hunt_actor_scale/844x390.png")
	img.save_png(p); print("wrote ", p)
	DisplayServer.window_set_size(Vector2i(1366, 768)); get_root().size = Vector2i(1366, 768)
	await process_frame; await process_frame
	img = get_root().get_viewport().get_texture().get_image()
	p = ProjectSettings.globalize_path("res://artifacts/hunt_actor_scale/1366x768.png")
	img.save_png(p); print("wrote ", p); quit(0)
