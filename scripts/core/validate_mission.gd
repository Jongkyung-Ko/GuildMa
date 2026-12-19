extends SceneTree

## Headless validation for linear 7-tile quest missions.
## Run: godot4 --headless --path . -s res://scripts/core/validate_mission.gd

const ART := "/opt/cursor/artifacts/mission_validation"
const DOCS := "docs/reviews/mission_validation"
const Q_EX := "q_exterminate"
const Q_HERB := "q_herb"

var _ok := true
var _lines: PackedStringArray = PackedStringArray()
var gs: Node
var sr: Node


func _init() -> void:
	call_deferred("_run")


func _log(msg: String) -> void:
	print(msg)
	_lines.append(msg)


func _pass(msg: String) -> void:
	_log("PASS: " + msg)


func _fail(msg: String) -> void:
	_ok = false
	_log("FAIL: " + msg)


func _flush() -> void:
	DirAccess.make_dir_recursive_absolute(ART)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + DOCS))
	var body := "\n".join(_lines) + "\n"
	var f := FileAccess.open(ART + "/validation_run.log", FileAccess.WRITE)
	if f:
		f.store_string(body)
	var f2 := FileAccess.open("res://" + DOCS + "/validation_run.log", FileAccess.WRITE)
	if f2:
		f2.store_string(body)


func _finish() -> void:
	_flush()
	_log("RESULT: " + ("PASS" if _ok else "FAIL"))
	quit(0 if _ok else 1)


func _run() -> void:
	_log("=== Mission linear quest validation ===")
	_log("Godot: " + str(Engine.get_version_info().get("string", "?")))
	_log("Time UTC: " + Time.get_datetime_string_from_system(true))

	gs = root.get_node_or_null("/root/GameState")
	sr = root.get_node_or_null("/root/SceneRouter")
	if gs == null:
		_fail("GameState autoload missing")
		_finish()
		return
	if sr == null:
		_fail("SceneRouter autoload missing")
		_finish()
		return
	_pass("Autoloads present")

	gs.new_game()

	if int(gs.quest_file.get("version", 0)) < 5:
		_fail("quests.json version should be >= 5")
	else:
		_pass("quests.json v5+")
	if int(gs.quest_file.get("tile_count", 0)) != 7:
		_fail("tile_count should be 7")
	else:
		_pass("tile_count=7")
	if int(gs.quest_file.get("max_clears_per_village", 0)) != 5:
		_fail("max_clears_per_village should be 5")
	else:
		_pass("max_clears_per_village=5")
	if gs.quest_catalog.size() < 4:
		_fail("expected 4 quests in catalog")
	else:
		_pass("4 quests in catalog")

	for qid in [Q_EX, Q_HERB, "q_escort", "q_ruins"]:
		var def: Dictionary = gs.get_quest_def(qid)
		if def.is_empty():
			_fail("missing quest " + qid)
			continue
		var bg := str(def.get("background", ""))
		if bg == "" or not ResourceLoader.exists(bg):
			_fail("background missing for %s (%s)" % [qid, bg])
		else:
			_pass("background ok: " + qid)

	# Village exterminate table — unique primaries within each region
	var ex_table: Dictionary = gs.quest_file.get("village_exterminate", {})
	if ex_table.size() < 9:
		_fail("village_exterminate should cover 9 villages")
	else:
		_pass("village_exterminate 9 villages")
	var by_region := {"central": [], "north": [], "south": []}
	for vid in ex_table.keys():
		var row: Dictionary = ex_table[vid]
		var region := str(row.get("region", ""))
		var prim: Array = row.get("primary", [])
		if prim.is_empty():
			_fail("empty primary for " + str(vid))
		if by_region.has(region):
			by_region[region].append("%s:%s" % [vid, ",".join(PackedStringArray(prim))])
	for region in by_region.keys():
		var rows: Array = by_region[region]
		if rows.size() != 3:
			_fail("%s should have 3 villages, got %d" % [region, rows.size()])
		elif rows[0] == rows[1] or rows[0] == rows[2] or rows[1] == rows[2]:
			_fail("%s villages share identical primary sets" % region)
		else:
			_pass("%s exterminate primaries differ per village" % region)

	# Localized accept at elderwood
	if not gs.accept_quest(Q_EX):
		_fail("accept q_exterminate")
		_finish()
		return
	var aq: Dictionary = gs.get_active_quest(Q_EX, "elderwood")
	if str(aq.get("name", "")).find("퇴치") < 0:
		_fail("localized exterminate name missing 퇴치")
	else:
		_pass("localized name: %s" % aq.get("name"))
	var run: Dictionary = gs.get_mission_run(Q_EX, "elderwood")
	if run.is_empty():
		_fail("mission_run missing after accept")
		_finish()
		return
	if int(run.get("tile_count", 0)) != 7:
		_fail("run tile_count != 7")
	else:
		_pass("run has 7 tiles")
	if str(run.get("mission_type", "")) != "combat_score":
		_fail("q_exterminate should be combat_score")
	else:
		_pass("q_exterminate combat_score")
	var lv1 := int(run.get("enemy_level", 0))
	if lv1 < 1:
		_fail("enemy_level missing")
	else:
		_pass("elderwood exterminate enemy_level=%d" % lv1)
	var final_tile: Dictionary = {}
	for t in run.get("tiles", []):
		if int(t.get("tile", 0)) == 7:
			final_tile = t
			break
	if str(final_tile.get("boss_id", "")) != "fenrir":
		_fail("elderwood final tile should be fenrir boss, got %s" % str(final_tile.get("boss_id", "")))
	else:
		_pass("final tile boss_id=fenrir")
	if not final_tile.get("enemies", []).is_empty():
		_fail("boss tile should not have trash mobs")
	else:
		_pass("boss tile has no trash roster")
	var prev_n := 0
	var depth_ok := true
	for t in run.get("tiles", []):
		var tile_i := int(t.get("tile", 0))
		var n := (t.get("enemies", []) as Array).size()
		if tile_i == 1 and n != 3:
			_fail("elderwood tile 1 should spawn 3 monsters, got %d" % n)
			depth_ok = false
		elif tile_i > 1 and tile_i < 7 and n <= prev_n:
			_fail("tile %d monster count %d should exceed previous %d" % [tile_i, n, prev_n])
			depth_ok = false
		if tile_i < 7:
			prev_n = n
	if depth_ok:
		_pass("elderwood trash tiles start at 3 and grow with depth (tile6=%d)" % prev_n)
	if int(gs.mission_enemy_count_for(1, 1, 1, 7)) != 3:
		_fail("band1 diff1 tile1 count")
	elif int(gs.mission_enemy_count_for(6, 1, 1, 7)) != 8:
		_fail("band1 diff1 tile6 should be 8")
	elif int(gs.mission_enemy_count_for(1, 9, 4, 7)) != 7:
		_fail("band9 diff4 tile1 should be 7")
	elif int(gs.mission_enemy_count_for(6, 9, 4, 7)) != 10:
		_fail("deep late village should cap at 10")
	else:
		_pass("enemy count formula: start 3, +1 per tile, cap 10")

	# Quest difficulty ramp: ruins (diff4) > herb (diff2) > exterminate (diff1) in same village
	gs.new_game()
	var d1: int = int(gs.mission_enemy_level_for(gs.get_quest_def(Q_EX), "elderwood"))
	var d2: int = int(gs.mission_enemy_level_for(gs.get_quest_def(Q_HERB), "elderwood"))
	var d4: int = int(gs.mission_enemy_level_for(gs.get_quest_def("q_ruins"), "elderwood"))
	if not (d1 < d2 and d2 < d4):
		_fail("quest difficulty level ramp failed: %d / %d / %d" % [d1, d2, d4])
	else:
		_pass("quest level ramp %d < %d < %d" % [d1, d2, d4])

	# Higher village band → higher level for same quest
	var south_lv: int = int(gs.mission_enemy_level_for(gs.get_quest_def(Q_EX), "abyssgate"))
	if south_lv <= d1:
		_fail("abyssgate level should exceed elderwood (%d vs %d)" % [south_lv, d1])
	else:
		_pass("village band level %d (elderwood) < %d (abyssgate)" % [d1, south_lv])

	# Moonshadow exterminate pool differs from elderwood
	var eld: Dictionary = gs.localize_quest_for_village(gs.get_quest_def(Q_EX), "elderwood")
	var moon: Dictionary = gs.localize_quest_for_village(gs.get_quest_def(Q_EX), "moonshadow")
	if eld.get("pool_bias") == moon.get("pool_bias") and eld.get("name") == moon.get("name"):
		_fail("central villages should differ for exterminate")
	else:
		_pass("central exterminate differs: %s vs %s" % [eld.get("name"), moon.get("name")])

	# Per-village independence: accept same catalog id in two villages
	gs.new_game()
	gs.get_tree().root.set_meta("village_town_id", "elderwood")
	if not gs.accept_quest(Q_EX):
		_fail("accept elderwood exterminate")
		_finish()
		return
	gs.active_mission_quest_id = Q_EX
	gs.active_mission_village_id = "elderwood"
	gs.mark_mission_tile_cleared(2)
	var eld_run: Dictionary = gs.get_mission_run(Q_EX, "elderwood")
	if not bool((eld_run.get("tiles", [])[0] as Dictionary).get("cleared", false)):
		_fail("elderwood tile1 should be cleared")
	else:
		_pass("elderwood progress recorded")

	gs.get_tree().root.set_meta("village_town_id", "moonshadow")
	if not gs.accept_quest(Q_EX):
		_fail("moonshadow should accept same catalog id independently")
		_finish()
		return
	_pass("moonshadow accepted independent exterminate")
	var moon_run: Dictionary = gs.get_mission_run(Q_EX, "moonshadow")
	if bool((moon_run.get("tiles", [])[0] as Dictionary).get("cleared", false)):
		_fail("moonshadow should start uncleared")
	else:
		_pass("moonshadow progress independent of elderwood")
	if str(gs.get_active_quest(Q_EX, "moonshadow").get("name", "")) == str(gs.get_active_quest(Q_EX, "elderwood").get("name", "")):
		_fail("exterminate display names should differ by village")
	else:
		_pass("independent localized names")
	if gs.count_village_quests("elderwood", true) < 1 or gs.count_village_quests("moonshadow", true) < 1:
		_fail("each village should count its own active quests")
	else:
		_pass("village quest counts independent")
	if int(gs.count_other_village_quests("moonshadow")) < 1:
		_fail("other-village count should see elderwood progress")
	else:
		_pass("other-village count works")
	# Board isolation: moonshadow must not see elderwood instance as local
	var leak: Dictionary = gs.get_active_quest(Q_EX, "moonshadow")
	if str(leak.get("village_id", "")) == "elderwood":
		_fail("moonshadow get_active_quest leaked elderwood instance")
	elif str(leak.get("village_id", "")) != "moonshadow":
		_fail("moonshadow active quest missing")
	else:
		_pass("get_active_quest isolated by village map")
	if typeof(gs.village_quests) != TYPE_DICTIONARY or not gs.village_quests.has("elderwood") or not gs.village_quests.has("moonshadow"):
		_fail("village_quests map missing keys")
	else:
		_pass("village_quests map has both towns")

	# Full clear flow (elderwood)
	gs.new_game()
	gs.get_tree().root.set_meta("village_town_id", "elderwood")
	gs.accept_quest(Q_EX)
	gs.active_mission_quest_id = Q_EX
	gs.active_mission_village_id = "elderwood"
	if gs.mission_can_advance():
		_fail("should not advance before clear")
	else:
		_pass("advance blocked before clear")
	for i in range(1, 7):
		gs.active_mission_quest_id = Q_EX
		gs.active_mission_village_id = "elderwood"
		var info: Dictionary = gs.mark_mission_tile_cleared(2)
		if not bool(info.get("ok", false)):
			_fail("mark clear tile %d" % i)
			_finish()
			return
		if not gs.advance_mission_tile():
			_fail("advance after tile %d" % i)
			_finish()
			return
	_pass("advanced through tiles 1→7")
	run = gs.get_mission_run(Q_EX, "elderwood")
	if int(run.get("current_tile", 0)) != 7:
		_fail("expected current_tile 7")
	else:
		_pass("on tile 7")
	if int(run.get("score", 0)) <= 0:
		_fail("combat_score should accumulate")
	else:
		_pass("score accumulated: %d" % int(run.get("score", 0)))

	gs.active_mission_quest_id = Q_EX
	gs.active_mission_village_id = "elderwood"
	gs.mark_mission_tile_cleared(2)
	var gold_before: int = int(gs.gold)
	var done: Dictionary = gs.complete_mission_if_ready()
	if not bool(done.get("ok", false)):
		_fail("complete_mission_if_ready: %s" % str(done))
	else:
		_pass("mission completed")
	if int(gs.gold) <= gold_before:
		_fail("gold reward not applied")
	else:
		_pass("gold reward +%d" % (int(gs.gold) - gold_before))
	if int(done.get("clear_count", 0)) != 1:
		_fail("clear_count should be 1 after first clear")
	else:
		_pass("clear_count=1 after first clear")
	if not bool(done.get("can_replay", false)):
		_fail("should allow replay after first clear")
	else:
		_pass("can_replay after first clear")
	var after_run: Dictionary = gs.get_mission_run(Q_EX, "elderwood")
	if int(after_run.get("current_tile", 0)) != 1 or bool(after_run.get("completed", false)):
		_fail("completed mission map should reset to tile 1")
	else:
		_pass("map reset after complete")
	if int(after_run.get("enemy_level", 0)) != lv1 + 1:
		_fail("replay map should be base+1 level (%d vs %d)" % [int(after_run.get("enemy_level", 0)), lv1 + 1])
	else:
		_pass("replay enemy_level = base+1 (%d)" % int(after_run.get("enemy_level", 0)))
	if str(gs.get_active_quest(Q_EX, "elderwood").get("status", "")) != "completed":
		_fail("quest status should be completed after clear")
	else:
		_pass("status completed after clear")
	if not gs.restart_mission(Q_EX, "elderwood"):
		_fail("restart_mission should succeed")
		_finish()
		return
	_pass("restart_mission ok")
	if str(gs.get_active_quest(Q_EX, "elderwood").get("status", "")) != "active":
		_fail("restart should set status active")
	else:
		_pass("status active after restart")

	# Herb traverse (independent clear counter)
	if not gs.accept_quest(Q_HERB):
		_fail("accept q_herb")
		_finish()
		return
	_pass("accepted q_herb")
	for i in range(1, 8):
		gs.active_mission_quest_id = Q_HERB
		gs.active_mission_village_id = "elderwood"
		gs.mark_mission_tile_cleared(1)
		if i < 7:
			if not gs.advance_mission_tile():
				_fail("herb advance %d" % i)
				_finish()
				return
	gs.active_mission_quest_id = Q_HERB
	gs.active_mission_village_id = "elderwood"
	done = gs.complete_mission_if_ready()
	if not bool(done.get("ok", false)):
		_fail("herb complete failed")
	else:
		_pass("herb traverse complete")

	# Max 5 clears per village for the same mission
	gs.new_game()
	gs.get_tree().root.set_meta("village_town_id", "elderwood")
	gs.accept_quest(Q_EX)
	var base_lv: int = int(gs.get_mission_run(Q_EX, "elderwood").get("enemy_level", 1))
	for n in range(1, 6):
		gs.active_mission_quest_id = Q_EX
		gs.active_mission_village_id = "elderwood"
		var r: Dictionary = gs.get_mission_run(Q_EX, "elderwood")
		r["current_tile"] = 7
		for t in r.get("tiles", []):
			if int(t.get("tile", 0)) == 7:
				t["cleared"] = true
		gs.get_active_quest(Q_EX, "elderwood")["mission_run"] = r
		gs._write_active_quest(gs.get_active_quest(Q_EX, "elderwood"))
		done = gs.complete_mission_if_ready()
		if not bool(done.get("ok", false)):
			_fail("clear #%d failed: %s" % [n, str(done)])
			_finish()
			return
		if int(done.get("clear_count", 0)) != n:
			_fail("clear_count expected %d got %d" % [n, int(done.get("clear_count", 0))])
			_finish()
			return
		if n < 5:
			if not gs.restart_mission(Q_EX, "elderwood"):
				_fail("restart after clear #%d" % n)
				_finish()
				return
			var expect_lv := base_lv + n
			var got_lv := int(gs.get_mission_run(Q_EX, "elderwood").get("enemy_level", 0))
			if got_lv != expect_lv:
				_fail("level after clear #%d expected %d got %d" % [n, expect_lv, got_lv])
				_finish()
				return
	_pass("5 clears with +1 level each replay")
	if gs.restart_mission(Q_EX, "elderwood"):
		_fail("6th restart should be blocked")
	else:
		_pass("6th run blocked at max 5")
	if bool(gs.can_replay_mission(Q_EX, "elderwood")):
		_fail("can_replay should be false at max")
	else:
		_pass("can_replay false at max")

	gs.new_game()
	gs.get_tree().root.set_meta("village_town_id", "elderwood")
	gs.accept_quest(Q_EX)
	var gate: Dictionary = gs.start_mission_combat(Q_EX, "elderwood")
	if not bool(gate.get("ok", false)):
		_fail("start_mission_combat: %s" % str(gate))
	else:
		_pass("start_mission_combat ok")
	gate = gs.start_mission_combat("missing_quest")
	if bool(gate.get("ok", false)):
		_fail("missing quest should fail")
	else:
		_pass("missing quest rejected")

	for key in ["village_band_mult", "score_per_kill_by_band", "enemies_per_tile_by_band", "quest_level_t_by_difficulty", "quest_enemy_bonus_by_difficulty", "village_exterminate"]:
		if typeof(gs.quest_file.get(key, null)) != TYPE_DICTIONARY:
			_fail("missing table " + key)
		else:
			_pass("table " + key)

	_finish()
