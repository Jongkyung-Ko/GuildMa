extends SceneTree

## Lord-death siege loss leaves HP 0 until the infirmary heals.
## godot4 --headless --path . -s res://scripts/core/validate_siege_recovery.gd

const BattleScript := preload("res://scripts/ui/siege_battle.gd")

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("OK: ", msg)


func _run() -> void:
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.call("new_game")

	var lord: Dictionary = gs.call("get_member_by_id", "m_lord")
	var tank: Dictionary = gs.call("get_member_by_id", "m_tank")
	var dps: Dictionary = gs.call("get_member_by_id", "m_dps")
	if lord.is_empty() or tank.is_empty() or dps.is_empty():
		_fail("starting members missing")
		_finish()
		return
	if int(lord.get("hp", 0)) <= 0 or int(tank.get("hp", 0)) <= 0:
		_fail("new game should start members above HP 0")
	else:
		_pass("new game members start with HP")

	var healthy: Array = gs.call("hospital_patients")
	if not healthy.is_empty():
		_fail("healthy guild should have an empty hospital list")
	else:
		_pass("hospital list empty while everyone is healthy")

	gs.call("set_injured_for_test", "m_dps", true)
	var injured_only: Array = gs.call("hospital_patients")
	if injured_only.size() != 1 or str(injured_only[0].get("id", "")) != "m_dps":
		_fail("injured member missing from hospital list")
	else:
		_pass("injured member appears in hospital list")
	if not bool(gs.call("heal_member", "m_dps")):
		_fail("hospital could not heal an injured member")
	elif bool(gs.call("member_needs_hospital", gs.call("get_member_by_id", "m_dps"))):
		_fail("healed injured member still needs the hospital")
	else:
		_pass("injured member recovers at the hospital")

	var battle = BattleScript.new()
	battle.setup()
	battle.mark_incapacitated("m_tank", {"name": "가렌", "job": "tank", "level": 1, "max_hp": 120})
	battle.mark_lord_defeated()
	var wrote := int(battle.commit_lord_defeat_injuries())
	if wrote < 2:
		_fail("lord-death loss did not knock out lord and fallen member (%d)" % wrote)
	else:
		_pass("lord-death loss writes knockouts")
	lord = gs.call("get_member_by_id", "m_lord")
	tank = gs.call("get_member_by_id", "m_tank")
	dps = gs.call("get_member_by_id", "m_dps")
	if int(lord.get("hp", -1)) != 0 or not bool(lord.get("injured", false)):
		_fail("lord HP was not left at 0")
	else:
		_pass("lord HP 0 after lord-death loss")
	if int(tank.get("hp", -1)) != 0 or not bool(tank.get("injured", false)):
		_fail("fallen member HP was not left at 0")
	else:
		_pass("fallen member HP 0 after lord-death loss")
	if int(dps.get("hp", 0)) <= 0 or bool(dps.get("injured", false)):
		_fail("healthy member was knocked out by the lord-death loss")
	else:
		_pass("healthy member keeps HP")

	var patients: Array = gs.call("hospital_patients")
	var ids: Dictionary = {}
	for p in patients:
		ids[str(p.get("id", ""))] = true
	if not ids.has("m_lord") or not ids.has("m_tank") or ids.has("m_dps"):
		_fail("hospital list is not limited to HP 0 or injured members")
	else:
		_pass("hospital lists only HP 0 or injured members")

	var next = BattleScript.new()
	next.setup()
	var blocked := str(next.deploy("서문", "m_tank"))
	if blocked.find("회복") < 0:
		_fail("knocked-out member could deploy: %s" % blocked)
	else:
		_pass("knocked-out member cannot deploy")
	if str(next.deploy("서문", "m_dps")) != "":
		_fail("healthy member could not deploy")
	else:
		_pass("healthy member can still deploy")
	if not bool(battle.lord_needs_recovery()):
		_fail("lord at HP 0 can still start a siege")
	else:
		_pass("lord at HP 0 cannot start a siege")

	if int(battle.commit_lord_defeat_injuries()) != 0:
		_fail("knockouts were written twice")
	else:
		_pass("knockouts commit once")

	if not bool(gs.call("heal_member", "m_lord")) or not bool(gs.call("heal_member", "m_tank")):
		_fail("hospital heal failed")
	else:
		lord = gs.call("get_member_by_id", "m_lord")
		tank = gs.call("get_member_by_id", "m_tank")
		if int(lord.get("hp", 0)) <= 0 or bool(lord.get("injured", false)):
			_fail("lord was not restored")
		elif int(tank.get("hp", 0)) <= 0 or bool(tank.get("injured", false)):
			_fail("member was not restored")
		else:
			_pass("hospital restores HP and clears injury")

	var again = BattleScript.new()
	again.setup()
	if str(again.deploy("서문", "m_tank")) != "":
		_fail("recovered member still cannot deploy")
	else:
		_pass("recovered member can deploy")
	if bool(again.lord_needs_recovery()):
		_fail("recovered lord still blocked from siege")
	else:
		_pass("recovered lord can start a siege")

	## Timeout loss must not zero healthy HP.
	gs.call("new_game")
	var timeout = BattleScript.new()
	timeout.setup()
	timeout.started = true
	timeout.elapsed_sec = 600.0
	timeout.tick(0.1)
	if str(timeout.outcome) != "lose":
		_fail("timeout did not lose the siege")
	else:
		timeout.commit_lord_defeat_injuries()
		var after: Dictionary = gs.call("get_member_by_id", "m_lord")
		if int(after.get("hp", 0)) <= 0 or bool(after.get("injured", false)):
			_fail("timeout loss zeroed lord HP")
		else:
			_pass("timeout loss leaves HP alone")

	_finish()


func _finish() -> void:
	if _failed > 0:
		printerr("validate_siege_recovery failed: %d" % _failed)
		quit(1)
	else:
		print("validate_siege_recovery passed")
		quit(0)
