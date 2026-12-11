extends SceneTree

## Capture siege engine attack pose + projectile flight on the gate siege scene.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_engine_vfx.gd

const OUT := "/opt/cursor/artifacts/siege-engine-vfx"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var win := root.get_window()
	if win:
		win.size = Vector2i(1648, 928)
		win.content_scale_size = Vector2i(1648, 928)
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

	var gs: Node = root.get_node("/root/GameState")
	gs.new_game()
	gs.gold = 99999
	for iid in ["siege_trebuchet", "siege_battering_ram", "siege_ballista", "siege_hwacha", "siege_scatter_gun"]:
		gs.add_item(iid, 3)

	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")

	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.6).timeout

	## Deploy a few members to the center gate so combat can start.
	var battle = scene.get("_battle")
	if battle != null:
		var roster: Array = battle.roster
		var placed := 0
		for src in roster:
			if placed >= 3:
				break
			var err := str(battle.deploy("중문", str(src.get("id", ""))))
			if err == "":
				placed += 1
		if scene.has_method("_sync_tokens"):
			scene.call("_sync_tokens")
		if battle.has_method("set") or true:
			battle.lord_gate = "중문"
		if scene.has_method("_camera_center_on") and battle.get("ANCHOR") != null:
			scene.call("_camera_center_on", battle.ANCHOR["중문"])
		scene.set("_zoom", 1.15)
		if scene.has_method("_apply_camera"):
			scene.call("_apply_camera")

	if scene.has_method("_begin_combat"):
		scene.call("_begin_combat")
	await process_frame
	await create_timer(0.35).timeout

	var field = scene.get("_field")
	if field == null:
		printerr("FAIL: field missing")
		quit(1)
		return
	field.fighting = true

	var r1: Dictionary = field.use_bag_item("siege_trebuchet")
	print("deploy trebuchet: ", r1)
	await create_timer(0.22).timeout
	_snap("01_trebuchet_attack_pose")
	await create_timer(0.28).timeout
	_snap("02_trebuchet_projectile")

	var r2: Dictionary = field.use_bag_item("siege_battering_ram")
	print("deploy ram: ", r2)
	await create_timer(0.18).timeout
	_snap("03_ram_impact")

	var r3: Dictionary = field.use_bag_item("siege_ballista")
	print("deploy ballista: ", r3)
	await create_timer(0.28).timeout
	_snap("04_ballista_bolt")

	var r4: Dictionary = field.use_bag_item("siege_hwacha")
	print("deploy hwacha: ", r4)
	await create_timer(0.22).timeout
	_snap("05_hwacha_salvo")

	var engines: Array = field.active_engines()
	var attack_pose := false
	for eng in engines:
		if eng == null or not is_instance_valid(eng):
			continue
		if float(eng._attack_pose_left) > 0.0:
			attack_pose = true
		if eng._sprite != null and eng._tex_attack != null and eng._sprite.texture == eng._tex_attack:
			attack_pose = true
	var loose := _count_loose_sprites(field)
	print("engines=", engines.size(), " attack_pose=", attack_pose, " projectile_sprites=", loose)
	if engines.is_empty():
		printerr("FAIL: no engines deployed")
		quit(1)
		return
	if not bool(r1.get("ok", false)):
		printerr("FAIL: trebuchet deploy failed")
		quit(1)
		return
	## Projectiles may have finished by last snap; require at least one mid-flight capture earlier via loose>0 OR attack pose sometime.
	## Re-fire one shot and check immediately.
	var eng0 = engines[0]
	eng0._fire()
	await process_frame
	await process_frame
	loose = _count_loose_sprites(field)
	attack_pose = float(eng0._attack_pose_left) > 0.0 or (eng0._sprite != null and eng0._tex_attack != null and eng0._sprite.texture == eng0._tex_attack)
	_snap("06_refire_check")
	print("refire attack_pose=", attack_pose, " projectile_sprites=", loose)
	if not attack_pose and loose <= 0 and eng0._tex_projectile == null and eng0._tex_attack == null:
		printerr("FAIL: no attack/projectile textures loaded")
		quit(1)
		return
	if eng0._tex_attack == null:
		printerr("FAIL: attack texture missing")
		quit(1)
		return
	if eng0._tex_projectile == null:
		printerr("FAIL: projectile texture missing")
		quit(1)
		return
	if not attack_pose:
		printerr("FAIL: attack pose not applied on fire")
		quit(1)
		return
	print("RESULT: PASS")
	quit(0)


func _count_loose_sprites(field) -> int:
	var n := 0
	if field == null or field.actors == null:
		return 0
	var engine_sprites: Dictionary = {}
	for eng in field.active_engines():
		if eng != null and is_instance_valid(eng) and eng._sprite != null:
			engine_sprites[eng._sprite] = true
	for c in field.actors.get_children():
		if c is Sprite2D and not engine_sprites.has(c) and c.get_script() == null:
			n += 1
	return n


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	var path := "%s/%s.png" % [OUT, name]
	img.save_png(path)
	print("saved ", path)
