extends SceneTree
const OUT := "/opt/cursor/artifacts/siege-engine-deploy"
func _init():
	call_deferred("_run")
func _run():
	var win := root.get_window()
	if win:
		win.size = Vector2i(1648, 928)
		win.content_scale_size = Vector2i(1648, 928)
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var gs := root.get_node_or_null("/root/GameState")
	if gs and gs.has_method("new_game") and (gs.members == null or (gs.members as Array).is_empty()):
		gs.new_game()
	for id in ["siege_trebuchet", "siege_hwacha", "siege_mortar"]:
		gs.add_item(id, 3)
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var scene: Node = (load("res://scenes/siege/siege.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await create_timer(0.35).timeout
	var battle = scene.get("_battle")
	var field = scene.get("_field")
	var side = scene.get("_side_panels")
	var n := 0
	for src in battle.roster:
		if n >= 4: break
		if str(battle.deploy("서문", str(src.get("id","")))) == "":
			n += 1
	scene.call("_move_lord", "서문")
	scene.call("_sync_tokens")
	if side: side.engage_all_gates()
	scene.call("_begin_combat")
	await process_frame
	await create_timer(0.3).timeout
	scene.call("_camera_center_on", battle.ANCHOR["서문"])
	scene.set("_zoom", 1.6)
	scene.call("_apply_camera")
	var hp0 := float(battle.gate_hp["서문"])
	var r1: Dictionary = scene.call("_deploy_siege_item", gs.get_item("siege_trebuchet"))
	print("R1 ", r1, " hp0=", hp0)
	gs.remove_item("siege_trebuchet", 1)
	# wait for move phase then first shot (~0.55 move + 0.35 first tick)
	await create_timer(1.0).timeout
	_snap("05_action_projectile")
	await create_timer(1.2).timeout
	_snap("06_action_gate_chip")
	var r2: Dictionary = scene.call("_deploy_siege_item", gs.get_item("siege_hwacha"))
	print("R2 ", r2)
	gs.remove_item("siege_hwacha", 1)
	await create_timer(0.9).timeout
	_snap("07_action_hwacha")
	print("HP ", battle.gate_hp["서문"], " engines=", field.living_engine_count())
	quit(0)
func _snap(n: String) -> void:
	var img: Image = root.get_texture().get_image()
	img.save_png("%s/%s.png" % [OUT, n])
	print("WROTE ", n)
