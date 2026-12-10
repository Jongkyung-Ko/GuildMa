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
		"res://assets/sprites/skills/frames/members/tank_bram/SK_TNK_001/frame_00.png",
		"res://assets/sprites/skills/frames/members/dps_nera/SK_DPS_002/frame_06.png",
		"res://assets/sprites/skills/frames/members/healer_mira/SK_HLR_001/frame_06.png",
		"res://assets/sprites/skills/frames/members/mage_ysolde/SK_MAG_001/frame_06.png",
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
	if cards.has("m_tank") and cards.has("m_bram"):
		panel.call("_select_member", "m_tank")
		for _b in 6:
			await process_frame
		var lead := panel.get("_demo_sprite") as AnimatedSprite2D
		var lead_tex: Texture2D = null
		if lead != null and lead.sprite_frames != null and lead.sprite_frames.get_frame_count(&"play") > 0:
			lead_tex = lead.sprite_frames.get_frame_texture(&"play", 0)
		panel.call("_select_member", "m_bram")
		for _b2 in 6:
			await process_frame
		var bench := panel.get("_demo_sprite") as AnimatedSprite2D
		if bench == null or bench.sprite_frames == null or bench.sprite_frames.get_frame_count(&"play") < 12:
			_fail("bench member skill cast missing")
		else:
			var bench_tex := bench.sprite_frames.get_frame_texture(&"play", 0)
			var bench_path := bench_tex.resource_path if bench_tex != null else ""
			if bench_tex != null and bench_tex != lead_tex and bench_path.contains("tank_bram"):
				_pass("bench cast uses own frames")
			else:
				_fail("bench cast still uses the lead frames (%s)" % bench_path)
	else:
		_fail("expected m_tank and m_bram cards")
	## Equip slots: open picker, swap a weapon, confirm equipment changed.
	if gs and gs.has_method("inventory_entries_for_slot"):
		var weapons: Array = gs.call("inventory_entries_for_slot", "weapon")
		if weapons.is_empty():
			_fail("starter bag missing equippable weapons")
		else:
			_pass("equipable weapons in bag (%d)" % weapons.size())
			panel.call("_open_equip_picker", "weapon")
			for _e in 6:
				await process_frame
			var picker: Node = panel.get("_equip_picker") as Node
			if picker == null or not is_instance_valid(picker):
				_fail("equip picker did not open")
			else:
				_pass("equip picker opens from weapon slot")
				var focus_id := str(panel.get("_focus_id"))
				var pick: Dictionary = weapons[0]
				## Prefer a different weapon than currently equipped when possible.
				var m0: Dictionary = gs.call("get_member_by_id", focus_id)
				var cur_w := ""
				if typeof(m0.get("equipment", {})) == TYPE_DICTIONARY:
					var raw = m0["equipment"].get("weapon", "")
					if typeof(raw) == TYPE_DICTIONARY:
						cur_w = str(raw.get("id", ""))
					else:
						cur_w = str(raw)
				for w in weapons:
					if str(w.get("id", "")) != cur_w:
						pick = w
						break
				var ok: bool = bool(gs.call("equip_item", focus_id, str(pick.get("id", "")), int(pick.get("enhance", 0))))
				if not ok:
					_fail("equip_item failed for %s" % str(pick.get("id", "")))
				else:
					var m1: Dictionary = gs.call("get_member_by_id", focus_id)
					var eq1: Dictionary = m1.get("equipment", {})
					var got := ""
					if typeof(eq1) == TYPE_DICTIONARY:
						var raw2 = eq1.get("weapon", "")
						got = str(raw2.get("id", "")) if typeof(raw2) == TYPE_DICTIONARY else str(raw2)
					if got == str(pick.get("id", "")):
						_pass("equipped weapon via member menu flow (%s)" % got)
					else:
						_fail("weapon equip did not stick (got %s)" % got)
				panel.call("_close_equip_picker")
				panel.call("_rebuild")
				for _r in 4:
					await process_frame
	else:
		_fail("GameState.inventory_entries_for_slot missing")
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
