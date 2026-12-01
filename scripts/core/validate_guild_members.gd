extends SceneTree

## Functional checks for guild member management UI.
## godot4 --headless --path . -s res://scripts/core/validate_guild_members.gd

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
	print("=== GUILD MEMBERS RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _run() -> void:
	print("=== GUILD MEMBER MANAGEMENT VALIDATION ===")
	await _check_panel()
	_finish()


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

	# Default / open members panel.
	if hall.has_method("_open_members_panel"):
		hall.call("_open_members_panel")
	for _j in 10:
		await process_frame
	var panel: Node = hall.get("_members_panel") as Node
	if panel == null or not bool(panel.get("visible")):
		_fail("members panel not visible")
		return
	_pass("members panel visible")

	# Assets present.
	var icon_ok := ResourceLoader.exists("res://assets/ui/guild-member/icons/hp_heart.png")
	if icon_ok:
		_pass("kit icons imported path exists")
	else:
		_fail("missing kit icon assets")

	# Select second member — detail updates, scroll state preserved API.
	var members_v: Variant = gs.get("members")
	var members: Array = members_v if typeof(members_v) == TYPE_ARRAY else []
	if members.size() < 2:
		_fail("need >=2 starting members")
		return
	var mid1 := str(members[0].get("id", ""))
	var mid2 := str(members[1].get("id", ""))
	panel.call("set_focus_id", mid2)
	await process_frame
	await process_frame
	if str(panel.get("_focus_id")) != mid2:
		_fail("focus did not update")
	else:
		_pass("card selection updates focus (%s)" % mid2)
	if str(gs.get("selected_guild_member_id")) != mid2:
		_fail("GameState selection not synced")
	else:
		_pass("GameState.selected_guild_member_id synced")

	# Filter combat / support
	panel.set("_filter", "support")
	panel.call("_refresh_grid_only")
	await process_frame
	var filtered: Array = panel.call("_filtered_sorted_members")
	var support_only := true
	for m in filtered:
		if str(m.get("job", "")) != "healer":
			support_only = false
	if support_only:
		_pass("support filter returns healers only (%d)" % filtered.size())
	else:
		_fail("support filter leaked non-healers")

	panel.set("_filter", "combat")
	panel.call("_refresh_grid_only")
	await process_frame
	filtered = panel.call("_filtered_sorted_members")
	var combat_ok := true
	for m2 in filtered:
		var j := str(m2.get("job", ""))
		if j == "healer":
			combat_ok = false
	if combat_ok:
		_pass("combat filter excludes healers (%d)" % filtered.size())
	else:
		_fail("combat filter included healers")

	panel.set("_filter", "all")
	panel.set("_sort_mode", "level_desc")
	panel.call("_refresh_grid_only")
	await process_frame

	# Detail requested signal path exists.
	if panel.has_signal("detail_requested") and panel.has_signal("closed"):
		_pass("detail_requested + closed signals present")
	else:
		_fail("missing panel signals")

	# Closing returns without crash.
	panel.emit_signal("closed")
	for _k in 6:
		await process_frame
	if bool(panel.get("visible")):
		_fail("panel still visible after closed")
	else:
		_pass("closed hides members panel")

	# Re-open and ensure party formation still works (no regression).
	hall.call("_open_members_panel")
	for _r in 4:
		await process_frame
	hall.call("_open_formation", "hunt")
	for _r2 in 8:
		await process_frame
	var form: Node = hall.get("_formation") as Node
	if form == null or not bool(form.get("visible")):
		_fail("formation open after members failed")
	else:
		_pass("party formation still opens")
	if bool(panel.get("visible")):
		_fail("members panel should hide when formation opens")
	else:
		_pass("members panel hidden during formation")

	# Restore focus helper
	panel.call("set_focus_id", mid1)
	_pass("validation complete core paths")


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_members_panel") and n.has_method("_fit_members_panel"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null
