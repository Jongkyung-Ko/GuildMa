extends SceneTree

## Headless Phase-1 tactics validation: focus fire, stance thresholds, retreat.
## godot4 --headless --path . -s res://scripts/core/validate_combat_tactics.gd

var _failed := 0
var _passed := 0
var gs: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== COMBAT TACTICS VALIDATION ===")
	gs = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.new_game()

	root.set_meta("dungeon_id", "")
	root.set_meta("dungeon_floor", 0)
	root.set_meta("hunt_id", "")
	root.set_meta("combat_hunt_id", "tactics_test")

	var combat: Node = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(combat)
	await process_frame
	await process_frame

	if not combat.has_method("set_party_stance") or not combat.has_method("set_focus_enemy"):
		_fail("CombatManager missing tactics API")
		_finish()
		return
	_pass("tactics API present")

	# Inflate enemy HP so focus can be observed without instant clears.
	for e in combat.get_enemies():
		if e == null:
			continue
		e.hp_max = maxf(float(e.hp_max), 800.0)
		e.hp = e.hp_max
		e.defense = 0.0

	var enemies: Array = combat.get_enemies()
	var living: Array = []
	for e in enemies:
		if e and is_instance_valid(e) and not e.is_dead:
			living.append(e)
	if living.size() < 2:
		_fail("need ≥2 living enemies for focus test (got %d)" % living.size())
		_finish()
		return

	var focus_target = living[0]
	var other = living[1]
	combat.set_focus_enemy(focus_target)
	await process_frame
	if combat.get_focus_enemy() != focus_target:
		_fail("set_focus_enemy did not stick")
	else:
		_pass("focus enemy set")

	# Let AI retarget for a moment.
	var t := 0.0
	while t < 2.5 and str(combat.get_phase_name()) == "fighting":
		await process_frame
		t += 1.0 / 60.0

	var honor := 0
	var checked := 0
	for a in combat.get_allies():
		if a == null or bool(a.is_dead):
			continue
		var job := str(a.job)
		if job == "healer":
			continue
		if not a.has_method("_find_target"):
			continue
		checked += 1
		var tgt = a._find_target()
		if tgt == focus_target:
			honor += 1
		print("FOCUS check %s job=%s target=%s" % [
			a.display_name, job,
			str(tgt.display_name) if tgt else "null",
		])
	if checked == 0:
		_fail("no attack allies to check focus")
	elif honor >= maxi(1, checked - 1):
		_pass("focus honored by %d/%d attack allies" % [honor, checked])
	else:
		_fail("focus poorly honored (%d/%d); other=%s" % [
			honor, checked, str(other.display_name)
		])

	# Stance heal thresholds via healer helper.
	combat.set_party_stance("aggressive")
	await process_frame
	combat.set_party_stance("heal_focus")
	await process_frame
	if str(combat.get_party_stance()) != "heal_focus":
		_fail("heal_focus stance not applied")
	else:
		_pass("heal_focus stance applied")

	var healer = null
	for a in combat.get_allies():
		if a and str(a.job) == "healer":
			healer = a
			break
	if healer != null and healer.has_method("_heal_threshold_for_stance"):
		var thr: float = float(healer._heal_threshold_for_stance())
		if thr >= 0.85:
			_pass("heal_focus threshold=%.2f" % thr)
		else:
			_fail("heal_focus threshold too low (%.2f)" % thr)
	else:
		_pass("healer threshold check skipped (no healer)")

	combat.set_party_stance("defensive")
	await process_frame
	if str(combat.get_party_stance()) == "defensive":
		_pass("defensive stance applied")
	else:
		_fail("defensive stance missing")

	# Retreat should end the fight as defeat via withdrawal (not a wipe).
	combat.set_party_stance("retreat")
	var rt := 0.0
	while rt < 10.0 and str(combat.get_phase_name()) == "fighting":
		await process_frame
		rt += 1.0 / 60.0
	var log_txt := ""
	if combat.has_method("get_log_text"):
		log_txt = str(combat.get_log_text())
	if str(combat.get_phase_name()) == "defeat" and log_txt.find("후퇴 완료") >= 0:
		_pass("retreat completed → defeat (%.2fs)" % rt)
	elif str(combat.get_phase_name()) == "defeat":
		_fail("defeat during retreat but not via withdrawal log (%.2fs) log=%s" % [rt, log_txt])
	else:
		_fail("retreat did not defeat (phase=%s after %.2fs)" % [
			str(combat.get_phase_name()), rt
		])

	if combat.has_method("clear_focus_enemy"):
		combat.clear_focus_enemy()
	_finish()


func _pass(msg: String) -> void:
	_passed += 1
	print("PASS: %s" % msg)


func _fail(msg: String) -> void:
	_failed += 1
	print("FAIL: %s" % msg)


func _finish() -> void:
	print("=== RESULT passed=%d failed=%d ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
