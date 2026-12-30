extends SceneTree

## Headless validation for dungeon vertical progression.
## Run: godot4 --headless --path . -s res://scripts/core/validate_dungeon.gd
## Autoload globals are NOT injected into -s scripts; use /root/GameState etc.

const DID := "shadow_crypt"
const ART := "/opt/cursor/artifacts/dungeon_validation"
const DOCS := "docs/reviews/dungeon_validation"

var _ok := true
var _lines: PackedStringArray = PackedStringArray()
var _shot_i := 0
var gs: Node
var sr: Node


func _init() -> void:
	call_deferred("_run")


func _log(msg: String) -> void:
	print(msg)
	_lines.append(msg)


func _pass(msg: String) -> void:
	_log("PASS: " + msg)


func _fail(msg: String) -> void:
	_ok = false
	_log("FAIL: " + msg)


func _flush() -> void:
	DirAccess.make_dir_recursive_absolute(ART)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + DOCS))
	var body := "\n".join(_lines) + "\n"
	var f := FileAccess.open(ART + "/validation_run.log", FileAccess.WRITE)
	if f:
		f.store_string(body)
	var f2 := FileAccess.open("res://" + DOCS + "/validation_run.log", FileAccess.WRITE)
	if f2:
		f2.store_string(body)


func _capture(tag: String) -> void:
	await process_frame
	await process_frame
	# Headless uses the dummy renderer — ViewportTexture has no RID, so
	# get_image() → texture_2d_get(null) prints ERROR: Parameter "t" is null.
	# Skip capture here; screenshots need xvfb / non-headless Godot.
	if str(DisplayServer.get_name()) == "headless":
		_log("SKIP capture under headless (no GPU texture): " + tag)
		return
	var tex: ViewportTexture = root.get_viewport().get_texture()
	if tex == null:
		_log("WARN: no viewport texture for " + tag)
		return
	var img: Image = tex.get_image()
	if img == null:
		_log("WARN: no viewport image for " + tag)
		return
	_shot_i += 1
	var name := "%02d_%s.png" % [_shot_i, tag]
	img.save_png(ART + "/" + name)
	img.save_png(ProjectSettings.globalize_path("res://" + DOCS) + "/" + name)
	_log("SHOT: " + name)


func _run() -> void:
	_log("=== Dungeon vertical progression validation ===")
	_log("Godot: " + str(Engine.get_version_info().get("string", "?")))
	_log("Time UTC: " + Time.get_datetime_string_from_system(true))

	gs = root.get_node_or_null("/root/GameState")
	sr = root.get_node_or_null("/root/SceneRouter")
	if gs == null:
		_fail("GameState autoload missing")
		_finish()
		return
	if sr == null:
		_fail("SceneRouter autoload missing")
		_finish()
		return
	_pass("Autoloads present")

	gs.new_game()
	if gs.get_dungeon_def(DID).is_empty():
		_fail("dungeons.json missing shadow_crypt")
		_finish()
		return
	_pass("dungeon catalog loaded (%s)" % str(gs.get_dungeon_def(DID).get("name")))

	# --- Progress API: block next while uncleared ---
	gs.ensure_dungeon_progress(DID)
	if gs.dungeon_can_go_next(DID):
		_fail("next should be blocked on uncleared F1")
	else:
		_pass("next blocked while F1 uncleared")
	if gs.dungeon_set_floor(DID, 2):
		_fail("set_floor(2) should fail while F1 uncleared")
	else:
		_pass("set_floor(2) rejected while locked")

	gs.mark_dungeon_floor_cleared(DID, 1, 3)
	if not gs.dungeon_is_floor_cleared(DID, 1):
		_fail("F1 not marked cleared")
	else:
		_pass("F1 cleared")
	if not gs.dungeon_can_go_next(DID):
		_fail("next should unlock after F1 clear")
	else:
		_pass("next unlocked after F1 clear")
	if not gs.dungeon_set_floor(DID, 2):
		_fail("set_floor(2) after clear")
	else:
		_pass("moved to F2")

	if not gs.dungeon_set_floor(DID, 1):
		_fail("back to F1")
	else:
		_pass("previous floor (F2→F1) works")
	gs.dungeon_set_floor(DID, 2)

	# Climb F2→F9 (mid boss on F5), then final F10 resets the dungeon.
	for f in range(2, 10):
		var mid_info: Dictionary = gs.mark_dungeon_floor_cleared(DID, f, 1)
		if f == 5 and not bool(gs.ensure_dungeon_progress(DID).get("mid_boss_defeated", false)):
			_fail("mid_boss_defeated not set after F5")
			_finish()
			return
		if bool(mid_info.get("final_reset", false)):
			_fail("final_reset should not fire before F10")
			_finish()
			return
		if not gs.dungeon_set_floor(DID, f + 1):
			_fail("could not advance to F%d" % (f + 1))
			_finish()
			return
	_pass("climbed F1→F10 (mid boss recorded)")
	if not bool(gs.ensure_dungeon_progress(DID).get("mid_boss_defeated", false)):
		_fail("mid_boss_defeated missing before final")
	else:
		_pass("mid_boss_defeated after F5")

	var final_info: Dictionary = gs.mark_dungeon_floor_cleared(DID, 10, 1)
	if not bool(final_info.get("final_reset", false)):
		_fail("F10 final should reset dungeon map: %s" % str(final_info))
		_finish()
		return
	_pass("final boss clear resets dungeon")
	var prog: Dictionary = gs.ensure_dungeon_progress(DID)
	if int(prog.get("current_floor", 0)) != 1:
		_fail("after final reset current_floor should be 1")
	else:
		_pass("after reset current_floor=1")
	if not (prog.get("cleared", []) as Array).is_empty():
		_fail("after final reset cleared floors should be empty")
	else:
		_pass("after reset cleared floors empty")
	if int(prog.get("level_bonus", 0)) != 1 or int(prog.get("clear_count", 0)) != 1:
		_fail("level_bonus/clear_count expected 1 got bonus=%s clears=%s" % [
			str(prog.get("level_bonus")), str(prog.get("clear_count")),
		])
	else:
		_pass("dungeon level_bonus=1 after first final clear")
	if not bool(prog.get("final_boss_defeated", false)):
		_fail("final_boss_defeated should stay true after reset")
	else:
		_pass("final_boss_defeated retained")
	if bool(prog.get("mid_boss_defeated", false)):
		_fail("mid_boss_defeated should clear on map reset")
	else:
		_pass("mid_boss_defeated cleared on map reset")
	if int(gs.dungeon_level_bonus(DID)) != 1:
		_fail("dungeon_level_bonus helper mismatch")
	else:
		_pass("dungeon_level_bonus()=1")

	# Second full clear bumps to +2
	gs.mark_dungeon_floor_cleared(DID, 1, 1)
	for f in range(2, 10):
		gs.mark_dungeon_floor_cleared(DID, f, 1)
		gs.dungeon_set_floor(DID, f + 1)
	final_info = gs.mark_dungeon_floor_cleared(DID, 10, 1)
	if int(final_info.get("level_bonus", 0)) != 2:
		_fail("second final clear should set level_bonus=2")
	else:
		_pass("second final clear level_bonus=2")

	# --- Save / reload ---
	# Note: new_game() also save_game()'s and would wipe progress — test memory wipe + load.
	gs.save_game()
	var saved_floor := int(gs.ensure_dungeon_progress(DID).get("current_floor", 0))
	var saved_bonus := int(gs.ensure_dungeon_progress(DID).get("level_bonus", 0))
	var saved_final := bool(gs.ensure_dungeon_progress(DID).get("final_boss_defeated", false))
	gs.dungeon_progress = {}
	if gs.dungeon_is_floor_cleared(DID, 5):
		# ensure creates fresh empty — cleared should be false on brand-new progress
		var fresh_check: Dictionary = gs.dungeon_progress.get(DID, {})
		if fresh_check.is_empty() or not (fresh_check.get("cleared", []) as Array).has(5):
			_pass("memory wipe cleared dungeon_progress")
		else:
			_fail("memory wipe incomplete")
	else:
		_pass("memory wipe cleared dungeon_progress")
	if not gs.load_game():
		_fail("load_game failed")
		_finish()
		return
	var loaded: Dictionary = gs.ensure_dungeon_progress(DID)
	if int(loaded.get("current_floor", 0)) != saved_floor:
		_fail("reload current_floor %s != %d" % [str(loaded.get("current_floor")), saved_floor])
	else:
		_pass("reload current_floor=%d" % saved_floor)
	if int(loaded.get("level_bonus", 0)) != saved_bonus:
		_fail("reload level_bonus mismatch")
	else:
		_pass("reload level_bonus=%d" % saved_bonus)
	if bool(loaded.get("final_boss_defeated", false)) != saved_final:
		_fail("reload final_boss_defeated mismatch")
	else:
		_pass("reload final_boss_defeated intact")
	if not (loaded.get("cleared", []) as Array).is_empty():
		_fail("reload should keep empty cleared after final reset")
	else:
		_pass("reload cleared floors still empty after final reset")

	var def: Dictionary = gs.get_dungeon_def(DID)
	var bosses: Dictionary = def.get("boss_floors", {})
	if bosses.has("5") and bosses.has("10"):
		_pass("boss_floors extensible map has 5 mid + 10 final")
	else:
		_fail("boss_floors missing 5/10")

	if sr.has_method("go_dungeon") and sr.has_method("go_dungeon_combat"):
		_pass("SceneRouter.go_dungeon / go_dungeon_combat present")
	else:
		_fail("SceneRouter dungeon methods missing")
	if sr.has_method("go_dungeon_hub"):
		_pass("SceneRouter.go_dungeon_hub retained (legacy lobby)")
	else:
		_fail("go_dungeon_hub missing")

	if ResourceLoader.exists("res://assets/backgrounds/dungeon_bg.png"):
		_pass("dungeon_bg.png present")
	else:
		_fail("dungeon_bg.png missing")
	if ResourceLoader.exists("res://scripts/dungeon/dungeon_floor_pad.gd"):
		_pass("dungeon_floor_pad.gd present")
	else:
		_fail("dungeon_floor_pad.gd missing")

	# --- Hub scene (legacy lobby still loadable) ---
	_log("--- Hub scene ---")
	gs.new_game()
	gs.ensure_dungeon_progress(DID)
	root.set_meta("dungeon_id", DID)
	var hub_ps = load("res://scenes/dungeon/dungeon_hub.tscn")
	if hub_ps == null:
		_fail("dungeon_hub.tscn load")
		_finish()
		return
	var hub: Node = hub_ps.instantiate()
	root.add_child(hub)
	await process_frame
	await process_frame
	await process_frame
	await _capture("hub_f1")
	if str(hub.get("dungeon_id")) != DID:
		_fail("hub dungeon_id")
	else:
		_pass("hub loaded for shadow_crypt")
	if hub.has_method("_refresh"):
		hub.call("_refresh")
	await process_frame
	hub.queue_free()
	await process_frame

	await _test_floor_combat(1, false)
	await _test_floor_combat(5, true)
	await _test_floor_combat(10, true)

	# --- In-combat vertical travel (hunt-like ↑/↓) ---
	_log("--- travel_dungeon_floor in combat ---")
	gs.new_game()
	gs.ensure_dungeon_progress(DID)
	gs.mark_dungeon_floor_cleared(DID, 1, 1)
	gs.dungeon_set_floor(DID, 1)
	root.set_meta("dungeon_id", DID)
	root.set_meta("dungeon_floor", 1)
	root.set_meta("hunt_id", "")
	root.set_meta("combat_hunt_id", "dungeon_%s_f1" % DID)
	var travel_ps = load("res://scenes/combat/combat.tscn")
	var travel_c: Node = travel_ps.instantiate()
	root.add_child(travel_c)
	await process_frame
	await process_frame
	if not travel_c.has_method("travel_dungeon_floor"):
		_fail("travel_dungeon_floor missing on combat")
	else:
		_pass("travel_dungeon_floor present")
		# Cleared F1 → should allow down to F2 without fight gate.
		travel_c.call("travel_dungeon_floor", 1)
		await process_frame
		await process_frame
		if int(travel_c.get("dungeon_floor")) != 2:
			_fail("travel_dungeon_floor(+1) expected F2 got %s" % str(travel_c.get("dungeon_floor")))
		else:
			_pass("travel_dungeon_floor(+1) → F2")
		# Uncleared F2 must block further down.
		travel_c.call("travel_dungeon_floor", 1)
		await process_frame
		if int(travel_c.get("dungeon_floor")) != 2:
			_fail("uncleared F2 should block +1 travel")
		else:
			_pass("uncleared F2 blocks deeper travel")
		# Back up to F1.
		# Force victory/idle so travel is allowed (F2 fight may be active).
		if str(travel_c.call("get_phase_name")) == "fighting":
			var ents: Array = travel_c.call("get_enemies")
			for e in ents:
				if e and e.has_method("take_damage"):
					e.take_damage(99999.0, null, {})
			if travel_c.has_method("_check_end_conditions"):
				travel_c.call("_check_end_conditions")
			await process_frame
		travel_c.call("travel_dungeon_floor", -1)
		await process_frame
		if int(travel_c.get("dungeon_floor")) != 1:
			_fail("travel_dungeon_floor(-1) expected F1 got %s" % str(travel_c.get("dungeon_floor")))
		else:
			_pass("travel_dungeon_floor(-1) → F1")
	travel_c.queue_free()
	await process_frame

	# Full climb with combat victory wiring (force-kill). F10 final resets the map.
	_log("--- Force-clear climb F1→F10 via combat victory hook ---")
	gs.new_game()
	gs.ensure_dungeon_progress(DID)
	for f in range(1, 11):
		gs.dungeon_set_floor(DID, f)
		root.set_meta("dungeon_id", DID)
		root.set_meta("dungeon_floor", f)
		root.set_meta("combat_hunt_id", "dungeon_%s_f%d" % [DID, f])
		var cps = load("res://scenes/combat/combat.tscn")
		var c: Node = cps.instantiate()
		root.add_child(c)
		await process_frame
		await process_frame
		var enemies: Array = c.call("get_enemies")
		if enemies.is_empty():
			_fail("F%d combat spawned 0 enemies" % f)
			c.queue_free()
			await process_frame
			continue
		for e in enemies:
			if e and e.has_method("take_damage"):
				e.take_damage(99999.0, null, {})
		await process_frame
		if c.has_method("_check_end_conditions"):
			c.call("_check_end_conditions")
		await process_frame
		var phase: String = str(c.call("get_phase_name"))
		if phase != "victory":
			_fail("F%d expected victory got %s" % [f, phase])
		elif f < 10 and not gs.dungeon_is_floor_cleared(DID, f):
			_fail("F%d victory did not mark cleared" % f)
		elif f < 10:
			_pass("F%d combat victory → floor cleared" % f)
		if f == 5:
			await _capture("combat_f5_mid_boss_win")
		if f == 10:
			await _capture("combat_f10_final_boss_win")
			var p_final: Dictionary = gs.ensure_dungeon_progress(DID)
			if not bool(p_final.get("final_boss_defeated", false)):
				_fail("F10 combat should set final_boss_defeated")
			elif int(p_final.get("level_bonus", 0)) != 1:
				_fail("F10 combat should set level_bonus=1 got %s" % str(p_final.get("level_bonus")))
			elif int(p_final.get("current_floor", 0)) != 1:
				_fail("F10 combat should reset current_floor to 1")
			elif not (p_final.get("cleared", []) as Array).is_empty():
				_fail("F10 combat should wipe cleared floors")
			else:
				_pass("F10 final boss combat → map reset · level_bonus=1")
		c.queue_free()
		await process_frame
		if f < 10:
			if not gs.dungeon_can_go_next(DID):
				_fail("after F%d clear, next should be allowed" % f)
			else:
				gs.dungeon_set_floor(DID, f + 1)

	var p2: Dictionary = gs.ensure_dungeon_progress(DID)
	if bool(p2.get("final_boss_defeated")) and int(p2.get("level_bonus", 0)) == 1 and int(p2.get("current_floor", 0)) == 1:
		_pass("combat climb ended with final reset + level_bonus=1")
	else:
		_fail("combat climb progress incomplete: %s" % str(p2))

	# After reset, deeper floors stay locked until re-cleared from F1.
	if gs.dungeon_set_floor(DID, 6):
		_fail("post-reset F6 should stay locked")
	else:
		_pass("post-reset deeper floors locked")


	# --- Village dungeons B7 extension & B3 save compatibility ---
	var v_dungeons: Array = []
	for d_item in gs.dungeon_catalog.get("dungeons", []):
		var d_id := str(d_item.get("id", ""))
		if d_id == "shadow_crypt" or d_id == "den_south_volcano":
			continue
		v_dungeons.append(d_item)
	if v_dungeons.size() != 27:
		_fail("expected 27 village dungeons, got %d" % v_dungeons.size())
	else:
		var all_b7_ok := true
		for d_item in v_dungeons:
			var d_id := str(d_item.get("id", ""))
			var mf := int(d_item.get("max_floor", 0))
			var f3: Dictionary = gs.get_dungeon_floor_def(d_id, 3)
			var f7: Dictionary = gs.get_dungeon_floor_def(d_id, 7)
			if mf != 7 or str(f3.get("boss", "")) != "mid" or str(f7.get("boss", "")) != "final":
				_fail("village dungeon %s B7 layout mismatch (max=%d f3=%s f7=%s)" % [d_id, mf, str(f3.get("boss", "")), str(f7.get("boss", ""))])
				all_b7_ok = false
				break
			var prev_d := -1
			for fl in range(1, 8):
				var fd: Dictionary = gs.get_dungeon_floor_def(d_id, fl)
				var diff_v := int(fd.get("difficulty", -1))
				if fd.is_empty() or diff_v <= prev_d:
					_fail("village dungeon %s floor %d difficulty not increasing (%d <= %d)" % [d_id, fl, diff_v, prev_d])
					all_b7_ok = false
					break
				prev_d = diff_v
			if not all_b7_ok:
				break
		if all_b7_ok:
			_pass("all 27 village dungeons extended to B7 (F3 mid, F7 final, increasing difficulty)")

	# Save compatibility: legacy B3 save with F3 cleared unlocks F4 and syncs mid_boss_defeated.
	gs.new_game()
	gs.dungeon_progress["den_frost_fang"] = {
		"current_floor": 3,
		"deepest_floor": 3,
		"visited": [1, 2, 3],
		"cleared": [1, 2, 3],
		"floors": {"1": {"cleared": true, "kills": 2}, "2": {"cleared": true, "kills": 2}, "3": {"cleared": true, "kills": 1}},
		"mid_boss_defeated": false,
		"final_boss_defeated": false,
		"clear_count": 0,
		"level_bonus": 0,
	}
	var migrated: Dictionary = gs.ensure_dungeon_progress("den_frost_fang")
	if not bool(migrated.get("mid_boss_defeated", false)) or not gs.dungeon_is_floor_unlocked("den_frost_fang", 4):
		_fail("legacy B3 save compatibility failed: %s" % str(migrated))
	else:
		_pass("legacy B3 save migrates cleanly (mid_boss_defeated=true, F4 unlocked)")
	# Boss scaling helper check
	var fenrir_base: Dictionary = gs.get_boss_def("fenrir")
	var fenrir_f7: Dictionary = gs.scale_dungeon_boss_def(fenrir_base, 3)
	if float(fenrir_f7.get("hp", 0)) <= float(fenrir_base.get("hp", 0)):
		_fail("scale_dungeon_boss_def did not increase HP")
	else:
		_pass("scale_dungeon_boss_def scales F7 boss HP %.0f -> %.0f" % [float(fenrir_base.get("hp", 0)), float(fenrir_f7.get("hp", 0))])

	gs.save_game()
	_pass("final save after climb")

	_log("NOTE: Mobile phone UI not verified in this headless run (desktop viewport only).")
	_log("NOTE: GitHub Pages web build verified by CI after push to main (not in this script).")
	_finish()


func _test_floor_combat(floor: int, is_boss: bool) -> void:
	_log("--- Combat spawn F%d ---" % floor)
	gs.new_game()
	gs.ensure_dungeon_progress(DID)
	for f in range(1, floor):
		gs.mark_dungeon_floor_cleared(DID, f, 1)
	gs.dungeon_set_floor(DID, floor)
	root.set_meta("dungeon_id", DID)
	root.set_meta("dungeon_floor", floor)
	root.set_meta("combat_hunt_id", "dungeon_%s_f%d" % [DID, floor])
	var cps = load("res://scenes/combat/combat.tscn")
	var c: Node = cps.instantiate()
	root.add_child(c)
	await process_frame
	await process_frame
	await process_frame
	var enemies: Array = c.call("get_enemies")
	_log("F%d enemies=%d" % [floor, enemies.size()])
	if enemies.is_empty():
		_fail("F%d no enemies" % floor)
	else:
		var ids: PackedStringArray = PackedStringArray()
		for e in enemies:
			ids.append(str(e.display_name))
		_pass("F%d spawned %d (%s)%s" % [floor, enemies.size(), ",".join(ids), " [boss]" if is_boss else ""])
	if is_boss and enemies.size() != 1:
		_fail("boss floor F%d expected 1 enemy got %d" % [floor, enemies.size()])
	await _capture("combat_f%d_spawn" % floor)
	c.queue_free()
	await process_frame


func _finish() -> void:
	_flush()
	if _ok:
		_log("=== RESULT: OK ===")
	else:
		_log("=== RESULT: FAILED ===")
	_flush()
	quit(0 if _ok else 1)
