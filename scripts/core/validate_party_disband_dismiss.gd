extends SceneTree

## Party disbanding, member dismissal, and rehiring.
## godot4 --headless --path . -s res://scripts/core/validate_party_disband_dismiss.gd

var _failed := 0
var _passed := 0
var gs: Node


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		printerr("FAIL: ", message)


func _wait(frames: int = 5) -> void:
	for _i in frames:
		await process_frame


func _find_hall(n: Node) -> Node:
	if n.has_method("_open_formation") and n.has_method("_fit_formation"):
		return n
	for c in n.get_children():
		var found := _find_hall(c)
		if found:
			return found
	return null


func _click(control: Control) -> void:
	var pos: Vector2 = root.get_final_transform() * control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	Input.parse_input_event(motion)
	await process_frame
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = pos
		event.global_position = pos
		Input.parse_input_event(event)
		await process_frame
	await _wait(3)


func _shot(name: String, tag: String) -> void:
	var dir := OS.get_environment("CAPTURE_DIR")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	await _wait(4)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s_%s.png" % [dir, name, tag])


func _press(n: Node, path: String) -> void:
	var b := n.find_child(path, true, false) as Button
	_check(b != null and b.is_visible_in_tree(), path + " is visible")
	if b == null:
		return
	if DisplayServer.get_name() == "headless":
		b.pressed.emit()
	else:
		await _click(b)
	await _wait(4)


func _dialog(n: Node) -> Node:
	return n.get_node_or_null("GuildConfirmDialog")


func _run() -> void:
	gs = root.get_node("/root/GameState")
	for spec in [{"tag": "844x390", "size": Vector2i(844, 390)}, {"tag": "1366x768", "size": Vector2i(1366, 768)}]:
		var tag: String = spec["tag"]
		gs.call("new_game")
		gs.set("is_playing", false)
		gs.set("gold", 100000)
		gs.set("reputation", 100000)
		root.get_window().size = spec["size"]
		var ui: Node = root.get_node_or_null("/root/UIStyle")
		if ui and ui.has_method("_apply_display_adapt"):
			ui.call("_apply_display_adapt")
		await _wait()
		change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		await _wait(12)
		var hall := _find_hall(root)
		_check(hall != null, tag + " guild hall loaded")
		if hall == null:
			break

		var ids: Array = gs.call("list_guild_party_ids")
		_check(ids.size() >= 2, tag + " starting game has multiple parties")
		var pid := str(ids[1])
		var original: Array = gs.call("get_guild_party", pid)
		hall.call("_open_formation", pid)
		await _wait(10)
		var panel: Node = hall.get("_formation")
		_check(panel.find_child("DutyBlock", true, false) == null, tag + " formation duty controls removed")
		_check(panel.find_child("DutyOption", true, false) == null, tag + " formation duty selector removed")
		var live := panel.find_child("FormationLiveCP", true, false) as Label
		var expected_cp := int(gs.call("compute_party_combat_power", original).get("party_cp", 0))
		_check(live != null and live.is_visible_in_tree() and live.text == "파티 CP %s" % str(gs.call("format_combat_power", expected_cp)), tag + " live CP displayed")
		await _shot("formation", tag)

		await _press(panel, "DisbandPartyButton")
		_check(_dialog(panel) != null, tag + " disband asks for confirmation")
		await _shot("disband_confirm", tag)
		if _dialog(panel):
			await _press(_dialog(panel), "ConfirmCancel")
		_check((gs.call("list_guild_party_ids") as Array).has(pid), tag + " cancel keeps party")

		var party: Dictionary = gs.call("_party_by_id", pid)
		party["duty_status"] = "running"
		await _press(panel, "DisbandPartyButton")
		_check(_dialog(panel) != null and _dialog(panel).find_child("ConfirmAction", true, false) == null, tag + " running party cannot be disbanded")
		if _dialog(panel):
			await _press(_dialog(panel), "ConfirmCancel")
		party["duty_status"] = "idle"

		var member_count: int = (gs.get("members") as Array).size()
		await _press(panel, "DisbandPartyButton")
		if _dialog(panel):
			await _press(_dialog(panel), "ConfirmAction")
		_check(not (gs.call("list_guild_party_ids") as Array).has(pid), tag + " disband removes party")
		_check((gs.get("members") as Array).size() == member_count, tag + " disbanded members remain in guild")
		var unassigned := true
		for mid in original:
			if str(gs.call("member_party_kind", str(mid))) != "":
				unassigned = false
		_check(unassigned, tag + " disbanded members are unassigned")
		var opt := panel.find_child("PartyKindOption", true, false) as OptionButton
		_check(opt != null and opt.item_count == (gs.call("list_guild_party_ids") as Array).size() + 1, tag + " party selector refreshes")
		await _shot("disbanded", tag)

		var lord_party := str(gs.get("expedition_party_id"))
		panel.call("_switch_kind", lord_party)
		await _wait()
		await _press(panel, "DisbandPartyButton")
		if _dialog(panel):
			await _press(_dialog(panel), "ConfirmAction")
		_check((gs.call("get_guild_party", lord_party) as Array).is_empty(), tag + " lord party can be disbanded")
		_check((gs.call("list_guild_party_ids") as Array).has(lord_party), tag + " empty lord party remains available")

		# Restore a party and dismiss one of its members.
		gs.call("set_guild_party", lord_party, ["m_lord", "m_tank", "m_dps", "m_healer", "m_mage"], true)
		var weapon := ""
		for item in gs.get("catalog_items"):
			if str(item.get("slot", "")) == "weapon":
				weapon = str(item.get("id", ""))
				break
		gs.call("add_item", weapon, 1)
		var equipped := bool(gs.call("equip_item", "m_tank", weapon))
		_check(equipped, tag + " test equipment equipped")
		var available_before := int(gs.call("available_equip_qty", weapon))
		var tank: Dictionary = gs.call("get_member_by_id", "m_tank")
		tank["level"] = 7
		tank["exp"] = 12

		gs.call("select_guild_member", "m_lord")
		hall.call("_open_member_info")
		await _wait(10)
		var info: Node = hall.get("_member_info")
		await _press(info, "DismissMemberButton")
		_check(_dialog(info) != null and _dialog(info).find_child("ConfirmAction", true, false) == null, tag + " lord cannot be dismissed")
		if _dialog(info):
			await _press(_dialog(info), "ConfirmCancel")

		info.call("_select_member", "m_tank")
		await _wait(6)
		await _shot("member", tag)
		await _press(info, "DismissMemberButton")
		_check(_dialog(info) != null, tag + " dismissal asks for confirmation")
		await _shot("dismiss_confirm", tag)
		if _dialog(info):
			await _press(_dialog(info), "ConfirmCancel")
		_check(not (gs.call("get_member_by_id", "m_tank") as Dictionary).is_empty(), tag + " cancel keeps member")

		await _press(info, "DismissMemberButton")
		if _dialog(info):
			await _press(_dialog(info), "ConfirmAction")
		_check((gs.call("get_member_by_id", "m_tank") as Dictionary).is_empty(), tag + " dismissed member leaves guild")
		_check(not (gs.call("get_guild_party", lord_party) as Array).has("m_tank"), tag + " dismissed member leaves party")
		_check((gs.call("get_guild_party_slots", lord_party) as Array)[1] == "", tag + " other formation slots keep their positions")
		_check(int(gs.call("available_equip_qty", weapon)) == available_before + 1, tag + " equipment becomes available")
		_check(str(info.get("_focus_id")) != "m_tank" and str(gs.get("selected_guild_member_id")) != "m_tank", tag + " another member is selected")
		await _shot("dismissed", tag)

		hall.call("_open_formation", lord_party)
		await _wait(6)
		_check(not (panel.get("_draft_ids") as Array).has("m_tank"), tag + " reopened formation excludes dismissed member")

		gs.call("save_game")
		gs.call("load_game")
		gs.set("is_playing", false)
		_check((gs.call("get_member_by_id", "m_tank") as Dictionary).is_empty(), tag + " dismissal persists after loading")
		_check(not (gs.call("list_guild_party_ids") as Array).has(pid) or (gs.call("get_guild_party", pid) as Array).is_empty(), tag + " disbanded party persists after loading")
		var visitors: Array = gs.call("inn_adventurers_for_current_village")
		_check(not visitors.is_empty() and str(visitors[0].get("id", "")) == "m_tank", tag + " dismissed starter appears first at inn")

		# Dismiss a recruited adventurer and verify rehiring.
		var recruited := ""
		for adv in visitors:
			if not bool(adv.get("dismissed", false)) and bool(gs.call("recruit_adventurer", adv)):
				recruited = str(adv.get("id", ""))
				break
		_check(recruited != "", tag + " inn adventurer recruited")
		var busy_pid := str(gs.call("member_party_kind", "m_dps"))
		var busy: Dictionary = gs.call("_party_by_id", busy_pid)
		busy["duty_status"] = "running"
		_check(not bool(gs.call("dismiss_guild_member", "m_dps")), tag + " member on duty cannot be dismissed")
		busy["duty_status"] = "idle"
		if recruited != "":
			_check(bool(gs.call("dismiss_guild_member", recruited)), tag + " recruited member dismissed")
			var matches := 0
			for adv in gs.call("inn_adventurers_for_current_village"):
				if str(adv.get("id", "")) == recruited:
					matches += 1
			_check(matches == 1, tag + " dismissed recruit appears once at inn")

		root.set_meta("village_town_id", "elderwood")
		root.set_meta("facility_id", "inn")
		change_scene_to_file("res://scenes/facilities/facility.tscn")
		await _wait(12)
		var rehire: Button = null
		for b in root.find_children("*", "Button", true, false):
			if (b as Button).text.begins_with("재고용") and not (b as Button).disabled and (b as Button).is_visible_in_tree():
				rehire = b
				break
		_check(rehire != null, tag + " inn shows rehire button")
		await _shot("inn", tag)

		var returning: Dictionary = gs.call("get_adventurer_by_id", "m_tank")
		var gold_before := int(gs.get("gold"))
		if rehire != null:
			rehire.pressed.emit()
			await _wait(3)
			var confirm := current_scene.get("_confirm") as AcceptDialog
			_check(confirm != null and confirm.visible, tag + " inn rehire asks for confirmation")
			if confirm != null and confirm.visible:
				confirm.hide()
				confirm.confirmed.emit()
			await _wait(3)
		_check(not (gs.call("get_member_by_id", "m_tank") as Dictionary).is_empty(), tag + " dismissed member rehired through inn")
		var restored: Dictionary = gs.call("get_member_by_id", "m_tank")
		_check(int(restored.get("level", 0)) == 7 and int(restored.get("exp", 0)) == 12, tag + " rehired member keeps level and experience")
		_check(int(gs.get("gold")) == gold_before - int(returning.get("contract", 0)), tag + " rehire charges contract fee")
		_check(not bool(gs.call("recruit_adventurer", returning)), tag + " member cannot be rehired twice")
		if recruited != "":
			_check(bool(gs.call("recruit_adventurer", gs.call("get_adventurer_by_id", recruited))), tag + " recruited adventurer can return")

	print("=== PARTY DISBAND DISMISS: %d pass / %d fail ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
