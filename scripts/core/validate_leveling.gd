extends SceneTree

## Level curve, village EXP budgets, catch-up, cap, and mission pools.
## godot4 --headless --path . -s res://scripts/core/validate_leveling.gd

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _pass(msg: String) -> void:
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	_failed += 1
	print("FAIL: ", msg)


func _member(gs: Node, member_id: String) -> Dictionary:
	for m in gs.members:
		if str(m.get("id", "")) == member_id:
			return m
	return {}


func _run() -> void:
	await process_frame
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		print("FAIL: missing GameState")
		quit(1)
		return

	gs.call("new_game")
	if int(gs.call("exp_to_next_level", 1)) != 100:
		_fail("level 1 need %s" % str(gs.call("exp_to_next_level", 1)))
	elif int(gs.call("exp_to_next_level", 12)) != 320:
		_fail("level 12 need %s" % str(gs.call("exp_to_next_level", 12)))
	elif int(gs.call("exp_to_next_level", 99)) != 2060:
		_fail("level 99 need %s" % str(gs.call("exp_to_next_level", 99)))
	elif int(gs.call("exp_to_next_level", 399)) != 8060:
		_fail("level 399 need %s" % str(gs.call("exp_to_next_level", 399)))
	elif int(gs.call("exp_to_next_level", 999)) != 20060:
		_fail("level 999 need %s" % str(gs.call("exp_to_next_level", 999)))
	elif int(gs.call("exp_to_next_level", 1000)) != 0:
		_fail("level 1000 should be capped")
	else:
		_pass("curve 100 + 20*(L-1), cap 1000")

	var lord := _member(gs, "m_lord")
	gs.call("_apply_member_exp", lord, 220)
	if int(lord.get("level", 0)) != 3 or int(lord.get("exp", -1)) != 0:
		_fail("220 EXP from Lv1 should reach Lv3, got Lv%s exp %s" % [lord.get("level"), lord.get("exp")])
	else:
		_pass("village 1 minimum mission budget reaches Lv3")

	gs.call("_apply_member_exp", lord, 480)
	if int(lord.get("level", 0)) != 6 or int(lord.get("exp", -1)) != 0:
		_fail("mission+hunt budget should reach Lv6, got Lv%s exp %s" % [lord.get("level"), lord.get("exp")])
	else:
		_pass("village 1 mission and hunt budget reaches Lv6")

	var row1: Dictionary = gs.call("leveling_village", 1)
	var min_total := 39 * int(row1.get("kill_exp", 0)) + int(row1.get("mission_boss_exp", 0)) + int(row1.get("mission_complete", {}).get("1", 0))
	if min_total != 220:
		_fail("village 1 minimum mission total %d" % min_total)
	else:
		_pass("village 1 minimum mission EXP 220")

	var row9: Dictionary = gs.call("leveling_village", 9)
	if int(row9.get("hunt_kill_exp", 0)) != 6 or int(row9.get("kill_exp", 0)) != 12:
		_fail("village 9 hunt kill should be 6 and mission kill 12")
	else:
		_pass("village 9 hunt kill EXP is lowered")

	gs.call("new_game")
	var herb: Dictionary = gs.call("localize_quest_for_village", gs.call("get_quest_def", "q_herb"), "elderwood")
	var pool: Array = gs.call("_mission_enemy_pool", herb, "elderwood")
	if pool.has("swamp_wolf") or pool.has("slime"):
		_fail("elderwood herb pool left the village hunt: %s" % str(pool))
	elif pool.is_empty():
		_fail("elderwood herb pool empty")
	else:
		_pass("elderwood herb pool stays in the village hunt")

	gs.call("new_game")
	gs.call("begin_combat_exp_context", "mission", 1, false)
	var before := int(_member(gs, "m_lord").get("exp", 0))
	gs.call("grant_party_exp", 4)
	var bench_id := ""
	for m in gs.members:
		if not bool(m.get("in_party", false)):
			bench_id = str(m.get("id", ""))
			break
	var bench := _member(gs, bench_id)
	if int(_member(gs, "m_lord").get("exp", 0)) != before + 4:
		_fail("expedition member did not receive kill EXP")
	elif int(bench.get("exp", 0)) != 0:
		_fail("bench member received combat EXP before catch-up")
	else:
		_pass("combat EXP goes to the expedition party")

	## Raise every roster member except the lagging bench member, then clear.
	for m in gs.members:
		if str(m.get("id", "")) == bench_id:
			continue
		m["level"] = 6
		m["exp"] = 0
	bench["level"] = 1
	bench["exp"] = 0
	gs.call("_grant_catchup_exp", 200, 1)
	if int(bench.get("level", 1)) == 1 and int(bench.get("exp", 0)) == 0:
		_fail("lagging member received no catch-up EXP")
	elif int(bench.get("exp", 0)) != 80 and int(bench.get("level", 1)) == 1:
		_fail("catch-up EXP %s, expected 80" % str(bench.get("exp")))
	else:
		_pass("catch-up pays 40% while 3+ levels behind")

	gs.call("new_game")
	var capped := _member(gs, "m_lord")
	capped["level"] = 12
	capped["exp"] = 0
	var pay: int = int(gs.call("_member_content_exp", capped, 100, 1, false))
	if pay != 20:
		_fail("band-max payout %d, expected 20" % pay)
	else:
		_pass("band max pays 20%")

	var replay_pay: int = int(gs.call("_member_content_exp", _member(gs, "m_tank"), 100, 1, true))
	if replay_pay != 50:
		_fail("replay payout %d, expected 50" % replay_pay)
	else:
		_pass("mission replay pays 50%")

	gs.call("begin_combat_exp_context", "hunt", 1, false)
	gs.active_hunt_id = "beginner_forest"
	gs.hunt_progress["beginner_forest"] = {"run_exp": 0, "exp_paid": 0}
	var granted := 0
	for _i in range(20):
		granted += int(gs.call("_clamp_hunt_run_exp", "beginner_forest", 100))
	var cap := int(round(480.0 * 1.4))
	if granted != cap:
		_fail("hunt expedition EXP %d, cap %d" % [granted, cap])
	else:
		_pass("hunt expedition EXP stops at 140% of the path target")

	var top := _member(gs, "m_lord")
	top["level"] = 999
	top["exp"] = 0
	gs.call("_apply_member_exp", top, 40000)
	if int(top.get("level", 0)) != 1000 or int(top.get("exp", -1)) != 0:
		_fail("level cap failed Lv%s exp %s" % [top.get("level"), top.get("exp")])
	else:
		_pass("level stops at 1000")

	var orc_scout := {}
	var catalog_file := FileAccess.open("res://data/combat/enemies.json", FileAccess.READ)
	var catalog: Variant = JSON.parse_string(catalog_file.get_as_text()) if catalog_file else {}
	if typeof(catalog) == TYPE_DICTIONARY:
		for enemy in catalog.get("enemies", []):
			if str(enemy.get("id", "")) == "orc_forest_goblin":
				orc_scout = enemy
				break
	if absf(float(orc_scout.get("hp", 0)) - 8172.0) > 0.1 or int(orc_scout.get("design_level", 0)) != 306:
		_fail("orc scout catalog HP %s level %s" % [orc_scout.get("hp"), orc_scout.get("design_level")])
	else:
		_pass("orc scout catalog matches design level 306")

	var orc_boss: Dictionary = gs.call("get_boss_def", "orc_fenrir")
	if absf(float(orc_boss.get("hp", 0)) - 160350.0) > 0.1 or int(orc_boss.get("level", 0)) != 311:
		_fail("orc fenrir runtime HP %s level %s" % [orc_boss.get("hp"), orc_boss.get("level")])
	else:
		_pass("orc fenrir runtime stats match design level 311")

	gs.call("new_game")
	gs.call("accept_quest", "q_exterminate")
	gs.active_mission_quest_id = "q_exterminate"
	gs.active_mission_village_id = "elderwood"
	gs.call("begin_combat_exp_context", "mission", 1, false)
	for _k in range(39):
		gs.call("grant_party_exp", int(gs.call("monster_kill_exp", "field_rat_pack")))
	gs.call("grant_party_exp", int(gs.call("content_boss_exp")))
	var aq: Dictionary = gs.call("get_active_quest", "q_exterminate", "elderwood")
	var run: Dictionary = aq.get("mission_run", {})
	for tile in run.get("tiles", []):
		if typeof(tile) == TYPE_DICTIONARY:
			tile["cleared"] = true
	run["current_tile"] = 7
	aq["mission_run"] = run
	gs.call("_write_active_quest", aq)
	var done: Dictionary = gs.call("complete_mission_if_ready")
	var sim_lord := _member(gs, "m_lord")
	if not bool(done.get("ok", false)) or int(done.get("completion_exp", -1)) != 24:
		_fail("minimum mission completion %s" % str(done))
	elif int(sim_lord.get("level", 0)) != 3 or int(sim_lord.get("exp", -1)) != 0:
		_fail("minimum mission left lord at Lv%s exp %s" % [sim_lord.get("level"), sim_lord.get("exp")])
	else:
		_pass("live minimum mission payout reaches Lv3")

	if _failed > 0:
		print("FAILED %d" % _failed)
		quit(1)
	else:
		print("ALL PASSED")
		quit(0)
