extends SceneTree

## Functional checks for guild party-member info screen.
## godot4 --headless --path . -s res://scripts/core/validate_party_member_info.gd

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
	print("=== PARTY MEMBER INFO RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _run() -> void:
	print("=== PARTY MEMBER INFO VALIDATION ===")
	_check_assets()
	await _check_panel()
	_finish()


func _check_assets() -> void:
	var required := [
		"res://assets/icons/job/job_leader.png",
		"res://assets/icons/job/job_tank.png",
		"res://assets/icons/job/job_dealer.png",
		"res://assets/icons/job/job_healer.png",
		"res://assets/icons/job/job_mage.png",
		"res://assets/icons/stat/stat_hp.png",
		"res://assets/icons/stat/stat_atk.png",
		"res://assets/icons/stat/stat_def.png",
		"res://assets/icons/stats/stat_magic.png",
		"res://assets/icons/stats/stat_speed.png",
		"res://assets/icons/skill/skill_command.png",
		"res://assets/icons/equipment/equipment_weapon.png",
		"res://assets/sprites/characters/portrait_lord.png",
		"res://assets/sprites/characters/party_detail/portrait_lord_aren.png",
		"res://scripts/ui/party_member_info_panel.gd",
	]
	var missing: PackedStringArray = PackedStringArray()
	for path in required:
		if not ResourceLoader.exists(path):
			missing.append(path)
	if missing.is_empty():
		_pass("required assets present (%d)" % required.size())
	else:
		_fail("missing assets: %s" % ", ".join(missing))


func _check_panel() -> void:
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs:
		gs.call("new_game")
	var err := change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
	if err != OK:
		_fail("load guild hall")
		return
	for _i in 12:
		await process_frame
	var hall := _find_hall(root)
	if hall == null:
		_fail("guild hall screen missing")
		return
	_pass("guild hall loaded")
	if not hall.has_method("_open_member_info"):
		_fail("missing _open_member_info")
		return
	hall.call("_open_member_info")
	for _j in 10:
		await process_frame
	var panel: Node = hall.get("_member_info") as Node
	if panel == null or not bool(panel.get("visible")):
		_fail("member info panel not visible")
		return
	_pass("member info panel visible")
	var focus := str(panel.get("_focus_id"))
	if focus == "":
		_fail("no focus member")
	else:
		_pass("focus member = %s" % focus)
	var cards: Dictionary = panel.get("_card_buttons")
	if typeof(cards) != TYPE_DICTIONARY or cards.size() < 5:
		_fail("expected 5 member cards, got %s" % str(cards.size() if typeof(cards) == TYPE_DICTIONARY else -1))
	else:
		_pass("5 member cards rendered")
	# Switch selection to second member if present.
	var ids: Array = cards.keys()
	if ids.size() >= 2:
		var next_id := str(ids[1])
		panel.call("_select_member", next_id)
		for _k in 8:
			await process_frame
		if str(panel.get("_focus_id")) == next_id:
			_pass("member selection updates detail")
		else:
			_fail("member selection did not update")
	var skill := str(panel.get("_selected_skill"))
	if skill == "":
		_fail("no selected skill")
	else:
		_pass("selected skill = %s" % skill)
		panel.call("_play_skill_demo")
		for _m in 6:
			await process_frame
		var demo: Node = panel.get("_demo_sprite") as Node
		var host: Node = panel.get("_demo_host") as Node
		var act: Node = host.get_node_or_null("SkillAct") if host != null else null
		var cast := demo as AnimatedSprite2D
		if cast != null and cast.sprite_frames != null and cast.sprite_frames.get_frame_count(&"play") >= 12:
			_pass("skill cast playing (%d frames)" % cast.sprite_frames.get_frame_count(&"play"))
		elif demo == null and act == null:
			_fail("skill preview missing")
		else:
			_pass("skill preview visible")
	# Formation still available and independent.
	hall.call("_open_formation", "hunt")
	for _n in 8:
		await process_frame
	var formation: Node = hall.get("_formation") as Node
	var info_after: Node = hall.get("_member_info") as Node
	if formation and bool(formation.get("visible")) and info_after and not bool(info_after.get("visible")):
		_pass("formation opens independently; member info hidden")
	else:
		_fail("formation / member-info exclusivity broken")


func _find_hall(n: Node) -> Node:
	if n == null:
		return null
	if n.has_method("_open_member_info") and n.has_method("_open_formation"):
		return n
	for c in n.get_children():
		var found := _find_hall(c)
		if found:
			return found
	return null
