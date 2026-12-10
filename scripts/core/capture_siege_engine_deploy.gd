extends SceneTree

## Capture siege-engine summon at the lord during castle siege.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_engine_deploy.gd

const OUT_ART := "/opt/cursor/artifacts/siege-engine-deploy"
const OUT_DOCS := "res://docs/reviews/siege-items/captures"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var win := root.get_window()
	if win:
		win.size = Vector2i(1648, 928)
		win.content_scale_size = Vector2i(1648, 928)
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

	DirAccess.make_dir_recursive_absolute(OUT_ART)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DOCS))

	var gs := root.get_node_or_null("/root/GameState")
	if gs == null:
		printerr("FAIL: GameState missing")
		quit(1)
		return
	if gs.has_method("new_game") and (gs.members == null or (gs.members as Array).is_empty()):
		gs.new_game()
	for id in ["siege_trebuchet", "siege_hwacha", "siege_ballista", "siege_battering_ram"]:
		gs.add_item(id, 2)

	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")

	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.4).timeout

	var battle = scene.get("_battle")
	var field = scene.get("_field")
	var side = scene.get("_side_panels")
	if battle == null or field == null:
		printerr("FAIL: battle/field missing")
		quit(1)
		return

	# Deploy a few attackers and put the lord on 서문.
	var placed := 0
	for src in battle.roster:
		if placed >= 5:
			break
		if str(battle.deploy("서문", str(src.get("id", "")))) == "":
			placed += 1
	scene.call("_move_lord", "서문")
	scene.call("_sync_tokens")
	if side != null and side.has_method("engage_all_gates"):
		side.engage_all_gates()
	scene.call("_begin_combat")
	await process_frame
	await create_timer(0.35).timeout

	scene.call("_camera_center_on", battle.ANCHOR["서문"])
	scene.set("_zoom", 1.35)
	scene.call("_apply_camera")
	await process_frame
	_snap("01_before_summon")

	var item: Dictionary = gs.get_item("siege_trebuchet")
	var res: Dictionary = scene.call("_deploy_siege_item", item)
	print("DEPLOY ", res)
	if not bool(res.get("ok", false)):
		printerr("FAIL deploy: ", res)
		quit(1)
		return
	# Spend one copy so inventory matches UI flow.
	gs.remove_item("siege_trebuchet", 1)
	await process_frame
	await create_timer(0.55).timeout
	_snap("02_trebuchet_summoned")

	# Let it fire a couple ticks.
	for _i in 40:
		await process_frame
	_snap("03_trebuchet_firing")

	var hp0 := float(battle.gate_hp.get("서문", 0))
	print("GATE_HP_AFTER ", hp0)

	var res2: Dictionary = scene.call("_deploy_siege_item", gs.get_item("siege_ballista"))
	print("DEPLOY2 ", res2)
	gs.remove_item("siege_ballista", 1)
	await process_frame
	await create_timer(0.5).timeout
	_snap("04_two_engines")

	print("=== capture_siege_engine_deploy done engines=", field.living_engine_count(), " ===")
	quit(0)


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img == null or img.get_width() < 8:
		printerr("FAIL empty capture ", name)
		return
	var art := "%s/%s.png" % [OUT_ART, name]
	var docs := "%s/%s.png" % [OUT_DOCS, name]
	img.save_png(art)
	img.save_png(ProjectSettings.globalize_path(docs))
	print("WROTE ", art)
