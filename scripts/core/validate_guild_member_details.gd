extends SceneTree

## Functional checks for the guild menu's member browser.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/validate_guild_member_details.gd
## Set CAPTURE_DIR to save full-screen captures as well.

var _failed := 0
var _passed := 0
var _capture_dir := ""


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		printerr("FAIL: ", message)


func _frames(count: int = 5) -> void:
	for i in count:
		await process_frame


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_member_info") and n.has_method("_open_formation"):
		return n
	for c in n.get_children():
		var found := _find_hall(c)
		if found != null:
			return found
	return null


func _press(panel: Node, node_name: String) -> void:
	var b := panel.find_child(node_name, true, false) as Button
	if b == null:
		_check(false, "button exists: " + node_name)
		return
	b.pressed.emit()
	await _frames()


func _ids(panel: Node) -> Array:
	return (panel.get("_card_buttons") as Dictionary).keys()


func _capture(tag: String) -> void:
	if _capture_dir == "":
		return
	await _frames(4)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := _capture_dir.path_join(tag + ".png")
	img.save_png(path)
	print("CAPTURE ", path, " ", img.get_size())


func _run() -> void:
	_capture_dir = OS.get_environment("CAPTURE_DIR")
	if _capture_dir != "":
		DirAccess.make_dir_recursive_absolute(_capture_dir)
	var gs: Node = root.get_node("/root/GameState")
	gs.call("new_game")
	var win := root.get_window()
	for target in [Vector2i(1366, 768), Vector2i(844, 390)]:
		win.size = target
		DisplayServer.window_set_size(target)
		var ui: Node = root.get_node_or_null("/root/UIStyle")
		if ui and ui.has_method("_apply_display_adapt"):
			ui.call("_apply_display_adapt")
		await _frames(2)
		gs.call("new_game")
		change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		await _frames(12)
		var hall := _find_hall(root)
		if hall == null:
			_check(false, "guild hall loaded")
			break
		gs.call("select_guild_member", "m_tank")
		hall.call("_open_member_info")
		await _frames(12)
		var panel: Control = hall.get("_member_info")
		var tag := "%dx%d" % [target.x, target.y]
		_check(panel != null and panel.visible, tag + " member screen opens")
		if panel == null:
			break
		var members: Array = gs.get("members")
		_check(_ids(panel).size() == members.size(), tag + " all members listed")
		var list_scroll := panel.find_child("MemberScroll", true, false) as ScrollContainer
		var all_inside := true
		for card in (panel.get("_card_buttons") as Dictionary).values():
			if not list_scroll.get_global_rect().grow(1.0).encloses((card as Control).get_global_rect()):
				all_inside = false
		_check(all_inside, tag + " starting roster fits without scrolling")
		await _capture(tag + "_member_selected")

		# Every member must show all skill descriptions and fit the detail panel.
		for m in members:
			panel.call("_select_member", str(m["id"]))
			await _frames(4)
			var descriptions := panel.find_children("SkillDescription", "Label", true, false)
			var complete := descriptions.size() == (m["skills"] as Array).size()
			for d in descriptions:
				if str((d as Label).text).strip_edges() == "":
					complete = false
			_check(complete, tag + " skill descriptions for " + str(m["id"]))
			var detail := panel.get("_detail_scroll") as ScrollContainer
			var body := detail.get_node("DetailScrollBody") as Control
			_check(body.get_combined_minimum_size().y <= detail.size.y + 1.0,
				tag + " details fit for %s (%.1f / %.1f)" % [str(m["id"]), body.get_combined_minimum_size().y, detail.size.y])

		panel.call("_select_member", "m_lord")
		await _frames()
		await _capture(tag + "_lord_selected")

		# Use distinct values to verify ordering and experience display.
		for i in members.size():
			members[i]["level"] = 1 + (i * 3) % 7
		var tank: Dictionary = gs.call("get_member_by_id", "m_tank")
		tank["exp"] = 25
		tank["mp"] = 80
		panel.call("_select_member", "m_tank")
		await _frames()

		await _press(panel, "Sort_level")
		_check(_ordered(panel, gs, "level", true), tag + " level descending")
		await _press(panel, "Sort_level")
		_check(_ordered(panel, gs, "level", false), tag + " level ascending")
		await _press(panel, "Sort_cp")
		_check(_ordered(panel, gs, "cp", true), tag + " CP descending")
		await _press(panel, "Sort_cp")
		_check(_ordered(panel, gs, "cp", false), tag + " CP ascending")
		await _press(panel, "Sort_cp")
		_check(str(panel.get("_focus_id")) == "m_tank", tag + " sorting preserves selection")

		var exp_row := panel.find_child("Resource_EXP", true, false)
		var exp_text := _texts(exp_row)
		var need := int(gs.call("exp_to_next_level", int(tank["level"])))
		_check(exp_text.contains("25 / %d" % need) and exp_text.contains("%d 남음" % (need - 25)), tag + " experience and remaining experience")
		var mp_text := _texts(panel.find_child("Resource_MP", true, false))
		_check(mp_text.contains("80 /"), tag + " current MP")

		for job in ["lord", "tank", "dps", "healer", "mage"]:
			await _press(panel, "Filter_" + job)
			var expected := 0
			for m in members:
				if str(m["job"]) == job:
					expected += 1
			var matches: bool = _ids(panel).size() == expected
			for id in _ids(panel):
				if str(gs.call("get_member_by_id", str(id)).get("job", "")) != job:
					matches = false
			var focused: Dictionary = gs.call("get_member_by_id", str(panel.get("_focus_id")))
			_check(matches and str(focused.get("job", "")) == job, tag + " filter " + job)
			_check(_ordered(panel, gs, "cp", true), tag + " filtered CP order " + job)
			if job == "mage":
				await _capture(tag + "_mage_filtered")

		await _press(panel, "Filter_all")
		_check(_ids(panel).size() == members.size(), tag + " clear job filter")
		await _press(panel, "Sort_default")
		var original: Array = []
		for m in members:
			original.append(str(m["id"]))
		_check(_ids(panel) == original, tag + " restore default order")

		panel.call("_select_member", "m_tank")
		await _frames()
		var equip := panel.find_child("Equip_weapon", true, false)
		_check(equip != null, tag + " weapon slot exists")
		if equip:
			for c in equip.get_children():
				if c is Button:
					(c as Button).pressed.emit()
		await _frames()
		_check(bool(panel.call("_equip_picker_visible")), tag + " equipment slot opens picker")
		panel.call("_close_equip_picker")
		gs.call("unequip_item", "m_tank", "weapon")
		panel.call("_rebuild")
		await _frames()
		equip = panel.find_child("Equip_weapon", true, false)
		_check(_texts(equip).contains("비어 있음"), tag + " unequipped slot updates")
		gs.call("equip_item", "m_tank", "sword_basic", 0)
		panel.call("_rebuild")
		await _frames()

		_check(panel.find_child("ManageEquipment", true, false) == null, tag + " equipment management shortcut removed")
		await _press(panel, "ShowSkillAnimation")
		var demo_view := panel.find_child("SkillAnimationView", true, false) as Control
		_check(demo_view != null and demo_view.visible, tag + " animation view opens")
		await _press(panel, "DemoSkill_SK_TNK_002")
		_check(str(panel.get("_selected_skill")) == "SK_TNK_002", tag + " animation skill changes")
		var demo_sprite := panel.get("_demo_sprite") as AnimatedSprite2D
		_check(demo_sprite != null and str(demo_sprite.name) == "SkillCast", tag + " switched skill animation keeps layout name")
		await create_timer(0.3).timeout
		var member_message := hall.find_child("MemberMessage", true, false) as Label
		_check(member_message != null and member_message.is_visible_in_tree() and member_message.text.replace("\u2060", "").contains("장착"), tag + " equipment notification appears in navigation rail")
		await _capture(tag + "_skill_animation")
		panel.call("_set_animation", false)
		await _frames()

		# Larger recruited rosters remain accessible by scrolling.
		var extra: Array = []
		for i in 8:
			var copy: Dictionary = (members[1] as Dictionary).duplicate(true)
			copy["id"] = "test_extra_%d" % i
			copy["name"] = "추가 %d" % (i + 1)
			extra.append(copy)
			members.append(copy)
		panel.call("_rebuild")
		await _frames(8)
		list_scroll = panel.find_child("MemberScroll", true, false) as ScrollContainer
		_check(_ids(panel).size() == original.size() + extra.size(), tag + " additional members listed")
		_check(list_scroll.get_v_scroll_bar().max_value > list_scroll.get_v_scroll_bar().page, tag + " larger roster scrolls")
		var last_card := (panel.get("_card_buttons") as Dictionary)["test_extra_7"] as Control
		list_scroll.ensure_control_visible(last_card)
		await _frames()
		_check(list_scroll.get_global_rect().grow(1).encloses(last_card.get_global_rect()), tag + " last additional member reachable")
		for copy in extra:
			members.erase(copy)

		# Empty filtered result keeps a way to close the screen.
		var saved: Array = members.duplicate()
		for m in saved:
			if str(m["job"]) == "mage":
				members.erase(m)
		panel.call("_set_job_filter", "mage")
		await _frames()
		_check(_ids(panel).is_empty() and str(panel.get("_focus_id")) == "", tag + " empty filter result")
		members.assign(saved)
		await _press(panel, "Filter_all")
		_check(_ids(panel).size() == saved.size(), tag + " restore list after empty filter")
		panel.call("_select_member", "m_tank")
		await _frames()
		await _press(panel, "CloseMemberInfo")
		_check(not panel.visible, tag + " close button closes screen")
		_check((hall.get("_toast") as Label).visible, tag + " closing restores default notifications")

	print("=== GUILD MEMBER DETAILS RESULT: %s (%d pass / %d fail) ===" % ["PASS" if _failed == 0 else "FAIL", _passed, _failed])
	quit(1 if _failed > 0 else 0)


func _ordered(panel: Node, gs: Node, key: String, descending: bool) -> bool:
	var values: Array = []
	for id in _ids(panel):
		var m: Dictionary = gs.call("get_member_by_id", str(id))
		if key == "level":
			values.append(int(m.get("level", 1)))
		else:
			values.append(int(gs.call("get_member_combat_power_value", m)))
	for i in range(1, values.size()):
		if descending and int(values[i - 1]) < int(values[i]):
			return false
		if not descending and int(values[i - 1]) > int(values[i]):
			return false
	return true


func _texts(n: Node) -> String:
	if n == null:
		return ""
	var out := ""
	if n is Label:
		out += (n as Label).text + "\n"
	for c in n.get_children():
		out += _texts(c)
	return out
