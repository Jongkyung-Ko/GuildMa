extends SceneTree

## Party training hall: pay, wait, level up, and keep individual training closed.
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
	if cost != expect_cost or ids.is_empty():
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

	var leveled_all := true
	for member_id in ids:
		var level_after := int(gs.call("get_member_by_id", str(member_id)).get("level", 1))
		if level_after != int(levels_before[str(member_id)]) + 1:
			leveled_all = false
			_fail("%s level %d, expected %d" % [str(member_id), level_after, int(levels_before[str(member_id)]) + 1])
	if leveled_all:
		_pass("every party member gained 1 level")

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
