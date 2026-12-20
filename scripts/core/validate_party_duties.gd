extends SceneTree

## Delegated parties: numbered rosters, assigned duties, isolated clears.
## godot4 --headless --path . -s res://scripts/core/validate_party_duties.gd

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
	print("=== PARTY DUTY RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _run() -> void:
	print("=== PARTY DUTY VALIDATION ===")
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.call("new_game")
	var ids: Array = gs.call("list_guild_party_ids")
	if ids.size() < 3:
		_fail("new game should form multiple parties, got %s" % str(ids))
	else:
		_pass("new game formed %d parties" % ids.size())
	var labels_ok := true
	for pid in ids:
		var label := str(gs.call("guild_party_label", str(pid)))
		if label.find("사냥") >= 0 or label.find("훈련") >= 0 or label.find("수비") >= 0:
			labels_ok = false
	if labels_ok:
		_pass("party labels are roster names, not hunt/train/defend kinds")
	else:
		_fail("party label still uses a duty kind")

	var dispatch := ""
	for pid in ids:
		if str(pid) != str(gs.get("expedition_party_id")):
			dispatch = str(pid)
			break
	if dispatch == "":
		_fail("no dispatch party")
		_finish()
		return

	if bool(gs.call("set_party_duty", str(gs.get("expedition_party_id")), "hunt", "beginner_forest", "elderwood")):
		_fail("expedition party accepted a delegated duty")
	else:
		_pass("expedition party rejects delegated duty")

	if not bool(gs.call("accept_quest", "q_exterminate")):
		_fail("could not accept mission")
	else:
		_pass("mission accepted for lord board")
	var clears_before := int(gs.call("mission_clear_count", "q_exterminate", "elderwood"))
	var hunt_bonus_before := int(gs.call("hunt_level_bonus", "beginner_forest"))
	var dungeon_bonus_before := int(gs.call("dungeon_level_bonus", "den_frost_fang"))

	var link: Dictionary = gs.call("get_village_boss_link", "elderwood")
	var hunt_id := str(link.get("hunt_id", "beginner_forest"))
	var dungeon_id := str(link.get("dungeon_id", ""))
	if dungeon_id != "":
		dungeon_bonus_before = int(gs.call("dungeon_level_bonus", dungeon_id))

	if not bool(gs.call("set_party_duty", dispatch, "mission", "q_exterminate", "elderwood")):
		_fail("dispatch mission duty rejected")
	elif not bool(gs.call("start_party_duty", dispatch)):
		_fail("dispatch mission did not start")
	else:
		_pass("dispatch party started mission duty")

	var other := ""
	for pid in ids:
		if str(pid) != str(gs.get("expedition_party_id")) and str(pid) != dispatch:
			other = str(pid)
			break
	if other != "":
		if not bool(gs.call("set_party_duty", other, "hunt", hunt_id, "elderwood")):
			_fail("second dispatch hunt duty rejected")
		elif not bool(gs.call("start_party_duty", other)):
			_fail("second dispatch hunt did not start")
		else:
			_pass("second dispatch party started its own hunt")

	gs.set("duty_force_success", 1)
	var left := 480
	gs.call("advance_game_minutes", left)
	var clears_after := int(gs.call("mission_clear_count", "q_exterminate", "elderwood"))
	var hunt_bonus_after := int(gs.call("hunt_level_bonus", hunt_id))
	if clears_after != clears_before:
		_fail("delegated mission changed lord clear_count %d → %d" % [clears_before, clears_after])
	else:
		_pass("delegated mission left lord clear_count at %d" % clears_after)
	if hunt_bonus_after != hunt_bonus_before:
		_fail("delegated hunt changed lord hunt bonus")
	else:
		_pass("delegated hunt left lord hunt bonus unchanged")
	if dungeon_id != "":
		var dungeon_bonus_after := int(gs.call("dungeon_level_bonus", dungeon_id))
		if dungeon_bonus_after != dungeon_bonus_before:
			_fail("duty run changed dungeon bonus")
		else:
			_pass("dungeon bonus unchanged")

	var rows: Array = gs.call("party_status_rows")
	var saw_dispatch := false
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		if str(row.get("party_id", "")) == dispatch:
			saw_dispatch = true
			if str(row.get("progress", "")) == "":
				_fail("dispatch status missing progress")
	if saw_dispatch:
		_pass("party status rows include dispatch progress")
	else:
		_fail("party status rows missing dispatch party")

	var reports: Array = gs.get("duty_reports")
	if reports.is_empty():
		_fail("no duty report after completion")
	else:
		_pass("duty reports recorded (%d)" % reports.size())
		var hunt_report: Dictionary = {}
		var mission_report: Dictionary = {}
		for report in reports:
			if typeof(report) != TYPE_DICTIONARY:
				continue
			if str(report.get("duty", "")) == "hunt":
				hunt_report = report
			elif str(report.get("duty", "")) == "mission":
				mission_report = report
		if mission_report.is_empty() or hunt_report.is_empty():
			_fail("completed duties missing from reports")
		else:
			var members: Array = mission_report.get("member_results", [])
			if members.is_empty():
				_fail("mission report missing member results")
			else:
				var row: Dictionary = members[0]
				if int(row.get("exp_gained", -1)) < 0 or str(row.get("status", "")) == "":
					_fail("member result missing exp or status")
				else:
					_pass("member result records exp and status")
			if int(mission_report.get("gold", 0)) <= 0 or int(mission_report.get("reputation", -1)) < 0:
				_fail("mission report missing gold or reputation")
			else:
				_pass("mission report records gold and reputation")
			var items: Array = hunt_report.get("items", [])
			if typeof(items) != TYPE_ARRAY or items.is_empty():
				_fail("successful hunt report missing items")
			else:
				_pass("hunt report records items")
			var unread: Array = gs.call("unread_duty_reports")
			if unread.size() < 2:
				_fail("completed reports should stay unread until viewed")
			else:
				_pass("unread duty reports available")

	_finish()
