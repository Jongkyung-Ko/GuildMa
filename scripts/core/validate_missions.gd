extends SceneTree

## Headless checks for village mission accept, progress, report, repeat scaling, and escort.
## godot4 --headless --path . -s res://scripts/core/validate_missions.gd


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failed := 0
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		gs = load("res://scripts/core/game_state.gd").new()
		root.add_child(gs)
		gs._ready()
	gs.new_game()

	if gs.mission_scaled_count(8, 0) != 8 or gs.mission_scaled_count(8, 1) != 9:
		_fail("scaled kill count"); failed += 1
	else:
		_pass("scaled kill count 8 → 9")
	if gs.mission_gold(300, 1) != 330 or gs.mission_gold(300, 3) != 390:
		_fail("gold scale"); failed += 1
	else:
		_pass("gold scale")
	# round(4 * 1.1) = 4, round(4 * 1.2) = 5. Reputation never drops.
	if gs.mission_reputation(4, 0) != 4 or gs.mission_reputation(4, 1) != 4 or gs.mission_reputation(4, 2) != 5:
		_fail("reputation scale got %d %d %d" % [gs.mission_reputation(4, 0), gs.mission_reputation(4, 1), gs.mission_reputation(4, 2)])
		failed += 1
	else:
		_pass("reputation scale")

	gs.notify_mission_kill("beginner_forest", "forest_goblin")
	if not gs._mission_active_entry("frostheim", "kill").is_empty():
		_fail("kill counted before accept"); failed += 1
	else:
		_pass("kill before accept ignored")

	if not gs.accept_mission("frostheim", "kill"):
		_fail("accept kill"); failed += 1
	if gs.accept_mission("frostheim", "kill"):
		_fail("duplicate accept"); failed += 1
	else:
		_pass("accept once")

	gs.notify_mission_kill("blue_meadow", "forest_goblin")
	if int(gs._mission_active_entry("frostheim", "kill").get("progress", 0)) != 0:
		_fail("other hunt counted"); failed += 1
	else:
		_pass("other hunt ignored")

	for _i in range(7):
		gs.notify_mission_kill("beginner_forest", "forest_goblin")
	if str(gs._mission_active_entry("frostheim", "kill").get("status", "")) == "ready":
		_fail("ready early"); failed += 1
	gs.notify_mission_kill("beginner_forest", "elite_forest_goblin")
	var kill_entry: Dictionary = gs._mission_active_entry("frostheim", "kill")
	if str(kill_entry.get("status", "")) != "ready" or int(kill_entry.get("progress", 0)) != 8:
		_fail("elite kill did not finish"); failed += 1
	else:
		_pass("elite counts and ready at 8")

	var gold_before: int = gs.gold
	var rep_before: int = gs.reputation
	if not gs.report_mission("frostheim", "kill"):
		_fail("report"); failed += 1
	else:
		_pass("report paid")
	if gs.gold != gold_before + 300 or gs.reputation != rep_before + 4:
		_fail("reward %d G rep %d" % [gs.gold - gold_before, gs.reputation - rep_before]); failed += 1
	if gs.mission_clear_count("frostheim", "kill") != 1:
		_fail("clear count"); failed += 1
	else:
		_pass("clear count 1")
	var next: Dictionary = {}
	for row in gs.mission_rows("frostheim"):
		if str(row.get("type", "")) == "kill":
			next = row
	if int(next.get("need", 0)) != 9 or str(next.get("action", "")) != "accept":
		_fail("next cycle row %s" % str(next)); failed += 1
	else:
		_pass("next kill requires 9 and is offered")

	if not gs.accept_mission("frostheim", "gather"):
		_fail("accept gather"); failed += 1
	gs.add_item("leather_scrap", 4)
	if str(gs._mission_active_entry("frostheim", "gather").get("status", "")) == "ready":
		_fail("shop item counted as gather"); failed += 1
	else:
		_pass("inventory add outside hunt ignored")
	gs.notify_mission_gather("beginner_forest", "leather_scrap", 4)
	if str(gs._mission_active_entry("frostheim", "gather").get("status", "")) != "ready":
		_fail("gather not ready"); failed += 1
	gs.remove_item("leather_scrap", 4)
	if gs.report_mission("frostheim", "gather"):
		_fail("report without materials"); failed += 1
	elif str(gs._mission_active_entry("frostheim", "gather").get("status", "")) != "ready":
		_fail("gather left ready"); failed += 1
	else:
		_pass("gather report blocked without items")
	gs.add_item("leather_scrap", 4)
	if not gs.report_mission("frostheim", "gather"):
		_fail("gather report"); failed += 1
	elif gs.inventory_qty("leather_scrap") != 0:
		_fail("materials not consumed"); failed += 1
	else:
		_pass("gather consumes materials")

	if not gs.accept_mission("elderwood", "escort"):
		_fail("accept escort"); failed += 1
	if str(gs._mission_active_entry("elderwood", "escort").get("status", "")) != "escort_ready":
		_fail("escort button state"); failed += 1
	if not gs.begin_escort("elderwood"):
		_fail("begin escort"); failed += 1
	var ids: Array = gs.escort_spawn_ids("elderwood")
	if ids.size() != 3:
		_fail("escort cell 1 count %d" % ids.size()); failed += 1
	for _step in range(4):
		gs.advance_escort_cell()
	var late: Array = gs.escort_spawn_ids("elderwood")
	if gs.escort_cell() != 5 or late.is_empty() or not str(late[0]).begins_with("elite_"):
		_fail("escort cell 5 spawn %s cell %d" % [str(late), gs.escort_cell()]); failed += 1
	else:
		_pass("escort cell 5 leads with elite")
	gs.fail_escort()
	var esc: Dictionary = gs._mission_active_entry("elderwood", "escort")
	if int(esc.get("escort_cell", -1)) != 0 or str(esc.get("status", "")) != "escort_ready":
		_fail("escort fail state"); failed += 1
	elif gs.mission_clear_count("elderwood", "escort") != 0:
		_fail("fail increased clears"); failed += 1
	else:
		_pass("escort fail keeps start")
	gs.begin_escort("elderwood")
	while gs.escort_cell() < 7:
		gs.advance_escort_cell()
	var rep2: int = gs.reputation
	var gold2: int = gs.gold
	if not gs.finish_escort_success("elderwood"):
		_fail("escort finish"); failed += 1
	elif gs.gold != gold2 + 1920 or gs.reputation != rep2 + 24:
		_fail("escort reward"); failed += 1
	elif not gs._mission_active_entry("elderwood", "escort").is_empty():
		_fail("escort still active"); failed += 1
	elif gs.mission_clear_count("elderwood", "escort") != 1:
		_fail("escort clear"); failed += 1
	else:
		_pass("escort success pays once and reoffers")

	gs.save_game()
	gs.mission_active = []
	gs.mission_clears = {}
	if not gs.load_game():
		_fail("load"); failed += 1
	elif gs.mission_clear_count("frostheim", "kill") != 1 or gs.mission_clear_count("elderwood", "escort") != 1:
		_fail("loaded clears"); failed += 1
	else:
		_pass("save keeps clears")

	if gs.get_item("ore_copper").is_empty() or gs.get_item("crystal_nature").is_empty() or gs.get_item("special_memory_shard").is_empty():
		_fail("gather items missing from catalog"); failed += 1
	else:
		_pass("gather items registered")

	print("=== MISSIONS: ", "PASS" if failed == 0 else "FAIL", " ===")
	quit(0 if failed == 0 else 1)


func _pass(msg: String) -> void:
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
