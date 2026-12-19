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
