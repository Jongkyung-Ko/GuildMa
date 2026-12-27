extends SceneTree

## DISPLAY=:1 godot4 --path . --display-driver x11 --audio-driver Dummy -s res://scripts/core/validate_siege_troop_hud.gd

var failures := 0
var scene: Node
var battle
var field
var out_dir := "/opt/cursor/artifacts/siege-live-hud/latest"

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, msg: String) -> void:
	if ok:
		print("OK: ", msg)
	else:
		failures += 1
		printerr("FAIL: ", msg)

func settle(n: int = 3) -> void:
	for i in n:
		await process_frame

func label(side: String) -> Label:
	return scene.find_child("AttackerCountHud" if side == "atk" else "DefenderCountHud", true, false) as Label

func parse(side: String) -> Vector2i:
	var lab := label(side)
	if lab == null:
		return Vector2i(-1, -1)
	var parts := lab.text.split("/")
	if parts.size() != 2:
		return Vector2i(-1, -1)
	return Vector2i(int(parts[0]), int(parts[1]))

func expected(side: String) -> Vector2i:
	var n := 0
	for uid in field.fighters.keys():
		var f = field.fighters[uid]
		if f == null or not is_instance_valid(f) or f.is_dead or float(f.hp) <= 0.0:
			continue
		if field._summons.has(uid):
			continue
		var fside := "def" if str(f.siege_side) == "def" else "atk"
		if fside == side:
			n += 1
	var reserves: int = battle.reserve_count() if side == "atk" else battle.occupying_reserves.size()
	return Vector2i(n, n + reserves)

func verify(stage: String) -> void:
	for side in ["atk", "def"]:
		var actual := parse(side)
		var want := expected(side)
		check(actual == want, "%s %s: %s, expected %s" % [stage, side, actual, want])
		var lab := label(side)
		if lab != null:
			var width := lab.get_theme_font("font").get_string_size(lab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lab.get_theme_font_size("font_size")).x
			check(width <= lab.size.x, "%s %s text fits (%s)" % [stage, side, lab.text])

func verify_timer_background() -> void:
	var bar := scene.find_child("TopInfoBar", true, false) as TextureRect
	var img := bar.texture.get_image()
	var source := (load("res://assets/backgrounds/siege/siege_ui_layout_ref.png") as Texture2D).get_image()
	if source.get_width() != 1648 or source.get_height() != 928:
		source.resize(1648, 928, Image.INTERPOLATE_LANCZOS)
	var remnants := 0
	for y in range(13, 54):
		for x in range(750, 903):
			var c := img.get_pixel(x, y)
			if maxf(c.r, maxf(c.g, c.b)) > 0.3:
				remnants += 1
	check(remnants == 0, "timer background has no baked clock or digits (%d)" % remnants)
	var changed_frame := 0
	for y in [8, 9, 57, 58]:
		for x in range(755, 915):
			var a := img.get_pixel(x, y)
			var b := source.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.03:
				changed_frame += 1
	check(changed_frame == 0, "timer frame remains intact (%d)" % changed_frame)

func kill(uid: String) -> void:
	var f = field.fighters.get(uid)
	if f == null:
		check(false, "missing fighter " + uid)
		return
	f.hp = 0.0
	f._die()

func save(n: String, size: Vector2i) -> void:
	if OS.get_environment("SIEGE_HUD_CAPTURE") != "1":
		return
	await RenderingServer.frame_post_draw
	var path := "%s/%s_%dx%d.png" % [out_dir, n, size.x, size.y]
	root.get_texture().get_image().save_png(path)
	print("WROTE ", path)

func _run() -> void:
	var custom := OS.get_environment("CAPTURE_DIR")
	if custom != "":
		out_dir = custom
	DirAccess.make_dir_recursive_absolute(out_dir)
	for size in [Vector2i(1366, 768), Vector2i(844, 390)]:
		var win := root.get_window()
		win.size = size
		win.content_scale_size = size
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		root.set_meta("village_town_id", "elderwood")
		root.set_meta("siege_castle_id", "eldria")
		root.set_meta("siege_village_id", "elderwood")
		scene = load("res://scenes/siege/siege.tscn").instantiate()
		root.add_child(scene)
		await settle()
		await create_timer(0.2).timeout
		battle = scene.get("_battle")
		field = scene.get("_field")
		scene.call("_fit_design")
		await settle()
		verify("before deployment")
		verify_timer_background()
		check(parse("atk").x == 1, "only the attacking lord starts on the battlefield")
		await save("before", size)

		var first_id := str(battle.roster[0].get("id", ""))
		battle.deploy("서문", first_id)
		await settle(2)
		verify("single deployment")
		check(parse("atk").x == 2, "deployment increases attacker count")
		battle.deploy("서문", first_id)
		await settle(2)
		verify("undeploy")
		check(parse("atk").x == 1, "undeploying returns attacker to reserve")

		# Add defending reserves to exercise reinforcement.
		battle.occupying_reserves.append(battle.roster[0].duplicate(true))
		battle.occupying_reserves.append(battle.roster[1].duplicate(true))
		battle.auto_deploy()
		field.sync()
		scene.call("_begin_combat")
		field.fighting = false
		await settle(2)
		verify("combat started")

		var before := parse("atk")
		var atk_uid := str(battle.attackers["서문"][0]["uid"])
		kill(atk_uid)
		await settle(1)
		check(parse("atk") == before - Vector2i(1, 1), "attacker death updates immediately: %s -> %s" % [before, parse("atk")])
		verify("attacker death")

		var def_before := parse("def")
		var reserves_before: int = battle.occupying_reserves.size()
		var tower_uid := str(battle.defenders["탑"][0]["uid"])
		kill(tower_uid)
		await settle(1)
		check(parse("def") == def_before - Vector2i(1, 1), "tower defender death updates immediately")
		field.retire_fighter(field.fighters[tower_uid])
		field.sync()
		await settle(2)
		check(battle.occupying_reserves.size() == reserves_before - 1, "one defending reserve reinforces the tower")
		check(parse("def") == Vector2i(def_before.x, def_before.y - 1), "reinforcement increases battlefield count and keeps remaining total")
		verify("reinforcement")

		var mover = field.fighters[str(battle.attackers["중문"][0]["uid"])]
		mover.supporting_tower = true
		field.spawn_shield_goblin(mover)
		await create_timer(0.2).timeout
		check(field._summons.size() > 0, "summon created")
		verify("tower support and summon")

		battle.gate_hp["서문"] = 0.0
		var remaining_reserves: int = battle.occupying_reserves.size()
		var sent: int = battle.send_reserves_to_tower()
		field.sync()
		await settle(2)
		check(sent > 0 and sent == remaining_reserves, "remaining defending reserves sent to tower")
		verify("reserves sent")

		kill("def_lord")
		await settle(1)
		verify("defending lord death")
		battle.elapsed_sec = 125.0
		await create_timer(0.2).timeout
		var timer := scene.find_child("SiegeTimerHud", true, false) as Label
		check(timer != null and timer.text == battle.time_text(), "remaining time is live")
		verify("periodic refresh")
		await save("combat", size)

		kill("lord")
		battle.mark_lord_defeated()
		await settle(2)
		verify("battle ended")
		check(parse("atk") == expected("atk"), "final attacker count")
		await save("ended", size)

		scene.queue_free()
		await settle()

	print("=== troop hud test done fails=%d ===" % failures)
	quit(0 if failures == 0 else 1)
