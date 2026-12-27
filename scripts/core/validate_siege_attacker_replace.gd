extends SceneTree

## Attacker 빈사 replacement: same job first, else highest CP, cap 50.
## godot4 --headless --path . -s res://scripts/core/validate_siege_attacker_replace.gd

const BattleScript := preload("res://scripts/ui/siege_battle.gd")

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _pass(msg: String) -> void:
	passed += 1
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	failed += 1
	print("FAIL: ", msg)


func _expect(ok: bool, msg: String) -> void:
	if ok:
		_pass(msg)
	else:
		_fail(msg)


func _member(id: String, name: String, job: String, level: int) -> Dictionary:
	return {
		"id": id,
		"name": name,
		"job": job,
		"level": level,
	}


func _fresh_battle(extra: Array) -> Object:
	var battle = BattleScript.new()
	battle.setup()
	battle.attackers = {"서문": [], "중문": [], "동문": []}
	battle.incapacitated = {}
	battle.roster = extra.duplicate()
	return battle


func _run() -> void:
	print("=== validate_siege_attacker_replace ===")
	_test_same_job_over_higher_cp()
	_test_cp_fallback_when_no_same_job()
	_test_cap_blocks_replace()
	_test_fallen_stays_incapacitated()
	await _test_replace_button_on_panel()
	print("RESULT %d pass / %d fail" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _test_same_job_over_higher_cp() -> void:
	var battle = _fresh_battle([
		_member("tank_low", "가렌", "tank", 3),
		_member("tank_high", "브람", "tank", 8),
		_member("dps_top", "리사", "dps", 20),
		_member("heal_a", "세이라", "healer", 4),
	])
	_expect(battle.deploy("서문", "tank_low") == "", "deploy tank_low to 서문")
	_expect(battle.force_cap() == 50, "force cap is 50")
	_expect(battle.participant_count() == 1, "one participant after first deploy")
	battle.mark_incapacitated("tank_low", {"name": "가렌", "job": "tank", "gate": "서문", "level": 3})
	battle._remove_attacker("tank_low")
	_expect(battle.is_incapacitated("tank_low"), "tank_low is 빈사")
	_expect(battle.gate_of("tank_low") == "", "빈사 removed from field")
	var pick := str(battle.pick_replacement("tank_low"))
	_expect(pick == "tank_high", "same job beats higher-CP dps (got %s)" % pick)
	var err := str(battle.replace_incapacitated("tank_low"))
	_expect(err == "", "replace succeeds (%s)" % err)
	_expect(battle.gate_of("tank_high") == "서문", "replacement on same gate")
	_expect(battle.is_incapacitated("tank_low"), "fallen stays 빈사")
	_expect(not battle.is_incapacitated("tank_high"), "replacement is not 빈사")
	_expect(battle.participant_count() == 2, "participants = 빈사 + replacement")
	_expect(str(battle.log_line).contains("동직"), "log mentions 동직")
	_expect(not battle.can_replace_incapacitated("tank_low"), "already-replaced 빈사 cannot swap again")
	var again := str(battle.replace_incapacitated("tank_low"))
	_expect(again.contains("이미"), "second replace blocked (%s)" % again)


func _test_cp_fallback_when_no_same_job() -> void:
	var battle = _fresh_battle([
		_member("mage_a", "카이", "mage", 4),
		_member("dps_top", "리사", "dps", 18),
		_member("heal_a", "세이라", "healer", 6),
	])
	_expect(battle.deploy("중문", "mage_a") == "", "deploy mage to 중문")
	battle.mark_incapacitated("mage_a", {"name": "카이", "job": "mage", "gate": "중문", "level": 4})
	battle._remove_attacker("mage_a")
	var pick := str(battle.pick_replacement("mage_a"))
	_expect(pick == "dps_top", "no mage reserve → highest CP (got %s)" % pick)
	var err := str(battle.replace_incapacitated("mage_a"))
	_expect(err == "", "CP fallback replace succeeds (%s)" % err)
	_expect(battle.gate_of("dps_top") == "중문", "fallback on fallen gate")
	_expect(str(battle.log_line).contains("CP순"), "log mentions CP순")


func _test_cap_blocks_replace() -> void:
	var battle = _fresh_battle([
		_member("tank_a", "가렌", "tank", 3),
		_member("tank_b", "브람", "tank", 5),
	])
	_expect(battle.deploy("동문", "tank_a") == "", "deploy tank_a")
	battle.mark_incapacitated("tank_a", {"name": "가렌", "job": "tank", "gate": "동문"})
	battle._remove_attacker("tank_a")
	for i in range(battle.force_cap()):
		if battle.participant_count() >= battle.force_cap():
			break
		battle.incapacitated["pad_%d" % i] = {
			"id": "pad_%d" % i,
			"name": "패딩",
			"job": "dps",
			"state": "빈사",
		}
	_expect(battle.participant_count() >= 50, "padded to 50 participants")
	_expect(battle.pick_replacement("tank_a") == "", "no pick at cap")
	_expect(not battle.can_replace_incapacitated("tank_a"), "can_replace false at cap")
	var err := str(battle.replace_incapacitated("tank_a"))
	_expect(err.contains("50"), "replace error names the 50 cap (got %s)" % err)
	_expect(battle.gate_of("tank_b") == "", "reserve stayed on the bench")
	var fresh_err := str(battle.deploy("동문", "tank_b"))
	_expect(fresh_err.contains("50"), "new deploy also blocked at cap")


func _test_fallen_stays_incapacitated() -> void:
	var battle = _fresh_battle([
		_member("dps_a", "네라", "dps", 3),
		_member("dps_b", "보스", "dps", 4),
	])
	battle.deploy("서문", "dps_a")
	battle.mark_incapacitated("dps_a", {"name": "네라", "job": "dps", "gate": "서문"})
	var redeploy := str(battle.deploy("서문", "dps_a"))
	_expect(redeploy.contains("빈사"), "빈사 cannot redeploy self")
	battle._remove_attacker("dps_a")
	battle.replace_incapacitated("dps_a")
	_expect(battle.is_incapacitated("dps_a"), "still 빈사 after being replaced")
	_expect(str(battle.incapacitated["dps_a"].get("gate", "")) == "서문", "gate stored on 빈사 snapshot")


func _test_replace_button_on_panel() -> void:
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	if packed == null:
		_fail("siege.tscn missing")
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var panels = scene.get("_side_panels")
	if panels == null:
		_fail("side panels missing")
		scene.queue_free()
		return
	panels.members = [
		{
			"source_id": "tank_low",
			"name": "가렌",
			"job": "tank",
			"job_name": "탱커",
			"hp": 0,
			"max_hp": 100,
			"mp": 0,
			"max_mp": 40,
			"level": 3,
			"cp": 120,
			"state": "빈사",
			"can_replace": true,
			"portrait": "",
		},
		{
			"source_id": "dps_a",
			"name": "리사",
			"job": "dps",
			"job_name": "딜러",
			"hp": 80,
			"max_hp": 100,
			"mp": 20,
			"max_mp": 40,
			"level": 4,
			"cp": 200,
			"state": "전투 중",
			"can_replace": false,
			"portrait": "",
		},
	]
	panels._rebuild_members()
	var grid = panels.get("_member_grid")
	_expect(grid != null and grid.get_child_count() == 2, "member grid has two cells")
	if grid == null or grid.get_child_count() < 2:
		scene.queue_free()
		return
	var fallen_cell: Node = grid.get_child(0)
	var live_cell: Node = grid.get_child(1)
	var fallen_btn := fallen_cell.find_child("ReplaceBtn", true, false) as Button
	var live_btn := live_cell.find_child("ReplaceBtn", true, false) as Button
	_expect(fallen_btn != null, "빈사 cell has 교체하기")
	if fallen_btn != null:
		_expect(fallen_btn.text == "교체하기", "button label 교체하기")
		_expect(not fallen_btn.disabled, "button enabled when can_replace")
	_expect(live_btn == null, "living cell has no 교체하기")
	scene.queue_free()
	await process_frame
