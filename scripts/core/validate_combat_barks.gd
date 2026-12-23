extends SceneTree

## Functional check for combat speech-bubble exchanges.
## godot4 --headless --path . -s res://scripts/core/validate_combat_barks.gd

var _failed := 0
var _passed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== validate_combat_barks ===")
	await process_frame
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		_finish()
		return
	gs.call("new_game")

	var data := _read_json("res://data/combat/combat_barks.json")
	if data.is_empty():
		_fail("combat_barks.json missing")
		_finish()
		return
	_pass("bark data loaded")
	if absf(float(data.get("duration_sec", 0.0)) - 3.0) > 0.01:
		_fail("duration_sec should be 3")
	else:
		_pass("duration is 3 seconds")
	var sets: Dictionary = data.get("sets", {})
	var expected := {
		"encounter_start": 20,
		"low_hp": 27,
		"near_death": 18,
		"enemy_killed": 20,
		"victory": 15,
		"pressure": 6,
		"defeat": 6,
	}
	var total := 0
	for key in expected.keys():
		var rows: Array = sets.get(key, [])
		total += rows.size()
		if rows.size() != int(expected[key]):
			_fail("set %s should have %d exchanges, got %d" % [key, int(expected[key]), rows.size()])
		else:
			_pass("set %s has %d exchanges" % [key, rows.size()])
	if total != 112:
		_fail("expected 112 exchanges including the original 12, got %d" % total)
	else:
		_pass("112 call-and-response exchanges loaded")
	var shouts: Dictionary = data.get("skill_shouts", {})
	var skill_ids := [
		"SK_LRD_001", "SK_LRD_002", "SK_LRD_003",
		"SK_TNK_001", "SK_TNK_002", "SK_TNK_003",
		"SK_DPS_001", "SK_DPS_002", "SK_DPS_003",
		"SK_HLR_001", "SK_HLR_002", "SK_HLR_003",
		"SK_MAG_001", "SK_MAG_002", "SK_MAG_003",
	]
	var shout_lines: Dictionary = {}
	var shouts_ok := true
	var skill_names := {
		"SK_LRD_001": "지휘", "SK_LRD_002": "수비", "SK_LRD_003": "돌격",
		"SK_TNK_001": "방패 막기", "SK_TNK_002": "도발", "SK_TNK_003": "견고함",
		"SK_DPS_001": "연속 베기", "SK_DPS_002": "급습", "SK_DPS_003": "일섬",
		"SK_HLR_001": "치유", "SK_HLR_002": "축복", "SK_HLR_003": "보호막",
		"SK_MAG_001": "마력탄", "SK_MAG_002": "화염구", "SK_MAG_003": "냉기탄",
	}
	for sid in skill_ids:
		var rows: Array = shouts.get(sid, [])
		var skill_name := str(skill_names.get(sid, ""))
		if rows.size() < 2:
			_fail("skill %s needs at least 2 shouts, got %d" % [sid, rows.size()])
			shouts_ok = false
		for line in rows:
			var text := str(line)
			shout_lines[text] = true
			if skill_name == "" or not text.contains(skill_name):
				_fail("skill %s shout must include its name, got %s" % [sid, text])
				shouts_ok = false
	if shouts_ok:
		_pass("every core skill shout includes the skill name")
	var dps_low: PackedStringArray = PackedStringArray()
	for raw in sets.get("low_hp", []):
		if typeof(raw) == TYPE_DICTIONARY and str(raw.get("open_job", "")) == "dps":
			dps_low.append(str(raw.get("open", "")))

	var combat: Node = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(combat)
	await process_frame
	await process_frame
	await process_frame

	var director: Node = combat.call("get_bark_director")
	if director == null:
		_fail("bark director missing")
		_finish()
		return
	_pass("director attached")

	# Hold the fight still so bubbles stay readable.
	combat.phase = combat.Phase.PAUSED
	for a in combat.call("get_allies"):
		a.set_physics_process(false)
	for e in combat.call("get_enemies"):
		e.set_physics_process(false)

	if not bool(director.call("force_situation", "encounter_start")):
		_fail("could not start encounter exchange")
		_finish()
		return
	director.call("tick", 0.05, false)
	await process_frame
	if int(director.call("active_bubble_count")) != 1:
		_fail("open line should show one bubble, got %d" % int(director.call("active_bubble_count")))
	else:
		_pass("open line shows one bubble")

	director.call("tick", 1.0, false)
	await process_frame
	var both := int(director.call("active_bubble_count"))
	if both < 2:
		_fail("reply should make two bubbles, got %d lines=%s" % [both, str(director.call("active_lines"))])
	else:
		_pass("reply shows a second bubble")

	director.call("tick", 3.2, false)
	await process_frame
	await process_frame
	director.call("tick", 0.0, false)
	if int(director.call("active_bubble_count")) != 0:
		_fail("bubbles should expire after 3 seconds, still %d" % int(director.call("active_bubble_count")))
	else:
		_pass("bubbles expire after 3 seconds")

	var dps: Node = null
	for a in combat.call("get_allies"):
		if str(a.job) == "dps":
			dps = a
			break
	if dps == null:
		_fail("dps missing")
	else:
		dps.hp = dps.hp_max * 0.2
		if not bool(director.call("force_situation", "low_hp", dps)):
			_fail("low_hp exchange failed")
		else:
			director.call("tick", 0.05, false)
			await process_frame
			var lines: PackedStringArray = director.call("active_lines")
			if lines.is_empty() or not dps_low.has(str(lines[0])):
				_fail("low_hp open line missing, got %s" % str(lines))
			else:
				_pass("low_hp open line spoken by wounded ally")

	director.call("clear_all")
	director.call("begin_encounter")
	var wounded := 0
	for a in combat.call("get_allies"):
		if wounded >= 2:
			break
		a.hp = a.hp_max * 0.4
		wounded += 1
	director.call("tick", 0.05, false)
	await process_frame
	var pressure_lines: PackedStringArray = director.call("active_lines")
	if pressure_lines.is_empty():
		_fail("two wounded allies should start a pressure exchange")
	else:
		_pass("pressure triggers when two allies are wounded")

	director.call("clear_all")
	if not bool(director.call("force_situation", "pressure")):
		_fail("pressure exchange failed")
	else:
		director.call("tick", 0.05, false)
		await process_frame
		if int(director.call("active_bubble_count")) < 1:
			_fail("pressure open line missing")
		else:
			_pass("pressure exchange starts")

	director.call("clear_all")
	if not bool(director.call("force_situation", "defeat")):
		_fail("defeat exchange failed")
	else:
		director.call("tick", 1.0, false)
		await process_frame
		if int(director.call("active_bubble_count")) < 2:
			_fail("defeat reply missing, got %s" % str(director.call("active_lines")))
		else:
			_pass("defeat exchange shows call and reply")

	director.call("clear_all")
	director.call("begin_encounter")
	director.call("notify_defeat")
	director.call("tick", 1.0, false)
	await process_frame
	if int(director.call("active_bubble_count")) < 2:
		_fail("notify_defeat should start a living-party exchange, got %s" % str(director.call("active_lines")))
	else:
		_pass("retreat defeat speaks while the party is alive")

	director.call("clear_all")
	director.call("begin_encounter")
	for a in combat.call("get_allies"):
		a.hp = a.hp_max
	var mage: Node = null
	var tank: Node = null
	for a in combat.call("get_allies"):
		if str(a.job) == "mage":
			mage = a
		elif str(a.job) == "tank":
			tank = a
	var foe: Node = null
	for e in combat.call("get_enemies"):
		if e != null and is_instance_valid(e) and not bool(e.is_dead):
			foe = e
			break
	if mage == null or foe == null:
		_fail("mage or enemy missing for skill shout")
	else:
		mage.mp = mage.mp_max
		mage.clear_skill_cooldowns()
		mage.global_position = foe.global_position + Vector2(-40, 0)
		if not bool(mage.call("cast_skill_now", "SK_MAG_001", foe)):
			_fail("mage could not cast bolt for shout")
		else:
			director.call("tick", 0.05, false)
			await process_frame
			var shout_now: PackedStringArray = director.call("active_lines")
			if shout_now.size() != 1 or not shout_lines.has(str(shout_now[0])):
				_fail("skill cast should shout one line, got %s" % str(shout_now))
			else:
				_pass("skill cast shouts one line from the caster")
			if bool(director.call("notify_skill_used", mage, "SK_MAG_002")):
				_fail("same caster should stay quiet during shout cooldown")
			else:
				_pass("skill shout respects caster cooldown")

	director.call("clear_all")
	director.call("begin_encounter")
	if tank != null and bool(director.call("force_situation", "low_hp", tank)):
		director.call("tick", 0.05, false)
		await process_frame
		var before: PackedStringArray = director.call("active_lines")
		if mage != null:
			director.call("notify_skill_used", mage, "SK_MAG_001")
		var after: PackedStringArray = director.call("active_lines")
		if before.is_empty() or str(after) != str(before):
			_fail("urgent talk should block a skill shout, before=%s after=%s" % [str(before), str(after)])
		else:
			_pass("urgent talk blocks skill shouts")
	else:
		_fail("could not start low_hp talk before skill shout block")

	director.call("clear_all")
	director.call("begin_encounter")
	if mage != null and bool(director.call("force_skill_shout", mage, "SK_MAG_002")):
		if not bool(director.call("force_situation", "low_hp", tank)):
			_fail("low_hp should interrupt a skill shout")
		else:
			director.call("tick", 0.05, false)
			await process_frame
			var interrupted: PackedStringArray = director.call("active_lines")
			if interrupted.is_empty() or shout_lines.has(str(interrupted[0])):
				_fail("skill shout should yield to low_hp, got %s" % str(interrupted))
			else:
				_pass("low_hp talk replaces a skill shout")
	else:
		_fail("could not force a skill shout")

	_finish()


func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


func _pass(msg: String) -> void:
	_passed += 1
	print("PASS ", msg)


func _fail(msg: String) -> void:
	_failed += 1
	printerr("FAIL ", msg)


func _finish() -> void:
	print("=== result passed=%d failed=%d ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
