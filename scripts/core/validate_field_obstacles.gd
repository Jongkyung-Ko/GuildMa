extends SceneTree

## Fighters stay on the open ground, off the trees, rocks and logs of the hunt and quest backgrounds.
## OUT_DIR=/tmp/field DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/validate_field_obstacles.gd

const WATCH_FRAMES := 420

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(root.size)
	var gs := root.get_node("/root/GameState")
	var router := root.get_node("/root/SceneRouter")
	gs.new_game()
	router.go_village_hunt("elderwood", true)
	await _fight("hunt", false)
	router.go_village_hunt("elderwood", true)
	await _fight("hunt_boss", true)
	## Every hunting ground has its own painting, and its walkable ground is traced.
	var played := {"res://assets/backgrounds/combat_bg.png": true}
	for hunt in gs.list_hunts():
		var bg := str(hunt.get("background", ""))
		_expect(ResourceLoader.exists(bg) and CombatFieldBounds.GROUND_ROWS.has(bg), "%s background %s" % [hunt.id, bg])
		if played.has(bg):
			continue
		played[bg] = true
		router.go_hunt(str(hunt.id), true)
		await _fight("hunt_" + str(hunt.id), false)
		_expect(current_scene.get_node("Battlefield/Ground").texture.resource_path == bg, "%s shows its background" % hunt.id)
	_expect(played.size() == 9, "nine hunting-ground backgrounds (%d)" % played.size())
	for quest in gs.quest_catalog:
		gs.accept_quest(quest.id)
		var gate: Dictionary = router.go_mission(quest.id)
		if gate.get("ok", true):
			await _fight(str(quest.id), false)
		else:
			_expect(false, "%s starts: %s" % [quest.id, gate])
	print("=== FIELD RESULT: %s ===" % ("PASS" if _failed == 0 else "%d FAILED" % _failed))
	quit(mini(_failed, 1))


func _fight(tag: String, boss: bool) -> void:
	for i in 30:
		await process_frame
	var combat := current_scene
	var rows: Array = CombatFieldBounds.ground_rows
	_expect(not rows.is_empty(), "%s has a traced ground" % tag)
	if rows.is_empty():
		return
	if boss:
		combat._spawn_one_enemy(combat._enemy_def_by_id("boss_fenrir"), 0)
	var fighters: Array = combat.get_allies() + combat.get_enemies()
	for f in fighters: ## Nobody falls, so the watch covers a long fight.
		f.hp_max = 1.0e7
		f.hp = 1.0e7
	var out := 0
	var worst := ""
	for i in WATCH_FRAMES:
		if i == WATCH_FRAMES / 3: ## Push everyone at the corners and edges.
			var pushes := [Vector2(0, 0), Vector2(1280, 0), Vector2(0, 720), Vector2(1280, 720), Vector2(640, 0)]
			for n in fighters.size():
				fighters[n].global_position = pushes[n % pushes.size()]
				fighters[n]._clamp_to_field()
		if i == WATCH_FRAMES * 2 / 3:
			combat.set_party_stance("retreat")
		await physics_frame
		for f in fighters:
			var p: Vector2 = f.global_position
			var span := CombatFieldBounds.ground_span(p.y)
			## Pushing between fighters may show for one step before the next clamp.
			if p.y < rows[0][0] - 6.0 or p.y > rows[-1][0] + 6.0 or p.x < span.x - 6.0 or p.x > span.y + 6.0:
				out += 1
				worst = "%s at %s" % [f.display_name, p]
		if i == WATCH_FRAMES / 3 + 4 or i == WATCH_FRAMES / 3 - 1:
			await _shot("%s_%s" % [tag, "corners" if i > WATCH_FRAMES / 3 else "fight"])
	_expect(out == 0, "%s: %d fighters stay on open ground (%d outside, %s)" % [tag, fighters.size(), out, worst])
	var hurt := fighters.filter(func(f): return f.hp < f.hp_max).size()
	_expect(hurt >= 2, "%s: they still reach each other (%d hurt)" % [tag, hurt])


func _shot(shot_name: String) -> void:
	var dir := OS.get_environment("OUT_DIR")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(dir)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [dir, shot_name])


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])
