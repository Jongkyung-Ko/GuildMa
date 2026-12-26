extends SceneTree

## Validates hunt 5-tier expansion + 9-boss data/systems without claiming visual PASS.
## Run: godot4 --headless --path . -s res://scripts/core/validate_combat_content.gd

var _failed := 0
var _passed := 0
var gs: Node


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("PASS: ", msg)
	_passed += 1


func _finish() -> void:
	print("=== COMBAT CONTENT RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _run() -> void:
	print("=== COMBAT CONTENT VALIDATION ===")
	gs = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return

	gs.new_game()

	# --- Hunt tiers ---
	var hunts: Array = gs.list_hunts()
	if hunts.size() < 5:
		_fail("expected >=5 hunts, got %d" % hunts.size())
	else:
		_pass("hunt count=%d" % hunts.size())

	var expected_ids := ["beginner_forest", "blue_meadow", "twilight_ruins", "cursed_marsh", "abyss_border"]
	var by_id := {}
	for h in hunts:
		by_id[str(h.get("id"))] = h
	for hid in expected_ids:
		if not by_id.has(hid):
			_fail("missing hunt %s" % hid)
		else:
			_pass("hunt present %s" % hid)

	var concurrent_ok := true
	var ranges := {
		"beginner_forest": [4, 6],
		"blue_meadow": [5, 7],
		"twilight_ruins": [5, 7],
		"cursed_marsh": [5, 7],
		"abyss_border": [5, 7],
	}
	for hid in ranges.keys():
		var h: Dictionary = by_id.get(hid, {})
		if h.is_empty():
			continue
		var cmin := int(h.get("concurrent_min", -1))
		var cmax := int(h.get("concurrent_max", -1))
		var want: Array = ranges[hid]
		if cmin != int(want[0]) or cmax != int(want[1]):
			_fail("%s concurrent %d-%d != %d-%d" % [hid, cmin, cmax, want[0], want[1]])
			concurrent_ok = false
		if int(h.get("tier", 0)) < 1:
			_fail("%s missing tier" % hid)
			concurrent_ok = false
		if str(h.get("boss_id", "")) == "":
			_fail("%s missing boss_id" % hid)
			concurrent_ok = false
	if concurrent_ok:
		_pass("all hunt concurrent ranges + tier/boss_id ok")

	# Spawn budget from maze generator for tier 1 vs 5
	var h1: Dictionary = by_id["beginner_forest"]
	var h5: Dictionary = by_id["abyss_border"]
	var map1: Dictionary = MazeGenerator.generate(h1, 42)
	var map5: Dictionary = MazeGenerator.generate(h5, 42)
	var n1 := _avg_monster_count(map1)
	var n5 := _avg_monster_count(map5)
	if n1 < 3.0 or n1 > 6.5 or n5 < 4.0 or n5 > 7.5:
		_fail("pack sizes out of fight-time band (t1 avg=%.1f t5 avg=%.1f)" % [n1, n5])
	else:
		_pass("pack sizes stay in fight-time band (t1 avg=%.1f t5 avg=%.1f)" % [n1, n5])

	var elite_room_ok := true
	for rid in map1.get("rooms", {}).keys():
		var er: Dictionary = map1["rooms"][rid]
		if str(er.get("room_type")) != "elite":
			continue
		var elite_n := 0
		for eid in er.get("monsters", []):
			if str(eid).begins_with("elite_"):
				elite_n += 1
		if elite_n != 2:
			_fail("elite room elite count=%d" % elite_n)
			elite_room_ok = false
	if elite_room_ok:
		_pass("elite room keeps two elites")

	# Boss room is single named boss
	var boss_room_ok := true
	for rid in map1.get("rooms", {}).keys():
		var r: Dictionary = map1["rooms"][rid]
		if str(r.get("room_type")) != "boss":
			continue
		var mons: Array = r.get("monsters", [])
		if mons.size() != 1 or str(mons[0]) != str(h1.get("boss_enemy")):
			_fail("boss room monsters=%s" % str(mons))
			boss_room_ok = false
	if boss_room_ok:
		_pass("hunt goal boss room is exclusive single boss")

	# --- Nine bosses ---
	var bosses: Array = gs.list_bosses()
	if bosses.size() != 29:
		_fail("expected 29 bosses, got %d" % bosses.size())
	else:
		_pass("boss catalog count=29")
	var need := ["fenrir", "malkav", "malachi", "gorgon", "lilith", "bone_golem", "behemoth", "vorak", "morgana", "volcano_warden", "demon_king"]
	var b_by := {}
	for b in bosses:
		b_by[str(b.get("id"))] = b
	for bid in need:
		if not b_by.has(bid):
			_fail("missing boss %s" % bid)
			continue
		var b: Dictionary = b_by[bid]
		var phases: Array = b.get("phases", [])
		if phases.size() != 3:
			_fail("%s phases=%d" % [bid, phases.size()])
		else:
			_pass("%s has 3 phases" % bid)
		var skills: Dictionary = b.get("skills", {})
		if skills.is_empty():
			_fail("%s has no skills" % bid)
		var spawn: Dictionary = b.get("spawn", {})
		if str(spawn.get("kind", "")) == "":
			_fail("%s missing spawn.kind" % bid)

	# Exclusive spawn kinds — no single screen dumps all bosses
	var hunt_goal_n := 0
	var dungeon_n := 0
	var special_n := 0
	for b in bosses:
		match str(b.get("spawn", {}).get("kind", "")):
			"hunt_goal":
				hunt_goal_n += 1
			"dungeon_floor":
				dungeon_n += 1
			"special_encounter":
				special_n += 1
	if hunt_goal_n != 15 or dungeon_n != 6 or special_n != 6:
		_fail("spawn split hunt=%d dungeon=%d special=%d" % [hunt_goal_n, dungeon_n, special_n])
	else:
		_pass("spawn conditions split 15 hunt / 6 dungeon / 6 special")

	# Fenrir end-to-end data wiring
	var fenrir: Dictionary = b_by.get("fenrir", {})
	if str(fenrir.get("spawn", {}).get("hunt_id", "")) != "beginner_forest":
		_fail("fenrir not bound to beginner_forest")
	else:
		_pass("fenrir bound to beginner_forest")
	var summary: Dictionary = gs.grant_boss_rewards("fenrir")
	if int(summary.get("gold", 0)) <= 0:
		_fail("fenrir rewards gold missing")
	else:
		_pass("fenrir rewards gold=%d exp=%d" % [int(summary.get("gold")), int(summary.get("exp"))])
	if not gs.is_boss_cleared("fenrir"):
		_fail("fenrir not marked cleared")
	else:
		_pass("fenrir marked cleared")

	# Morgana gate
	var gate: Dictionary = gs.can_start_special_encounter("morgana_sanctum")
	if bool(gate.get("ok", false)):
		_fail("morgana should be gated before lilith+behemoth")
	else:
		_pass("morgana gated: %s" % str(gate.get("reason")))
	gs.bosses_cleared["lilith"] = true
	gs.bosses_cleared["behemoth"] = true
	gate = gs.can_start_special_encounter("morgana_sanctum")
	if not bool(gate.get("ok", false)):
		_fail("morgana should unlock after lilith+behemoth")
	else:
		_pass("morgana unlocks after prerequisites")

	# Dungeon floors use bone_golem / behemoth
	var ddef: Dictionary = gs.get_dungeon_def("shadow_crypt")
	var bf: Dictionary = ddef.get("boss_floors", {})
	if str(bf.get("5", {}).get("enemy_id", "")) != "boss_bone_golem":
		_fail("dungeon F5 not bone_golem")
	else:
		_pass("dungeon F5 = bone_golem")
	if str(bf.get("10", {}).get("enemy_id", "")) != "boss_behemoth":
		_fail("dungeon F10 not behemoth")
	else:
		_pass("dungeon F10 = behemoth")

	# South volcano lair: 7 floors, mid boss, demon king, entry gates.
	var volcano: Dictionary = gs.get_dungeon_def("den_south_volcano")
	if int(volcano.get("max_floor", 0)) != 7 or str(volcano.get("boss_id", "")) != "demon_king":
		_fail("den_south_volcano missing 7-floor demon king")
	elif not bool(volcano.get("ascend", false)):
		_fail("den_south_volcano should climb upward")
	elif not gs.has_method("dungeon_ascends") or not bool(gs.dungeon_ascends("den_south_volcano")):
		_fail("dungeon_ascends missing for south volcano")
	elif bool(gs.dungeon_ascends("shadow_crypt")):
		_fail("shadow_crypt should stay a downward dungeon")
	elif str(gs.get_dungeon_floor_def("den_south_volcano", 4).get("boss_id", "")) != "volcano_warden":
		_fail("volcano floor 4 is not volcano_warden")
	elif str(gs.get_dungeon_floor_def("den_south_volcano", 7).get("boss_id", "")) != "demon_king":
		_fail("volcano floor 7 is not demon_king")
	else:
		var throne: Array = gs.get_dungeon_floor_def("den_south_volcano", 7).get("enemies", [])
		var need_escort := ["boss_demon_king", "dk_retainer_tank", "dk_retainer_dps", "dk_retainer_healer"]
		var escort_ok := throne.size() == need_escort.size()
		for eid in need_escort:
			if not throne.has(eid):
				escort_ok = false
		if not escort_ok:
			_fail("volcano floor 7 missing demon king escorts: %s" % str(throne))
		else:
			_pass("south volcano dungeon floors 1-7 with warden, demon king, and escorts")
		var escort_hp_ok := true
		var enemy_file := FileAccess.open("res://data/combat/enemies.json", FileAccess.READ)
		var enemy_root: Variant = JSON.parse_string(enemy_file.get_as_text()) if enemy_file else {}
		var enemy_rows: Array = enemy_root.get("enemies", []) if typeof(enemy_root) == TYPE_DICTIONARY else []
		for eid in ["dk_retainer_tank", "dk_retainer_dps", "dk_retainer_healer"]:
			var edef := {}
			for row in enemy_rows:
				if typeof(row) == TYPE_DICTIONARY and str(row.get("id", "")) == eid:
					edef = row
					break
			if edef.is_empty() or float(edef.get("hp", 0)) > 40000.0 or float(edef.get("hp", 0)) < 10000.0:
				escort_hp_ok = false
		if escort_hp_ok:
			_pass("demon king retainers use the shortened fight hp")
		else:
			_fail("demon king retainer hp is outside the level-100 fight window")
	var warden: Dictionary = b_by.get("volcano_warden", {})
	var dk: Dictionary = b_by.get("demon_king", {})
	if float(warden.get("hp", 0)) < 100000.0 or float(dk.get("hp", 0)) <= float(warden.get("hp", 0)) * 0.5:
		_fail("volcano boss hp out of tuned range warden=%s king=%s" % [warden.get("hp"), dk.get("hp")])
	else:
		_pass("volcano boss hp warden=%.0f king=%.0f" % [float(warden.get("hp", 0)), float(dk.get("hp", 0))])
	var dk_skills: Dictionary = dk.get("skills", {})
	for sid in ["SK_BOS_DK_01", "SK_BOS_DK_02", "SK_BOS_DK_03", "SK_BOS_DK_04", "SK_BOS_DK_05", "SK_BOS_DK_06", "SK_BOS_DK_07", "SK_BOS_DK_08"]:
		if not dk_skills.has(sid):
			_fail("demon king missing skill %s" % sid)
	if dk_skills.size() >= 8:
		_pass("demon king skill kit=%d" % dk_skills.size())
	var lair_gate: Dictionary = gs.can_enter_lair("south_volcano")
	if bool(lair_gate.get("ok", false)):
		_fail("south volcano should be gated on a fresh guild")
	else:
		_pass("south volcano gated: %s" % str(lair_gate.get("reason")))
	for m in gs.members:
		m["level"] = 100
	gs.castle_owners["abysscal"] = "player"
	lair_gate = gs.can_enter_lair("south_volcano")
	if not bool(lair_gate.get("ok", false)):
		_fail("south volcano should open at guild level 100 after abysscal: %s" % str(lair_gate.get("reason")))
	else:
		_pass("south volcano opens at level 100 after abysscal capture")
	var first_gold_before := int(gs.gold)
	var first: Dictionary = gs.grant_boss_rewards("demon_king")
	var repeat: Dictionary = gs.grant_boss_rewards("demon_king")
	if int(first.get("gold", 0)) < 8000 or not bool(first.get("first_clear", false)):
		_fail("demon king first clear gold too small: %s" % str(first))
	elif int(repeat.get("gold", 0)) >= int(first.get("gold", 0)) or bool(repeat.get("first_clear", true)):
		_fail("demon king repeat reward should be smaller: first=%s repeat=%s" % [str(first), str(repeat)])
	elif int(gs.gold) <= first_gold_before:
		_fail("demon king rewards did not add gold")
	else:
		_pass("demon king first clear gold=%d repeat gold=%d" % [int(first.get("gold")), int(repeat.get("gold"))])
	if gs.get_item("blade_demonking").is_empty() or gs.get_item("demon_sigil").is_empty():
		_fail("demon king loot items missing from catalog")
	else:
		_pass("demon king loot items in catalog")

	# Painted idle art: each boss must resolve bosses/<id>/idle.png
	var painted_ok := 0
	for b in bosses:
		var bid := str(b.get("id", ""))
		var art: String = bid
		if art.begins_with("elf_") or art.begins_with("orc_"):
			art = art.substr(4)
		var path := "res://assets/sprites/monsters/bosses/%s/idle.png" % art
		if not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
			_fail("missing painted idle for %s -> %s" % [bid, path])
			continue
		if bool(b.get("placeholder_art", true)):
			_fail("%s still marked placeholder_art" % bid)
			continue
		painted_ok += 1
	if painted_ok == 29:
		_pass("all 29 bosses have painted idle.png wired")

	# Save/load preserves boss clears
	gs.save_game()
	gs.bosses_cleared = {}
	if not gs.load_game():
		_fail("load_game failed")
	elif not gs.is_boss_cleared("fenrir"):
		_fail("boss clear not persisted")
	else:
		_pass("boss clear persists across save/load")

	# 160-item catalog stays off this restore (PR #73 kept main's shop catalog).
	# Boss material grants skip ids that are not in that catalog.
	var catalog_n := int(gs.catalog_items.size())
	if catalog_n < 20:
		_fail("item catalog missing (count=%d)" % catalog_n)
	else:
		_pass("main item catalog kept count=%d" % catalog_n)
	if not gs.buy_item("sword_basic", 1):
		_fail("shop buy regression")
	else:
		_pass("shop buy still works")

	_finish()


func _avg_monster_count(map: Dictionary) -> float:
	var rooms: Dictionary = map.get("rooms", {})
	var total := 0
	var n := 0
	for rid in rooms.keys():
		var r: Dictionary = rooms[rid]
		if str(r.get("room_type")) == "boss":
			continue
		total += int((r.get("monsters", []) as Array).size())
		n += 1
	return 0.0 if n == 0 else float(total) / float(n)
