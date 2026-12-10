extends SceneTree

## Capture half-scale siege engines mid-fire with projectiles.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_engines_vfx.gd

const OUT_DIR := "res://artifacts/siege_engine_vfx"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var win := root.get_window()
	if win:
		win.size = Vector2i(1648, 928)
		win.content_scale_size = Vector2i(1648, 928)
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")

	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs:
		gs.grant_starter_siege_weapons(3)
		for iid in ["siege_trebuchet", "siege_mortar", "siege_ballista", "siege_scatter_gun"]:
			if int(gs.inventory_qty(iid)) < 1:
				gs.add_item(iid, 2)

	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.35).timeout

	var battle = scene.get("_battle")
	var field = scene.get("_field")
	if battle == null or field == null:
		printerr("FAIL missing battle/field")
		quit(1)
		return

	## Deploy a few attackers so combat framing is live.
	var placed := 0
	for src in battle.roster:
		if placed >= 3:
			break
		if str(battle.deploy("중문", str(src.get("id", "")))) == "":
			placed += 1
	battle.lord_gate = "중문"
	if scene.has_method("_sync_tokens"):
		scene.call("_sync_tokens")
	if scene.has_method("_begin_combat"):
		scene.call("_begin_combat")
	if scene.has_method("_camera_center_on") and battle.ANCHOR.has("중문"):
		scene.call("_camera_center_on", battle.ANCHOR["중문"])
		scene.set("_zoom", 1.35)
		scene.call("_apply_camera")
	await process_frame

	for iid in ["siege_trebuchet", "siege_mortar", "siege_ballista"]:
		var res: Dictionary = scene.call("_use_siege_item", iid)
		print("deploy ", iid, " -> ", res)

	var focus := Vector2(1960, 2380)
	for eng0 in field.active_engines():
		if eng0 != null and is_instance_valid(eng0):
			focus = eng0.position
			print("engine ", eng0.item_id, " at ", eng0.position, " shots=", eng0.get("_shots").size() if eng0.get("_shots") != null else -1)
	scene.call("_camera_center_on", focus)
	scene.set("_zoom", 2.0)
	scene.call("_apply_camera")

	## Force a fresh volley so the screenshot catches mid-air ammo.
	for eng_fire in field.active_engines():
		if eng_fire != null and is_instance_valid(eng_fire):
			eng_fire._fire()
	for _i in 4:
		for eng in field.active_engines():
			if is_instance_valid(eng):
				eng._process(0.04)
		await process_frame

	for eng1 in field.active_engines():
		if eng1 != null and is_instance_valid(eng1):
			print("midfire ", eng1.item_id, " shots=", eng1.get("_shots").size() if eng1.get("_shots") != null else -1, " atk_left=", eng1.get("_attack_left"))

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var img: Image = root.get_texture().get_image()
	var path := "%s/engines_firing_1648x928.png" % OUT_DIR
	img.save_png(path)
	print("WROTE ", path)
	DirAccess.make_dir_recursive_absolute("/opt/cursor/artifacts")
	img.save_png("/opt/cursor/artifacts/siege_engines_firing.png")

	for _j in 16:
		for eng2 in field.active_engines():
			if is_instance_valid(eng2):
				eng2._process(0.05)
		await process_frame
	var img2: Image = root.get_texture().get_image()
	var path2 := "%s/engines_impact_1648x928.png" % OUT_DIR
	img2.save_png(path2)
	print("WROTE ", path2)
	img2.save_png("/opt/cursor/artifacts/siege_engines_impact.png")

	## Scale sanity: body scale must be half of the old 0.55.
	var ok_scale := false
	for eng3 in field.active_engines():
		if eng3 == null or not is_instance_valid(eng3):
			continue
		var spr: Sprite2D = eng3.get("_sprite")
		if spr and absf(spr.scale.x - 0.275) < 0.001:
			ok_scale = true
			print("OK engine scale ", spr.scale, " tex=", spr.texture.resource_path if spr.texture else "null")
	if not ok_scale:
		printerr("WARN could not confirm BODY_SCALE on live engine")

	print("=== capture_siege_engines_vfx done ===")
	quit(0)
