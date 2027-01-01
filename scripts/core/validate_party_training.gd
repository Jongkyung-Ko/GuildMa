extends SceneTree

## Party training hall: pay, wait, gain EXP up to the village cap, and keep individual training closed.
## godot4 --headless --path . -s res://scripts/core/validate_party_training.gd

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
	print("=== PARTY TRAINING RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _party_of(gs: Node, member_id: String) -> String:
	for pid in gs.call("list_guild_party_ids"):
		var ids: Array = gs.call("get_guild_party", str(pid))
		if ids.has(member_id):
			return str(pid)
	return ""


func _check(ok: bool, msg: String) -> void:
	if ok:
		_pass(msg)
	else:
		_fail(msg)


func _set_levels(gs: Node, ids: Array, level: int) -> void:
	for id in ids:
		var m: Dictionary = gs.call("get_member_by_id", str(id))
		m["level"] = level
		m["exp"] = 0


func _check_caps(gs: Node) -> void:
	for row in [["elderwood", 11], ["moonshadow", 19], ["mistfall", 32], ["frostheim", 38], ["gravehall", 55], ["abyssgate", 76]]:
		var cap := int(gs.call("training_level_cap", row[0]))
		_check(cap == row[1], "%s training cap Lv.%d (got %d)" % [row[0], row[1], cap])


func _check_capped_parties(gs: Node) -> void:
	gs.call("new_game")
	gs.set("gold", 99999)
	var pids: Array = []
	for p in gs.call("list_guild_party_ids"):
		if str(p) != str(gs.get("expedition_party_id")) and (gs.call("get_guild_party", str(p)) as Array).size() >= 4:
			pids.append(str(p))
	if pids.size() < 2:
		_fail("need two delegated parties")
		return
	var a: Array = gs.call("get_guild_party", pids[0])
	_set_levels(gs, a, 11)
	var gold: int = int(gs.get("gold"))
	_check(not gs.call("start_party_training", pids[0]) and not gs.call("set_party_duty", pids[0], "train", "training")
		and int(gs.get("gold")) == gold, "a party at the cap cannot train and is not charged")
	_check(gs.call("start_party_training", pids[1]), "another party still trains")
	_check(gs.call("training_duration_min") == 480, "training takes 8 hours")

	## The training ground holds one party at a time.
	_set_levels(gs, a, 1)
	gold = int(gs.get("gold"))
	_check(not gs.call("start_party_training", pids[0]) and not gs.call("set_party_duty", pids[0], "train", "training")
		and int(gs.get("gold")) == gold, "a second party waits for the training ground and is not charged")
	gs.call("advance_game_minutes", 480)
	_check(gs.call("party_in_training") == "", "the training ground is free again")
	_set_levels(gs, a, 11)

	## One member below the cap: the party trains, only that member gains, and stops at the cap.
	var low: Dictionary = gs.call("get_member_by_id", str(a[0]))
	low["level"] = 10
	low["exp"] = 200
	_check(gs.call("set_party_duty", pids[0], "train", "training") and gs.call("set_party_duty_repeat", pids[0], true), "a mixed party still trains")
	gs.call("advance_game_minutes", int(gs.call("training_duration_min")))
	var done := int(low.get("level", 0)) == 11 and int(low.get("exp", -1)) == 0
	for id in a.slice(1):
		var m: Dictionary = gs.call("get_member_by_id", str(id))
		done = done and int(m.get("level", 0)) == 11 and int(m.get("exp", -1)) == 0
	_check(done, "training stops exactly at the cap and capped members gain nothing")
	var party: Dictionary = gs.call("_party_by_id", pids[0])
	_check(not bool(party.get("duty_repeat", true)) and str(party.get("duty_status", "")) == "done", "repeat ends once everyone is at the cap")

	gs.call("distribute_party_duties_evenly")
	_check(str(party.get("duty", "")) in ["hunt", "mission", "dungeon"] and str(party.get("duty_status", "")) == "running",
		"even sharing gives a capped party another duty")
	_check_even_sharing(gs)


## The weakest party gets the training ground. Parties at the cap never do.
func _check_even_sharing(gs: Node) -> void:
	for case in [[[9, 4, 7], 1], [[11, 12, 10], 2], [[11, 12, 13], -1]]:
		gs.call("new_game")
		gs.set("gold", 99999)
		var pool: Array = []
		for i in 30:
			var copy: Dictionary = (gs.call("get_member_by_id", "m_tank") as Dictionary).duplicate(true)
			copy["id"] = "x%d" % i
			pool.append(copy)
		gs.get("members").append_array(pool)
		gs.call("auto_form_all_parties", false)
		var pids: Array = []
		for p in gs.call("list_guild_party_ids"):
			if str(p) == str(gs.get("expedition_party_id")) or (gs.call("get_guild_party", str(p)) as Array).size() < 4:
				continue
			_set_levels(gs, gs.call("get_guild_party", str(p)), case[0][pids.size()] if pids.size() < 3 else 30)
			pids.append(str(p))
		gs.call("distribute_party_duties_evenly")
		var training: Array = []
		var idle := 0
		for p in pids:
			var party: Dictionary = gs.call("_party_by_id", p)
			if str(party.get("duty", "")) == "train":
				training.append(p)
			idle += int(str(party.get("duty_status", "")) != "running")
		var want: Array = [] if case[1] < 0 else [pids[case[1]]]
		_check(pids.size() >= 3 and training == want and idle == 0, "levels %s: training %s, %d idle" % [case[0], training, idle])


func _run() -> void:
	print("=== PARTY TRAINING VALIDATION ===")
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return

	gs.call("new_game")
	var mid := "m_lord"
	if bool(gs.call("train_member", mid)):
		_fail("individual training was accepted")
	else:
		_pass("individual training is closed")

	var pid := _party_of(gs, mid)
	if pid == "":
		_fail("lord has no party")
		_finish()
		return

	var ids: Array = gs.call("get_guild_party", pid)
	var cost: int = int(gs.call("party_training_cost", pid))
	var expect_cost: int = int(gs.call("training_gold_cost_per_member")) * ids.size()
	if cost != expect_cost or cost != 300 * ids.size() or int(gs.call("party_duty_gold", pid, "train")) != cost or ids.is_empty():
		_fail("party cost %d expected %d for %d members" % [cost, expect_cost, ids.size()])
	else:
		_pass("party training cost is %d G" % cost)

	var gold_before: int = int(gs.get("gold"))
	var levels_before := {}
	for member_id in ids:
		levels_before[str(member_id)] = int(gs.call("get_member_by_id", str(member_id)).get("level", 1))

	if not bool(gs.call("start_party_training", pid)):
		_fail("could not start party training")
		_finish()
		return
	if int(gs.get("gold")) != gold_before - cost:
		_fail("gold %s after start, expected %d" % [str(gs.get("gold")), gold_before - cost])
	else:
		_pass("training charged %d G" % cost)

	if not bool(gs.call("is_party_training", pid)):
		_fail("party not marked training")
	else:
		_pass("party is training")

	var duration: int = int(gs.call("training_duration_min"))
	if int(gs.call("party_training_left_min", pid)) != duration:
		_fail("remaining time at start %s" % str(gs.call("party_training_left_min", pid)))
	elif int(gs.call("party_training_elapsed_min", pid)) != 0:
		_fail("elapsed time at start should be 0")
	else:
		_pass("start shows full remaining time")

	var time_text := str(gs.call("party_training_time_text", pid))
	if time_text.find("소요시간") < 0 or time_text.find("남은시간") < 0:
		_fail("time text missing duration or remaining: %s" % time_text)
	else:
		_pass("time text shows duration and remaining")

	if bool(gs.call("start_party_training", pid)):
		_fail("second start was accepted while training")
	else:
		_pass("cannot start the same party twice")

	if bool(gs.call("set_guild_party", pid, ids)):
		_fail("roster changed while training")
	else:
		_pass("roster locked while training")

	gs.call("advance_game_minutes", 30)
	if int(gs.call("party_training_elapsed_min", pid)) != 30:
		_fail("elapsed after 30 min is %s" % str(gs.call("party_training_elapsed_min", pid)))
	elif int(gs.call("party_training_left_min", pid)) != duration - 30:
		_fail("remaining after 30 min is %s" % str(gs.call("party_training_left_min", pid)))
	else:
		_pass("elapsed and remaining advance with game time")

	for member_id in ids:
		var level_now := int(gs.call("get_member_by_id", str(member_id)).get("level", 1))
		if level_now != int(levels_before[str(member_id)]):
			_fail("%s leveled before training finished" % str(member_id))
	if _failed == 0:
		_pass("levels stay until training finishes")

	gs.call("save_game")
	gs.set("gold", 1)
	if not bool(gs.call("load_game")):
		_fail("could not reload save")
	elif not bool(gs.call("is_party_training", pid)):
		_fail("training did not survive save/load")
	elif int(gs.call("party_training_left_min", pid)) != duration - 30:
		_fail("remaining after load %s" % str(gs.call("party_training_left_min", pid)))
	else:
		_pass("training progress survives save/load")

	gs.call("advance_game_minutes", duration - 30)
	if bool(gs.call("is_party_training", pid)):
		_fail("party still training after duration")
	else:
		_pass("training finished after the duration")

	var trained_all := true
	for member_id in ids:
		var m: Dictionary = gs.call("get_member_by_id", str(member_id))
		var level_before := int(levels_before[str(member_id)])
		var want := int(round(float(gs.call("exp_to_next_level", level_before)) * 0.8))
		if int(m.get("level", 1)) != level_before or int(m.get("exp", 0)) != want:
			trained_all = false
			_fail("%s Lv%s exp %s, expected Lv%d exp %d" % [str(member_id), m.get("level"), m.get("exp"), level_before, want])
	if trained_all:
		_pass("training gives 80% of a level")

	_check_caps(gs)
	_check_capped_parties(gs)

	gs.call("new_game")
	var hurt := "m_tank"
	var hurt_pid := _party_of(gs, hurt)
	gs.call("set_injured_for_test", hurt, true)
	if bool(gs.call("start_party_training", hurt_pid)):
		_fail("injured party started training")
	else:
		_pass("injured party cannot train")

	gs.call("new_game")
	gs.call("set_guild_party", "p1", [])
	if bool(gs.call("start_party_training", "p1")):
		_fail("empty party started training")
	else:
		_pass("empty party cannot train")

	_finish()
