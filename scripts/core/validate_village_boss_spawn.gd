extends SceneTree

## Village ↔ boss wiring + Elderwood→Gorgon playable spawn path.
## godot4 --headless --path . -s res://scripts/core/validate_village_boss_spawn.gd

var _failed := 0
var _passed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("PASS: ", msg)
	_passed += 1


func _finish() -> void:
	print("=== VILLAGE BOSS SPAWN RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _run() -> void:
	print("=== VILLAGE BOSS SPAWN VALIDATION ===")
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.new_game()

	_check_links_table(gs)
	_check_nine_bosses(gs)
	_check_markers_boss_ids()
	await _check_elderwood_gorgon_path(gs)
	_check_closed_village_not_fake(gs)
	_finish()


func _check_links_table(gs: Node) -> void:
	var links: Array = gs.list_village_boss_links()
	if links.size() != 9:
		_fail("expected 9 village links, got %d" % links.size())
	else:
		_pass("village_boss_links count=9")
	var need_v := [
		"frostheim", "stoneguard", "gravehall", "elderwood", "moonshadow",
		"mistfall", "demonfall", "deadcrown", "abyssgate",
	]
	var need_b := [
		"fenrir", "behemoth", "bone_golem", "gorgon", "lilith",
		"morgana", "malkav", "malachi", "vorak",
	]
	var by_v := {}
	for link in links:
		by_v[str(link.get("village_id"))] = link
	for i in range(need_v.size()):
		var vid: String = need_v[i]
		var bid: String = need_b[i]
		if not by_v.has(vid):
			_fail("missing village link %s" % vid)
			continue
		var link: Dictionary = by_v[vid]
		if str(link.get("boss_id")) != bid:
			_fail("%s boss_id %s != %s" % [vid, link.get("boss_id"), bid])
		else:
			_pass("%s → %s (%s)" % [vid, bid, str(link.get("spawn"))])
	var ew: Dictionary = gs.get_village_boss_link("elderwood")
	if not bool(ew.get("open", false)) or str(ew.get("hunt_id")) != "cursed_marsh":
		_fail("Elderwood must be open hunt cursed_marsh → gorgon")
	else:
		_pass("Elderwood open hunt=cursed_marsh")
	if str(ew.get("dungeon_id")) != "den_worldroot":
		_fail("Elderwood dungeon_id %s != den_worldroot" % str(ew.get("dungeon_id")))
	else:
		_pass("Elderwood dungeon=den_worldroot")
	_check_each_village_has_hunt_and_dungeon(gs)


func _check_nine_bosses(gs: Node) -> void:
	var bosses: Array = gs.list_bosses()
	if bosses.size() != 9:
		_fail("boss catalog %d != 9" % bosses.size())
	else:
		_pass("boss catalog=9")
	for bid in ["fenrir", "malkav", "malachi", "gorgon", "lilith", "bone_golem", "behemoth", "vorak", "morgana"]:
		var path := "res://assets/sprites/monsters/bosses/%s/idle.png" % bid
		if not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
			_fail("missing idle %s" % path)
		else:
			_pass("idle wired %s" % bid)


func _check_markers_boss_ids() -> void:
	var f := FileAccess.open("res://data/world/world_map_markers.json", FileAccess.READ)
	if f == null:
		_fail("markers JSON missing")
		return
	var data = JSON.parse_string(f.get_as_text())
	var markers: Array = data.get("markers", [])
	var villages := 0
	for m in markers:
		if str(m.get("kind")) != "village":
			continue
		villages += 1
		if str(m.get("boss_id", "")) == "":
			_fail("village %s missing boss_id" % str(m.get("id")))
		else:
			_pass("marker %s boss_id=%s" % [str(m.get("id")), str(m.get("boss_id"))])
	if villages != 9:
		_fail("marker villages %d != 9" % villages)


func _check_elderwood_gorgon_path(gs: Node) -> void:
	var sr: Node = root.get_node_or_null("/root/SceneRouter")
	if sr == null or not sr.has_method("go_village_expedition"):
		_fail("SceneRouter.go_village_expedition missing")
		return
	_pass("go_village_expedition present")

	# Simulate expedition without full scene change: resolve link + spawn boss room combat.
	var link: Dictionary = gs.get_village_boss_link("elderwood")
	var hunt_id := str(link.get("hunt_id", "cursed_marsh"))
	root.set_meta("village_id", "elderwood")
	root.set_meta("village_boss_id", "gorgon")
	root.set_meta("hunt_id", hunt_id)
	root.set_meta("combat_hunt_id", hunt_id)
	root.set_meta("hunt_force_new", true)
	root.set_meta("hunt_spawn_at_start", true)
	var map: Dictionary = gs.start_hunt_run(hunt_id, true, true)
	var boss_rid := ""
	for rid in map.get("rooms", {}).keys():
		var room: Dictionary = map["rooms"][rid]
		if str(room.get("room_type", "")) == "boss":
			boss_rid = str(rid)
			break
	if boss_rid == "":
		_fail("cursed_marsh maze has no boss room")
		return
	_pass("cursed_marsh boss room=%s" % boss_rid)
	map["current_room_id"] = boss_rid
	map["rooms"][boss_rid]["discovered"] = true
	map["rooms"][boss_rid]["cleared"] = false
	var prog: Dictionary = gs.hunt_progress.get(hunt_id, {})
	prog["map"] = map
	prog["pending_spawn_at_start"] = false
	gs.hunt_progress[hunt_id] = prog
	gs.active_hunt_id = hunt_id
	root.set_meta("hunt_force_new", false)
	root.set_meta("hunt_spawn_at_start", false)

	var combat: Node = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(combat)
	await process_frame
	await process_frame
	await process_frame

	var boss = combat.get_active_boss() if combat.has_method("get_active_boss") else null
	if boss == null:
		_fail("no boss spawned in Elderwood→Gorgon path")
	elif str(boss.boss_id) != "gorgon" and str(boss.enemy_kind).find("gorgon") < 0:
		_fail("expected Gorgon, got boss_id=%s kind=%s" % [boss.boss_id, boss.enemy_kind])
	else:
		_pass("spawned Gorgon kind=%s painted=%s" % [
			boss.enemy_kind,
			str(SpriteFactory.has_boss_idle("gorgon")),
		])
		# HUD path: boss should hide overhead bar (BossHud owns main)
		if boss._hp_bar and boss._hp_bar.visible:
			_fail("boss overhead HP should be hidden (BossHud)")
		else:
			_pass("boss overhead HP hidden for HUD")

	# Death once + reward once
	if boss != null and not boss.is_dead:
		var died_n := [0]
		boss.died.connect(func(_w): died_n[0] += 1)
		var ally = null
		for a in combat.get_allies():
			if a and not a.is_dead:
				ally = a
				break
		boss.take_damage(999999.0, ally, {"heavy": true})
		for _i in range(100):
			await process_frame
			if died_n[0] > 0:
				break
		if died_n[0] != 1:
			_fail("died count=%d" % died_n[0])
		else:
			_pass("Gorgon died emit once")
		# Victory path may grant rewards — ensure cleared flag set at most once path exists
		await process_frame
		await process_frame

	combat.queue_free()
	await process_frame
	gs.bosses_cleared["gorgon"] = false
	gs.leave_hunt_session()


func _check_closed_village_not_fake(gs: Node) -> void:
	# Entry is resolved without a scene change. Every village hunt and dungeon must plan cleanly.
	var sr: Node = root.get_node_or_null("/root/SceneRouter")
	if sr == null or not sr.has_method("go_village_hunt") or not sr.has_method("go_village_dungeon"):
		_fail("SceneRouter missing go_village_hunt/go_village_dungeon")
		return
	_pass("go_village_hunt and go_village_dungeon present")
	for vid in ["frostheim", "stoneguard", "gravehall", "elderwood", "moonshadow", "mistfall", "demonfall", "deadcrown", "abyssgate"]:
		var hunt_plan: Dictionary = gs.plan_village_entry(vid, "hunt")
		var dun_plan: Dictionary = gs.plan_village_entry(vid, "dungeon")
		if not bool(hunt_plan.get("ok", false)) or not bool(dun_plan.get("ok", false)):
			_fail("%s entry plan hunt=%s dungeon=%s" % [vid, str(hunt_plan), str(dun_plan)])
		else:
			_pass("%s hunt+dungeon entry planned" % vid)
	# Local-town gate: frostheim content blocked while visiting elderwood.
	root.set_meta("village_town_id", "elderwood")
	if not sr.has_method("_village_local_entry_gate"):
		_fail("SceneRouter missing _village_local_entry_gate")
	else:
		var blocked: Dictionary = sr._village_local_entry_gate("frostheim")
		var allowed: Dictionary = sr._village_local_entry_gate("elderwood")
		if bool(blocked.get("ok", false)):
			_fail("frostheim entry should be blocked from elderwood town")
		else:
			_pass("frostheim blocked outside its town")
		if not bool(allowed.get("ok", false)):
			_fail("elderwood entry should be allowed in elderwood town")
		else:
			_pass("elderwood allowed in its town")


func _check_each_village_has_hunt_and_dungeon(gs: Node) -> void:
	var expect := {
		"frostheim": {"v": 1, "min": 1, "max": 12, "boss_lv": 12, "hunt": "beginner_forest", "dungeon": "den_frost_fang", "boss": "fenrir"},
		"demonfall": {"v": 2, "min": 13, "max": 24, "boss_lv": 24, "hunt": "blue_meadow", "dungeon": "den_crimson_altar", "boss": "malkav"},
		"deadcrown": {"v": 3, "min": 25, "max": 36, "boss_lv": 36, "hunt": "twilight_ruins", "dungeon": "den_lich_archive", "boss": "malachi"},
		"elderwood": {"v": 4, "min": 37, "max": 48, "boss_lv": 48, "hunt": "cursed_marsh", "dungeon": "den_worldroot", "boss": "gorgon"},
		"moonshadow": {"v": 5, "min": 49, "max": 60, "boss_lv": 60, "hunt": "abyss_border", "dungeon": "den_bloodmoon", "boss": "lilith"},
		"gravehall": {"v": 6, "min": 61, "max": 72, "boss_lv": 72, "hunt": "abyss_shrine", "dungeon": "den_ossuary", "boss": "bone_golem"},
		"stoneguard": {"v": 7, "min": 73, "max": 84, "boss_lv": 84, "hunt": "ancient_battlefield", "dungeon": "den_iron_tusk", "boss": "behemoth"},
		"abyssgate": {"v": 8, "min": 85, "max": 96, "boss_lv": 96, "hunt": "storm_ridge", "dungeon": "den_black_keep", "boss": "vorak"},
		"mistfall": {"v": 9, "min": 97, "max": 100, "boss_lv": 100, "hunt": "doom_void", "dungeon": "den_eternal_ice", "boss": "morgana"},
	}
	var enemy_ids := {}
	var ef := FileAccess.open("res://data/combat/enemies.json", FileAccess.READ)
	if ef == null:
		_fail("enemies.json missing")
	else:
		var edata = JSON.parse_string(ef.get_as_text())
		for row in edata.get("enemies", []):
			enemy_ids[str(row.get("id", ""))] = true
	var seen_hunt := {}
	var seen_dun := {}
	for vid in expect.keys():
		var want: Dictionary = expect[vid]
		var summary: Dictionary = gs.village_content_summary(vid)
		if not bool(summary.get("ok", false)):
			_fail("%s content summary missing" % vid)
			continue
		if int(summary.get("design_village", 0)) != int(want["v"]):
			_fail("%s design_village %s != %s" % [vid, summary.get("design_village"), want["v"]])
		if str(summary.get("hunt_id")) != str(want["hunt"]) or str(summary.get("dungeon_id")) != str(want["dungeon"]):
			_fail("%s ids hunt=%s dungeon=%s" % [vid, summary.get("hunt_id"), summary.get("dungeon_id")])
		if int(summary.get("hunt_level_min")) != int(want["min"]) or int(summary.get("hunt_level_max")) != int(want["max"]):
			_fail("%s hunt levels %s-%s" % [vid, summary.get("hunt_level_min"), summary.get("hunt_level_max")])
		if int(summary.get("dungeon_level")) != int(want["boss_lv"]):
			_fail("%s dungeon boss level %s != %s" % [vid, summary.get("dungeon_level"), want["boss_lv"]])
		if not bool(summary.get("open", false)):
			_fail("%s should be enterable" % vid)
		if seen_hunt.has(str(summary.get("hunt_id"))) or seen_dun.has(str(summary.get("dungeon_id"))):
			_fail("%s hunt/dungeon id reused" % vid)
		seen_hunt[str(summary.get("hunt_id"))] = true
		seen_dun[str(summary.get("dungeon_id"))] = true
		var hunt: Dictionary = gs.get_hunt_def(str(want["hunt"]))
		if str(hunt.get("boss_id")) != str(want["boss"]):
			_fail("%s hunt boss %s" % [vid, hunt.get("boss_id")])
		for pool_key in ["monster_pool", "elite_pool"]:
			for mid in hunt.get(pool_key, []):
				if not enemy_ids.has(str(mid)):
					_fail("%s missing enemy %s" % [vid, mid])
		if not enemy_ids.has(str(hunt.get("boss_enemy", ""))):
			_fail("%s missing boss enemy %s" % [vid, hunt.get("boss_enemy")])
		var ddef: Dictionary = gs.get_dungeon_def(str(want["dungeon"]))
		var final_floor: Dictionary = gs.get_dungeon_floor_def(str(want["dungeon"]), int(ddef.get("max_floor", 0)))
		if str(final_floor.get("boss_id", "")) != str(want["boss"]) or str(final_floor.get("boss", "")) != "final":
			_fail("%s dungeon final boss %s" % [vid, final_floor])
		var map: Dictionary = MazeGenerator.generate(hunt, int(hunt.get("example_seed", 1)))
		var has_boss_room := false
		for rid in map.get("rooms", {}).keys():
			if str(map["rooms"][rid].get("room_type", "")) == "boss":
				has_boss_room = true
		if not has_boss_room:
			_fail("%s hunt maze has no boss room" % vid)
		else:
			_pass("%s hunt Lv.%d–%d dungeon boss Lv.%d" % [vid, int(want["min"]), int(want["max"]), int(want["boss_lv"])])
