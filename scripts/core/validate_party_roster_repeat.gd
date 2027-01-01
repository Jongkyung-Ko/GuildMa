extends SceneTree

## Roster growth, hall strip cap, duty repeat, and even distribution.
## godot4 --headless --path . -s res://scripts/core/validate_party_roster_repeat.gd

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
	print("=== PARTY ROSTER REPEAT RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _add_recruits(gs: Node, target: int) -> void:
	gs.set("gold", 999999)
	gs.set("reputation", 999999)
	var n := 0
	while int(gs.get("members").size()) < target:
		n += 1
		var adv := {
			"id": "adv_roster_%d" % n,
			"name": "신입%d" % n,
			"job": ["tank", "dps", "healer", "mage"][n % 4],
			"level": 1,
			"str": 5, "vit": 5, "agi": 5, "int": 5, "wis": 5,
			"skills": [],
			"contract": 0,
			"req_reputation": 0,
			"grade": "C",
		}
		if not bool(gs.call("recruit_adventurer", adv)):
			_fail("recruit failed at %d" % n)
			return


func _run() -> void:
	print("=== PARTY ROSTER REPEAT VALIDATION ===")
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.call("new_game")
	_add_recruits(gs, 30)
	if int(gs.get("members").size()) != 30:
		_fail("roster did not reach 30")
		_finish()
		return
	_pass("roster grew to 30")

	var open_id := str(gs.call("ensure_open_party_slot"))
	if open_id == "":
		open_id = str(gs.call("party_id_with_open_slot"))
	if open_id == "":
		_fail("no open party slot after recruiting to 30")
	else:
		_pass("open party slot %s after roster growth" % open_id)

	var recruit_id := "adv_roster_1"
	var before: Array = gs.call("get_guild_party", open_id)
	var next_ids: Array = before.duplicate()
	next_ids.append(recruit_id)
	if not bool(gs.call("set_guild_party", open_id, next_ids)):
		_fail("could not add recruited member %s to %s" % [recruit_id, open_id])
	elif not (gs.call("get_guild_party", open_id) as Array).has(recruit_id):
		_fail("recruited member missing from %s" % open_id)
	else:
		_pass("recruited member joined %s" % open_id)

	## Fill enough parties that the hall strip must drop the weaker ones.
	if not bool(gs.call("auto_form_all_parties", false)):
		_fail("auto form failed with 30 members")
	var all_ids: Array = gs.call("list_guild_party_ids")
	if all_ids.size() < 5:
		_fail("30 members should form more than 4 parties, got %d" % all_ids.size())
	else:
		_pass("auto form created %d parties" % all_ids.size())
	var hall_ids: Array = gs.call("list_hall_party_ids")
	if hall_ids.size() != 4:
		_fail("hall strip should show 4 parties, got %d" % hall_ids.size())
	else:
		_pass("hall strip capped at 4 parties")
	var hall_cp: Array = []
	for pid in hall_ids:
		var pwr: Dictionary = gs.call("compute_party_combat_power", gs.call("get_guild_party", str(pid)))
		hall_cp.append(int(pwr.get("party_cp", 0)))
	var weakest_shown := 999999
	for cp in hall_cp:
		weakest_shown = mini(weakest_shown, int(cp))
	var hidden_stronger := false
	for pid in all_ids:
		if hall_ids.has(str(pid)):
			continue
		var pwr2: Dictionary = gs.call("compute_party_combat_power", gs.call("get_guild_party", str(pid)))
		if int(pwr2.get("party_cp", 0)) > weakest_shown:
			hidden_stronger = true
	if hidden_stronger:
		_fail("hall strip hid a stronger party")
	else:
		_pass("hall strip kept the top CP parties")

	var dispatch := ""
	for pid in all_ids:
		if str(pid) != str(gs.get("expedition_party_id")):
			var ids: Array = gs.call("get_guild_party", str(pid))
			if ids.size() >= 4:
				dispatch = str(pid)
				break
	if dispatch == "":
		_fail("no dispatch party")
		_finish()
		return

	gs.set("gold", 999999)
	gs.set("duty_force_success", 1)
	if not bool(gs.call("set_party_duty", dispatch, "train", "training")):
		_fail("could not assign train")
	elif not bool(gs.call("set_party_duty_repeat", dispatch, true)):
		_fail("could not enable repeat")
	else:
		var party: Dictionary = {}
		for entry in gs.get("guild_party_list"):
			if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == dispatch:
				party = entry
		if str(party.get("duty_status", "")) != "running" or not bool(party.get("duty_repeat", false)):
			_fail("repeat did not start the train duty")
		else:
			_pass("repeat started train duty")
		gs.call("advance_game_minutes", 240)
		party = {}
		for entry in gs.get("guild_party_list"):
			if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == dispatch:
				party = entry
		if str(party.get("duty_status", "")) != "running" or not bool(party.get("duty_repeat", false)):
			_fail("repeat did not continue after train finished, status=%s" % str(party.get("duty_status", "")))
		else:
			_pass("train repeat continued")

	var victim := str((gs.call("get_guild_party", dispatch) as Array)[0])
	gs.call("set_injured_for_test", victim, true)
	gs.call("advance_game_minutes", 240)
	var stopped: Dictionary = {}
	for entry in gs.get("guild_party_list"):
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == dispatch:
			stopped = entry
	if bool(stopped.get("duty_repeat", false)):
		_fail("repeat continued while a member was injured")
	elif str(stopped.get("duty_status", "")) == "running":
		_fail("injured party started another duty")
	else:
		_pass("repeat stopped for hospital treatment")

	gs.call("set_injured_for_test", victim, false)
	gs.call("new_game")
	_add_recruits(gs, 30)
	gs.call("auto_form_all_parties", false)
	gs.set("gold", 999999)
	gs.set("duty_force_success", 1)
	if not bool(gs.call("accept_quest", "q_exterminate")):
		_fail("could not accept mission for even distribution")
	if not bool(gs.call("distribute_party_duties_evenly")):
		_fail("even distribution failed")
	else:
		var counts := {"train": 0, "hunt": 0, "mission": 0, "dungeon": 0}
		var repeating := 0
		for entry in gs.get("guild_party_list"):
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			if str(entry.get("id", "")) == str(gs.get("expedition_party_id")):
				continue
			var duty := str(entry.get("duty", ""))
			if counts.has(duty):
				counts[duty] = int(counts[duty]) + 1
			if bool(entry.get("duty_repeat", false)) and str(entry.get("duty_status", "")) == "running":
				repeating += 1
		## The training ground holds one party. The other duties share the rest.
		if int(counts["train"]) != 1:
			_fail("parties in training: %d" % int(counts["train"]))
		counts.erase("train")
		var vals: Array = counts.values()
		var lo := 99
		var hi := 0
		for v in vals:
			lo = mini(lo, int(v))
			hi = maxi(hi, int(v))
		if hi - lo > 1:
			_fail("duties not even: %s" % str(counts))
		elif repeating < 4:
			_fail("even distribution did not start repeating parties (%d)" % repeating)
		else:
			_pass("even distribution %s repeating %d" % [str(counts), repeating])
		gs.call("advance_game_minutes", 480)
		var still := 0
		for entry in gs.get("guild_party_list"):
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			if str(entry.get("id", "")) == str(gs.get("expedition_party_id")):
				continue
			if bool(entry.get("duty_repeat", false)) and str(entry.get("duty_status", "")) == "running":
				still += 1
		if still < 4:
			_fail("even distribution stopped repeating (%d)" % still)
		else:
			_pass("even distribution kept repeating after a cycle")

	_finish()
