extends SceneTree

# Run: godot4 --headless --path . -s res://scripts/core/smoke_test.gd


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ok := true
	print("=== GuildMaster smoke test ===")

	# Prefer autoload if present, otherwise instance.
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		gs = load("res://scripts/core/game_state.gd").new()
		root.add_child(gs)
		gs._ready()

	gs.new_game()
	var in_party := 0
	for m in gs.members:
		if bool(m.get("in_party", false)):
			in_party += 1
	if gs.members.size() != 17 or in_party != 5:
		printerr("FAIL starting roster size ", gs.members.size(), " in_party ", in_party)
		ok = false
	else:
		print("OK starting roster: ", gs.members.size(), " hunt ", in_party)
	var skill_ok := true
	for m in gs.members:
		var skills: Array = m.get("skills", [])
		if skills.size() != 3:
			printerr("FAIL job skills ", m.get("name"), " ", skills)
			skill_ok = false
			ok = false
	if skill_ok:
		print("OK job core skills: 3 each")

	var gold0: int = gs.gold
	if not gs.buy_item("potion_hp_s", 1):
		printerr("FAIL buy potion")
		ok = false
	elif gs.gold != gold0 - 150:
		printerr("FAIL gold deduct")
		ok = false
	else:
		print("OK shop purchase / gold")

	var adv: Dictionary = gs.adventurer_pool[0]
	gs.reputation = maxi(int(gs.reputation), int(adv.get("req_reputation", 0)))
	var before: int = gs.members.size()
	if not gs.recruit_adventurer(adv):
		printerr("FAIL recruit")
		ok = false
	elif gs.members.size() != before + 1:
		printerr("FAIL member add")
		ok = false
	elif gs.recruit_adventurer(adv):
		printerr("FAIL duplicate recruit allowed")
		ok = false
	else:
		print("OK recruit + duplicate block")

	var mid: String = str(gs.members[1].get("id"))
	if gs.train_member(mid):
		printerr("FAIL individual train still allowed")
		ok = false
	var train_pid := ""
	for pid in gs.list_guild_party_ids():
		if gs.get_guild_party(str(pid)).has(mid):
			train_pid = str(pid)
			break
	var trainee: Dictionary = gs.get_member_by_id(mid)
	var level_before: int = int(trainee.get("level", 1))
	var exp_before: int = int(trainee.get("exp", 0))
	if train_pid == "" or not gs.start_party_training(train_pid):
		printerr("FAIL party train start")
		ok = false
	else:
		gs.advance_game_minutes(gs.training_duration_min())
		trainee = gs.get_member_by_id(mid)
		if int(trainee.get("level", 1)) == level_before and int(trainee.get("exp", 0)) <= exp_before:
			printerr("FAIL party train exp")
			ok = false
		else:
			print("OK party training")

	gs.set_injured_for_test(mid, true)
	if not gs.heal_member(mid):
		printerr("FAIL heal")
		ok = false
	else:
		print("OK infirmary heal")

	if not gs.accept_quest("q_exterminate"):
		printerr("FAIL quest")
		ok = false
	elif gs.accept_quest("q_exterminate"):
		printerr("FAIL duplicate quest")
		ok = false
	else:
		print("OK quest accept")

	gs.save_game()
	var gold_saved: int = gs.gold
	gs.gold = 0
	if not gs.load_game():
		printerr("FAIL load")
		ok = false
	elif gs.gold != gold_saved:
		printerr("FAIL save/load gold")
		ok = false
	else:
		print("OK save/load")

	print("=== RESULT: ", "PASS" if ok else "FAIL", " ===")
	quit(0 if ok else 1)
