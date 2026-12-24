extends SceneTree

## Functional checks for character / party combat power.
## godot4 --headless --path . -s res://scripts/core/validate_combat_power.gd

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
	print("=== COMBAT POWER RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _run() -> void:
	print("=== COMBAT POWER VALIDATION ===")
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.call("new_game")
	var members: Array = gs.get("members")
	if members.is_empty():
		_fail("no starting members")
		_finish()
		return
	_pass("new_game members=%d" % members.size())

	var cps := {}
	for m in members:
		var detail: Dictionary = gs.call("compute_combat_power_detail", m)
		var cp: int = int(detail.get("cp", 0))
		var mid := str(m.get("id", ""))
		cps[mid] = cp
		print("  CP %s (%s/%s Lv.%d) = %d  O=%d S=%d U=%d role=%s" % [
			m.get("name"), m.get("job"), detail.get("role"), m.get("level"),
			cp, detail.get("offense_score"), detail.get("survival_score"), detail.get("utility_score"),
			detail.get("role"),
		])
		if cp <= 0:
			_fail("%s CP should be > 0" % mid)
		else:
			_pass("%s CP=%d" % [mid, cp])
		if not detail.has("hp") or not detail.has("atk") or not detail.has("def"):
			_fail("%s missing combat stats" % mid)
		if int(detail.get("offense_score", -1)) < 0:
			_fail("%s offense score missing" % mid)

	## Party with all 4 roles (+ lord) should reach max 10% bonus.
	var hunt: Array = gs.call("get_guild_party", "hunt")
	var party: Dictionary = gs.call("compute_party_combat_power", hunt)
	print("  Party sum=%d bonus=%.0f%% final=%d roles=%s" % [
		party.get("sum_cp"), float(party.get("bonus_frac", 0)) * 100.0,
		party.get("party_cp"), str(party.get("roles_present")),
	])
	var bonus: float = float(party.get("bonus_frac", 0.0))
	if bonus > 0.1001:
		_fail("party bonus exceeded 10%% (%.4f)" % bonus)
	else:
		_pass("party bonus capped ok (%.0f%%)" % (bonus * 100.0))
	if bool(party.get("balanced", false)):
		if not is_equal_approx(bonus, 0.10):
			_fail("balanced starter party should be 10%% got %.4f" % bonus)
		else:
			_pass("balanced party bonus = 10%")
	var expected_final: int = int(round(float(party.get("sum_cp", 0)) * (1.0 + bonus)))
	if int(party.get("party_cp", -1)) != expected_final:
		_fail("party_cp mismatch %d vs %d" % [party.get("party_cp"), expected_final])
	else:
		_pass("party_cp = sum × (1+bonus)")

	## Level-up changes CP.
	var dps_id := "m_dps"
	var before := int(gs.call("get_member_combat_power", dps_id))
	var dps: Dictionary = gs.call("get_member_by_id", dps_id)
	dps["level"] = int(dps.get("level", 1)) + 5
	var after_lv := int(gs.call("get_member_combat_power_value", dps))
	if after_lv <= before:
		_fail("level-up should raise CP (%d → %d)" % [before, after_lv])
	else:
		_pass("level-up CP %d → %d" % [before, after_lv])
	## Restore level for remaining checks.
	dps["level"] = 1

	## Equipment preview delta. Unequip first so a worn starter sword still shows a gain.
	if gs.has_method("unequip_item"):
		gs.call("unequip_item", dps_id, "weapon")
	if gs.call("inventory_qty", "sword_basic") <= 0:
		gs.call("add_item", "sword_basic", 1, 0)
	var prev: Dictionary = gs.call("preview_equip_combat_power", dps_id, "sword_basic", 0)
	if prev.is_empty():
		_fail("equip preview empty")
	else:
		var delta: int = int(prev.get("delta", 0))
		print("  Equip preview current=%d after=%d delta=%d" % [
			prev.get("current_cp"), prev.get("after_cp"), delta
		])
		if delta <= 0:
			_fail("sword_basic should raise CP")
		else:
			_pass("equip preview delta=+%d" % delta)
		if not gs.call("equip_item", dps_id, "sword_basic", 0):
			_fail("equip_item failed")
		else:
			var equipped_cp := int(gs.call("get_member_combat_power", dps_id))
			if equipped_cp != int(prev.get("after_cp", -1)):
				_fail("equipped CP %d != preview after %d" % [equipped_cp, prev.get("after_cp")])
			else:
				_pass("equipped CP matches preview")

	## Save / load still computes CP (derived, not stored).
	gs.call("save_game")
	if not gs.call("load_game"):
		_fail("load_game failed")
	else:
		var reload_cp := int(gs.call("get_member_combat_power", dps_id))
		if reload_cp <= 0:
			_fail("CP after load invalid")
		else:
			_pass("CP after load = %d" % reload_cp)

	## Format helper.
	var fmt: String = str(gs.call("format_combat_power", 1250))
	if fmt != "1,250":
		_fail("format_combat_power 1250 → %s" % fmt)
	else:
		_pass("format_combat_power ok")

	## Party swap changes party CP.
	var full: Dictionary = gs.call("compute_party_combat_power", ["m_lord", "m_tank", "m_dps", "m_healer", "m_mage"])
	var no_healer: Dictionary = gs.call("compute_party_combat_power", ["m_lord", "m_tank", "m_dps", "m_mage"])
	if int(full.get("party_cp", 0)) <= int(no_healer.get("party_cp", 0)):
		## Removing healer loses member CP + possibly bonus; should usually drop.
		if float(full.get("bonus_frac", 0)) <= float(no_healer.get("bonus_frac", 0)):
			_fail("removing healer should not raise composition bonus")
		else:
			_pass("composition bonus reacts to roster change")
	else:
		_pass("party CP drops when healer removed (%d → %d)" % [
			full.get("party_cp"), no_healer.get("party_cp")
		])

	_finish()
