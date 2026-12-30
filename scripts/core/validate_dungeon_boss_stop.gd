extends SceneTree

## Boss clears in dungeons and the demon-king castle must not auto-start the next fight.
## Run: godot4 --headless --path . --fixed-fps 60 -s res://scripts/core/validate_dungeon_boss_stop.gd

var _ok := true
var gs: Node


func _init() -> void:
	call_deferred("_run")


func _pass(msg: String) -> void:
	print("PASS: ", msg)


func _fail(msg: String) -> void:
	_ok = false
	print("FAIL: ", msg)


func _run() -> void:
	print("=== Dungeon boss-stop validation ===")
	gs = root.get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState missing")
		quit(1)
		return

	await _expect_hold("village mid boss (F3) stays stopped", "den_frost_fang", 3, true, false, 3)
	await _expect_hold("village final (F7) stays stopped", "den_frost_fang", 7, true, false, 7)
	await _expect_hold("volcano mid boss stays stopped", "den_south_volcano", 4, true, false, 4)
	await _expect_hold("volcano final stays stopped", "den_south_volcano", 7, true, false, 7)
	await _expect_hold("debug final does not open the next run", "den_south_volcano", 7, true, true, 7)
	await _expect_advance("normal floor still auto-advances", "den_frost_fang", 1, true, 2)
	await _expect_manual_continue()

	gs.set_auto_move_enabled(false)
	if gs.has_method("set_debug_mode"):
		gs.set_debug_mode(false)
	print("RESULT: ", "PASS" if _ok else "FAIL")
	quit(0 if _ok else 1)


func _expect_hold(tag: String, did: String, floor: int, auto_on: bool, debug_on: bool, expect_floor: int) -> void:
	var combat := await _start_floor(did, floor, auto_on, debug_on)
	await _kill_all(combat)
	await _wait_sec(4.2)
	var phase := str(combat.call("get_phase_name"))
	var now_floor := int(combat.get("dungeon_floor"))
	var alive := _alive(combat)
	if phase != "victory" or now_floor != expect_floor or alive != 0:
		_fail("%s phase=%s floor=%d alive=%d" % [tag, phase, now_floor, alive])
	else:
		_pass(tag)
	var floor_def: Dictionary = gs.get_dungeon_floor_def(did, floor)
	if str(floor_def.get("boss", "")) == "final":
		if not bool(combat.call("dungeon_run_finished")):
			_fail("%s should finish the run" % tag)
		combat.call("travel_dungeon_floor", 1)
		await process_frame
		if str(combat.call("get_phase_name")) != "victory" or _alive(combat) != 0:
			_fail("%s travel after final boss started another fight" % tag)
		else:
			_pass("%s blocks travel into the reset run" % tag)
	combat.queue_free()
	await process_frame
	await process_frame


func _expect_advance(tag: String, did: String, floor: int, auto_on: bool, expect_floor: int) -> void:
	var combat := await _start_floor(did, floor, auto_on, false)
	await _kill_all(combat)
	await _wait_sec(4.2)
	var phase := str(combat.call("get_phase_name"))
	var now_floor := int(combat.get("dungeon_floor"))
	if phase != "fighting" or now_floor != expect_floor or _alive(combat) <= 0:
		_fail("%s phase=%s floor=%d alive=%d" % [tag, phase, now_floor, _alive(combat)])
	else:
		_pass(tag)
	combat.queue_free()
	await process_frame
	await process_frame


func _expect_manual_continue() -> void:
	var combat := await _start_floor("den_south_volcano", 4, true, false)
	await _kill_all(combat)
	await _wait_sec(4.2)
	if str(combat.call("get_phase_name")) != "victory" or int(combat.get("dungeon_floor")) != 4:
		_fail("mid boss hold before manual travel")
		combat.queue_free()
		await process_frame
		return
	combat.call("travel_dungeon_floor", 1)
	await process_frame
	await process_frame
	if str(combat.call("get_phase_name")) != "fighting" or int(combat.get("dungeon_floor")) != 5 or _alive(combat) <= 0:
		_fail("manual travel after mid boss should start floor 5")
	else:
		_pass("manual travel after mid boss starts the next floor")
	combat.queue_free()
	await process_frame
	await process_frame


func _start_floor(did: String, floor: int, auto_on: bool, debug_on: bool) -> Node:
	gs.new_game()
	gs.set_auto_move_enabled(auto_on)
	if gs.has_method("set_debug_mode"):
		gs.set_debug_mode(debug_on)
	gs.castle_owners["abysscal"] = "player"
	for m in gs.members:
		m["level"] = 100
	gs.ensure_dungeon_progress(did)
	if not debug_on:
		for f in range(1, floor):
			gs.mark_dungeon_floor_cleared(did, f)
	gs.dungeon_set_floor(did, floor)
	for k in ["dungeon_id", "dungeon_floor", "combat_hunt_id", "hunt_id", "special_encounter_id"]:
		if root.has_meta(k):
			root.remove_meta(k)
	root.set_meta("dungeon_id", did)
	root.set_meta("dungeon_floor", floor)
	root.set_meta("combat_hunt_id", "dungeon_%s_f%d" % [did, floor])
	var combat: Node = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(combat)
	await process_frame
	await process_frame
	return combat


func _kill_all(combat: Node) -> void:
	for e in combat.call("get_enemies"):
		if e and e.has_method("take_damage"):
			e.take_damage(999999.0, null, {})
	await process_frame
	if combat.has_method("_check_end_conditions"):
		combat.call("_check_end_conditions")
	await process_frame


func _wait_sec(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await process_frame
		t += 1.0 / 60.0


func _alive(combat: Node) -> int:
	var n := 0
	for e in combat.call("get_enemies"):
		if e and is_instance_valid(e) and not bool(e.is_dead):
			n += 1
	return n
