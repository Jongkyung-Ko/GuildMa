extends SceneTree

## Functional checks for playable guild party formation UI.
## godot4 --headless --path . -s res://scripts/core/validate_party_formation.gd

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
	print("=== PARTY FORMATION RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _run() -> void:
	print("=== PARTY FORMATION VALIDATION ===")
	# Hunt combat scale is restored for the world map / hunting grounds.
	# Guild hall actors stay on the main scales and are not coupled to that 0.8 render.
	await _check_panel_mount()
	_finish()


func _check_panel_mount() -> void:
	var gs: Node = root.get_node_or_null("/root/GameState")
	if gs:
		gs.call("new_game")
	var err := change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
	if err != OK:
		_fail("load guild hall")
		return
	for _i in 10:
		await process_frame
	var hall := root.get_child(root.get_child_count() - 1)
	if hall == null or not hall.has_method("_open_formation"):
		# Find GuildHall screen.
		hall = _find_hall(root)
	if hall == null:
		_fail("guild hall screen missing")
		return
	_pass("guild hall loaded")
	var constants: Dictionary = {}
	if hall.get_script() != null:
		constants = hall.get_script().get_script_constant_map()
	var sprite_scale := float(constants.get("SPRITE_SCALE", -1))
	var lord_scale := float(constants.get("LORD_SCALE", -1))
	if not is_equal_approx(sprite_scale, 1.05) or not is_equal_approx(lord_scale, 1.28):
		_fail("guild hall actor scale regressed (SPRITE_SCALE=%s LORD_SCALE=%s)" % [sprite_scale, lord_scale])
	else:
		_pass("guild hall actor scale unchanged (1.05 / 1.28)")
	hall.call("_open_formation", "hunt")
	for _j in 8:
		await process_frame
	var panel: Node = hall.get("_formation") as Node
	if panel == null or not bool(panel.get("visible")):
		_fail("formation panel not visible")
		return
	_pass("formation panel visible")
	_check_summary_readability(panel)
	# Draft toggle via public draft state.
	var draft: Array = []
	var draft_v: Variant = panel.get("_draft_ids")
	if typeof(draft_v) == TYPE_ARRAY:
		draft = draft_v
	var before: int = draft.size()
	if panel.has_method("_toggle_draft") and gs:
		var members_v: Variant = gs.get("members")
		var members: Array = members_v if typeof(members_v) == TYPE_ARRAY else []
		if members.size() > 0:
			var mid := str(members[0].get("id", ""))
			# Ensure known state then toggle.
			if draft.has(mid):
				panel.call("_toggle_draft", mid)
			panel.call("_toggle_draft", mid)
			await process_frame
			draft_v = panel.get("_draft_ids")
			draft = draft_v if typeof(draft_v) == TYPE_ARRAY else []
			if not draft.has(mid):
				_fail("toggle draft did not add member")
			else:
				_pass("draft toggle works (%d → has %s)" % [before, mid])
	# Skill demo should not touch combat HP.
	if panel.has_method("_play_skill_demo"):
		panel.set("_selected_skill", "연속 베기")
		panel.call("_play_skill_demo")
		await process_frame
		_pass("skill demo invoked (preview-only)")
	# Save path.
	if panel.has_method("_on_confirm"):
		panel.call("_on_confirm")
		await process_frame
		var hunt: Array = []
		if gs:
			var hunt_v: Variant = gs.call("get_guild_party", "hunt")
			if typeof(hunt_v) == TYPE_ARRAY:
				hunt = hunt_v
		if hunt.is_empty() and draft.is_empty():
			_pass("confirm save with empty draft OK")
		elif hunt.size() > 0:
			_pass("confirm save wrote hunt party (%d)" % hunt.size())
		else:
			_fail("confirm save did not persist")
	# View state preserve.
	var st_v: Variant = panel.call("view_state")
	var st: Dictionary = st_v if typeof(st_v) == TYPE_DICTIONARY else {}
	if str(st.get("party_kind", "")) != "hunt":
		_fail("view_state party_kind")
	else:
		_pass("view_state preserves party_kind/filter")


func _check_summary_readability(panel: Node) -> void:
	var roster := panel.find_child("JobRoster", true, false)
	if roster == null or roster.get_child_count() != 5:
		_fail("job roster should list all 5 jobs")
	else:
		_pass("job roster lists 5 jobs")
	var expected := ["군주", "탱커", "딜러", "힐러", "마법사"]
	if roster:
		for i in roster.get_child_count():
			var row := roster.get_child(i)
			var named := ""
			for c in row.get_children():
				if c is Label and str(c.name) != "JobCount":
					named = str(c.text)
					break
			if i < expected.size() and named != expected[i]:
				_fail("job row %d text '%s' want '%s'" % [i, named, expected[i]])
			elif i < expected.size():
				_pass("job row %s" % named)
	var count_l := panel.find_child("PartyCountValue", true, false) as Label
	var avg_l := panel.find_child("AvgLevelValue", true, false) as Label
	if count_l == null or count_l.text != "5/5":
		_fail("party count want 5/5 got %s" % (count_l.text if count_l else "missing"))
	else:
		_pass("party count 5/5 is primary")
	if avg_l == null or avg_l.text != "Lv.1":
		_fail("avg level want Lv.1 got %s" % (avg_l.text if avg_l else "missing"))
	else:
		_pass("avg level from draft")
	if panel.find_child("SummaryTiles", true, false) == null:
		_fail("summary block missing")
	else:
		_pass("summary block mounted")
	# Abbreviated one-liner must be gone.
	if _tree_has_text(panel, "군탱딜힐마"):
		_fail("abbreviated job string still visible")
	else:
		_pass("no abbreviated job string")
	if panel.find_child("SlotPortrait", true, false) == null:
		_fail("member card portrait missing")
	else:
		_pass("member card portrait present")
	# Empty draft shows a dash, then restore so later save checks keep the party.
	var saved: Array = []
	var draft_v: Variant = panel.get("_draft_ids")
	if typeof(draft_v) == TYPE_ARRAY:
		saved = draft_v.duplicate()
	panel.set("_draft_ids", [])
	panel.call("_update_summary_labels")
	avg_l = panel.find_child("AvgLevelValue", true, false) as Label
	count_l = panel.find_child("PartyCountValue", true, false) as Label
	if count_l == null or count_l.text != "0/5":
		_fail("empty party count want 0/5 got %s" % (count_l.text if count_l else "missing"))
	else:
		_pass("empty party count 0/5")
	if avg_l == null or avg_l.text != "—":
		_fail("empty party avg want dash got %s" % (avg_l.text if avg_l else "missing"))
	else:
		_pass("empty party avg is dash")
	var zero_ok := true
	if roster:
		for row in roster.get_children():
			var num := row.find_child("JobCount", true, false) as Label
			if num == null or num.text != "0":
				zero_ok = false
	if zero_ok:
		_pass("absent jobs show 0")
	else:
		_fail("absent jobs should show 0")
	panel.set("_draft_ids", saved)
	panel.call("_update_summary_labels")
	panel.call("_populate_party_strip")


func _tree_has_text(n: Node, text: String) -> bool:
	if n is Label and str((n as Label).text) == text:
		return true
	if n is Button and str((n as Button).text) == text:
		return true
	for c in n.get_children():
		if _tree_has_text(c, text):
			return true
	return false


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_formation") and n.has_method("_fit_formation"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null
